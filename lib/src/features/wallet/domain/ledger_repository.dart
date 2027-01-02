import '../../../core/domain/result.dart';
import 'ledger_entry.dart';
import 'month_flow.dart';

/// What one pull did to the local ledger.
final class RemoteUpsert {
  const RemoteUpsert({
    required this.inserted,
    required this.reconciled,
    this.diverged = 0,
  });

  /// Entries this device did not have.
  final int inserted;

  /// Pending local entries the backend already held, now marked synced.
  final int reconciled;

  /// Pending local entries the backend holds a *different* version of.
  ///
  /// They are not marked synced: the two copies disagree about the money, so
  /// the entry is surfaced as failed with the difference named rather than
  /// quietly reported as landed.
  final int diverged;

  @override
  String toString() =>
      'RemoteUpsert(inserted: $inserted, reconciled: $reconciled, '
      'diverged: $diverged)';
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
  /// already has is left as it is, except for a pending local write the
  /// backend turns out to hold: when both copies agree it is marked synced
  /// (our write landed while we were offline, and leaving it pending would
  /// show a finished transfer as unfinished forever); when they disagree it is
  /// marked failed with the difference recorded, because a resend is an
  /// idempotent replay and cannot repair a disagreement the backend already
  /// stored.
  Future<Result<RemoteUpsert>> upsertRemote(List<LedgerEntry> entries);

  /// What moved in and out during [month], counting only entries that stand.
  ///
  /// The same rule as the balance (ADR 0010): a failed entry is money that did
  /// not move, so it is in neither total.
  Stream<MonthFlow> watchMonthFlow(String accountId, DateTime month);

  /// Puts a failed entry back in the queue for another attempt.
  ///
  /// The retry reuses the entry's idempotency key, which is what makes it safe:
  /// if the original request did reach the backend before it failed, the
  /// resubmission is an idempotent replay rather than a second transfer. Only
  /// a failed entry can be retried; anything else is already on its way.
  Future<Result<void>> retryFailed(String idempotencyKey);

  /// Where the amount an accepted entry replaced is kept.
  static String acceptedKey(String idempotencyKey) =>
      'acceptedDivergence:$idempotencyKey';

  /// Accepts the backend's amount for an entry it stored differently.
  ///
  /// ADR 0009 leaves the decision to the owner: this device wrote one amount,
  /// the backend holds another, and neither side may pick silently. Accepting
  /// means the backend's version is the truth of what happened, so the entry
  /// takes that amount, becomes synced, and stops being failed. The amount it
  /// replaced is kept in the sync metadata, because a money value that changed
  /// has to be traceable afterwards.
  Future<Result<void>> acceptRemoteAmount(String idempotencyKey);

  /// Marks the entry for [idempotencyKey] as accepted by the backend.
  Future<Result<void>> markSynced(String idempotencyKey);

  /// Marks the entry as rejected after all retries, with [reason] for
  /// diagnostics. The entry stays in the ledger, visibly failed.
  Future<Result<void>> markFailed(String idempotencyKey, String reason);
}
