import '../../../core/domain/result.dart';
import 'ledger_entry.dart';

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

  /// Stores entries that came from the backend as synced, skipping any this
  /// device already has. Returns how many rows were actually inserted, so a
  /// caller can tell "nothing new" from "pulled nothing".
  Future<Result<int>> upsertRemote(List<LedgerEntry> entries);

  /// Marks the entry for [idempotencyKey] as accepted by the backend.
  Future<Result<void>> markSynced(String idempotencyKey);

  /// Marks the entry as rejected after all retries, with [reason] for
  /// diagnostics. The entry stays in the ledger, visibly failed.
  Future<Result<void>> markFailed(String idempotencyKey, String reason);
}
