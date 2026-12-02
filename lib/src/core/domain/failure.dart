/// A failure that crosses a layer boundary inside a [Result].
///
/// The hierarchy is deliberately small. Each subtype names a category the
/// caller can react to; the [message] is diagnostic text for logs, never
/// user-facing copy. User-facing strings come from the localization layer.
sealed class Failure {
  const Failure(this.message);

  final String message;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other.runtimeType == runtimeType &&
          other is Failure &&
          other.message == message);

  @override
  int get hashCode => Object.hash(runtimeType, message);

  @override
  String toString() => '$runtimeType($message)';
}

/// The remote service could not be reached: no connectivity, timeout, DNS.
final class NetworkFailure extends Failure {
  const NetworkFailure(super.message);
}

/// The remote service answered with an error (5xx, malformed payload).
final class RemoteFailure extends Failure {
  const RemoteFailure(super.message, {this.statusCode});

  final int? statusCode;

  @override
  bool operator ==(Object other) =>
      other is RemoteFailure &&
      other.message == message &&
      other.statusCode == statusCode;

  @override
  int get hashCode => Object.hash(runtimeType, message, statusCode);
}

/// A local persistence read or write failed.
final class StorageFailure extends Failure {
  const StorageFailure(super.message);
}

/// The caller supplied data that violates a domain rule.
final class ValidationFailure extends Failure {
  const ValidationFailure(super.message);
}

/// A sync operation hit a conflict it could not resolve automatically.
final class SyncConflictFailure extends Failure {
  const SyncConflictFailure(super.message);
}

/// Authentication, authorization, or device-security checks failed.
final class SecurityFailure extends Failure {
  const SecurityFailure(super.message);
}

/// Anything we did not model. Kept explicit so new cases force a decision.
final class UnexpectedFailure extends Failure {
  const UnexpectedFailure(super.message);
}
