import '../../../core/domain/result.dart';
import '../../wallet/domain/ledger_entry.dart';
import '../../wallet/domain/ledger_repository.dart';
import 'sync_gateway.dart';
import 'sync_metadata_store.dart';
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

/// What one pull pass did.
final class PullSummary {
  const PullSummary({
    required this.fetched,
    required this.inserted,
    this.reconciled = 0,
    this.diverged = 0,
  });

  /// Entries the backend returned.
  final int fetched;

  /// Entries this device did not already have.
  final int inserted;

  /// Pending local writes the backend already held, now marked synced.
  final int reconciled;

  /// Pending local writes the backend holds a different version of. They are
  /// failed, with the difference recorded, rather than counted as landed.
  final int diverged;

  @override
  String toString() =>
      'PullSummary(fetched: $fetched, inserted: $inserted, '
      'reconciled: $reconciled, diverged: $diverged)';
}

/// Reads pending outbox operations in creation order.
abstract interface class OutboxQueue {
  Future<List<SyncOperation>> pending();
  Future<void> recordFailure(String operationId, String error);
  Future<void> remove(String operationId);
  Future<void> recordLastSync(DateTime at);

  /// When the last drain pass finished, or null when one never has.
  Future<DateTime?> lastSync();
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
    SyncMetadataStore? metadata,
    this.maxAttempts = 5,
  }) : _queue = queue,
       _gateway = gateway,
       _ledger = ledger,
       _metadata = metadata;

  final OutboxQueue _queue;
  final SyncGateway _gateway;
  final LedgerRepository _ledger;

  /// Where the pull cursor lives. Without it a pull still works, it just asks
  /// for everything each time and relies on the insert to drop duplicates.
  final SyncMetadataStore? _metadata;

  static String pullCursorKey(String accountId) =>
      'ledgerPullCursor:$accountId';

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

  /// One pull pass: fetches entries the backend holds for [accountId] and
  /// stores the ones this device is missing as synced.
  ///
  /// The cursor is the newest entry's timestamp, and the gateway is asked for
  /// everything at or after it, so an entry written in the same instant as the
  /// last one is fetched again rather than skipped. Re-fetching is free: the
  /// insert ignores rows that already exist.
  Future<Result<PullSummary>> pullOnce(String accountId) async {
    final store = _metadata;
    final since = store == null
        ? null
        : _parseInstant(await store.read(pullCursorKey(accountId)));

    final fetched = await _gateway.fetchEntries(
      accountId: accountId,
      since: since,
    );
    final List<LedgerEntry> entries;
    switch (fetched) {
      case Ok(:final value):
        entries = value;
      case Err(:final failure):
        return Err(failure);
    }

    final stored = await _ledger.upsertRemote(entries);
    final RemoteUpsert upserted;
    switch (stored) {
      case Ok(:final value):
        upserted = value;
      case Err(:final failure):
        return Err(failure);
    }

    if (store != null && entries.isNotEmpty) {
      final newest = entries
          .map((entry) => entry.createdAt)
          .reduce((a, b) => a.isAfter(b) ? a : b);
      await store.write(
        pullCursorKey(accountId),
        newest.toUtc().toIso8601String(),
      );
    }
    return Ok(
      PullSummary(
        fetched: entries.length,
        inserted: upserted.inserted,
        reconciled: upserted.reconciled,
        diverged: upserted.diverged,
      ),
    );
  }

  static DateTime? _parseInstant(String? raw) {
    if (raw == null) return null;
    return DateTime.tryParse(raw)?.toUtc();
  }
}
