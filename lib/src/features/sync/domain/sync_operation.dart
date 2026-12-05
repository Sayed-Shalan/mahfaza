/// One unit of work waiting to reach the backend.
///
/// The payload is opaque to the engine: the outbox row owns serialization,
/// the gateway owns interpretation. The engine only moves operations
/// through their lifecycle (pending, retried, done, poison).
final class SyncOperation {
  const SyncOperation({
    required this.id,
    required this.idempotencyKey,
    required this.operationType,
    required this.payload,
    required this.attempts,
    required this.createdAt,
  });

  final String id;

  /// Client-generated key the backend uses to deduplicate retries.
  final String idempotencyKey;

  final String operationType;
  final Map<String, Object?> payload;
  final int attempts;
  final DateTime createdAt;
}
