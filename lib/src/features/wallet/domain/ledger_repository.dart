import '../../../core/domain/result.dart';
import 'ledger_entry.dart';

/// What one pull did to the local ledger.
final class RemoteUpsert {
  const RemoteUpsert({required this.inserted, required this.reconciled});

  /// Entries this device did not have.
  final int inserted;

  /// Pending local entries the backend already held, now marked synced.
  final int reconciled;

  @override
  String toString() =>
      'RemoteUpsert(inserted: $inserted, reconciled: $reconciled)';
}

/// Append access to the ledger and its offline outbox.
///
/// [record] writes the entry and its outbox operation in one database
/// transaction: an offline transfer can never exist without its sync
/// operation, and a sync operation never points at a missing entry.
abstract interface class LedgerRepository {
  Future<Result<LedgerEntry>> record({
    required String accountId,
    required LedgerKind kind,
    required int amountMinor,
    String? counterparty,
    String? note,
  });

  Stream<List<LedgerEntry>> watchEntries(String accountId, {int limit = 50});

  /// Stores entries that came from the backend as synced.
  ///
  /// An entry this device has never seen is inserted. An entry this device
  /// already has is left as it is, except that a pending local write the
  /// backend turns out to hold is marked synced: that is the case where our
  /// write landed while we were offline, and leaving it pending would show a
  /// finished transfer as unfinished forever.
  Future<Result<RemoteUpsert>> upsertRemote(List<LedgerEntry> entries);

  /// Puts a failed entry back in the queue for another attempt.
  ///
  /// The retry reuses the entry's idempotency key, which is what makes it safe:
  /// if the original request did reach the backend before it failed, the
  /// resubmission is an idempotent replay rather than a second transfer. Only
  /// a failed entry can be retried; anything else is already on its way.
  Future<Result<void>> retryFailed(String idempotencyKey);

  /// Marks the entry for [idempotencyKey] as accepted by the backend.
  Future<Result<void>> markSynced(String idempotencyKey);

  /// Marks the entry as rejected after all retries, with [reason] for
  /// diagnostics. The entry stays in the ledger, visibly failed.
  Future<Result<void>> markFailed(String idempotencyKey, String reason);
}
