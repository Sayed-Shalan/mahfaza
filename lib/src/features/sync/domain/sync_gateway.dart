import '../../../core/domain/result.dart';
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
}
