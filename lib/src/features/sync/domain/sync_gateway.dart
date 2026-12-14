import '../../../core/domain/result.dart';
import '../../wallet/domain/ledger_entry.dart';
import 'sync_operation.dart';

/// The backend the outbox drains into.
///
/// Implementations must be idempotent: re-submitting an operation whose
/// [SyncOperation.idempotencyKey] was already accepted returns ok, never a
/// duplicate side effect. That contract is what makes offline retries safe
/// (see ADR 0003).
abstract interface class SyncGateway {
  /// Delivers [operation] to the backend. An [Err] result means the
  /// operation stays in the queue for retry.
  Future<Result<void>> submit(SyncOperation operation);

  /// Ledger entries the backend holds for [accountId], newest last, created
  /// after [since] when a cursor is given.
  ///
  /// The push side answers "did my writes land?"; this answers "what happened
  /// while I was offline?", which is the other half of being offline-first.
  /// Returned entries are already accepted by the backend, so they arrive
  /// locally as synced.
  Future<Result<List<LedgerEntry>>> fetchEntries({
    required String accountId,
    DateTime? since,
  });
}
