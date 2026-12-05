import '../../../core/domain/result.dart';
import '../../wallet/domain/ledger_repository.dart';
import 'sync_gateway.dart';
import 'sync_operation.dart';

/// What one drain pass did.
final class SyncSummary {
  const SyncSummary({
    required this.processed,
    required this.synced,
    required this.retried,
    required this.failed,
  });

  /// Operations the pass attempted.
  final int processed;

  /// Operations the backend accepted (including idempotent replays).
  final int synced;

  /// Operations rejected but still under the attempt limit; they stay in
  /// the queue for the next pass.
  final int retried;

  /// Operations that exhausted their attempts. Their ledger entries are
  /// visibly failed and they leave the queue: a human resolves them, the
  /// engine does not loop forever.
  final int failed;

  @override
  String toString() =>
      'SyncSummary(processed: $processed, synced: $synced, '
      'retried: $retried, failed: $failed)';
}

/// Reads pending outbox operations in creation order.
abstract interface class OutboxQueue {
  Future<List<SyncOperation>> pending();
  Future<void> recordFailure(String operationId, String error);
  Future<void> remove(String operationId);
  Future<void> recordLastSync(DateTime at);
}

/// Drains the offline outbox into the backend, oldest first.
///
/// Offline-first honesty: order matters because a wallet's operations are
/// causally ordered (a transfer can reference the state an earlier top-up
/// established), so the queue is strictly FIFO. Each operation carries its
/// idempotency key end to end, so a pass interrupted anywhere can simply
/// run again.
class SyncEngine {
  SyncEngine({
    required OutboxQueue queue,
    required SyncGateway gateway,
    required LedgerRepository ledger,
    this.maxAttempts = 5,
  }) : _queue = queue,
       _gateway = gateway,
       _ledger = ledger;

  final OutboxQueue _queue;
  final SyncGateway _gateway;
  final LedgerRepository _ledger;

  /// Attempts before an operation is declared poison. Five covers a day of
  /// hourly retries; beyond that the failure is not transient.
  final int maxAttempts;

  /// One drain pass. Safe to call concurrently with UI writes: the outbox
  /// row and its ledger entry were committed in one transaction, so every
  /// operation the engine reads is backed by a visible entry.
  Future<SyncSummary> syncOnce() async {
    final pending = await _queue.pending();
    var synced = 0;
    var retried = 0;
    var failed = 0;
    for (final operation in pending) {
      final result = await _gateway.submit(operation);
      switch (result) {
        case Ok():
          await _ledger.markSynced(operation.idempotencyKey);
          await _queue.remove(operation.id);
          synced++;
        case Err(:final failure):
          final attemptsLeft = maxAttempts - (operation.attempts + 1);
          if (attemptsLeft <= 0) {
            await _ledger.markFailed(operation.idempotencyKey, failure.message);
            await _queue.remove(operation.id);
            failed++;
          } else {
            await _queue.recordFailure(operation.id, failure.message);
            retried++;
          }
      }
    }
    if (pending.isNotEmpty) {
      await _queue.recordLastSync(DateTime.now().toUtc());
    }
    return SyncSummary(
      processed: pending.length,
      synced: synced,
      retried: retried,
      failed: failed,
    );
  }
}
