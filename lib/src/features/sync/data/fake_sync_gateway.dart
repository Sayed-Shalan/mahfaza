import '../../../core/domain/failure.dart';
import '../../../core/domain/result.dart';
import '../../wallet/domain/ledger_entry.dart';
import '../domain/sync_gateway.dart';
import '../domain/sync_operation.dart';

/// Simulated backend for the demo and for tests.
///
/// It behaves like the real contract: accepted idempotency keys are
/// remembered, so re-submitting one is an ok replay, never a duplicate.
/// Failures are injected by idempotency key to exercise the retry policy;
/// a key not listed in [rejectKeys] is accepted unless [rejectAll] is set.
class FakeSyncGateway implements SyncGateway {
  FakeSyncGateway({
    Set<String> rejectKeys = const {},
    this.rejectAll = false,
    this.latency = Duration.zero,
  }) : _rejectKeys = rejectKeys;

  final Set<String> _rejectKeys;
  final bool rejectAll;
  final Duration latency;

  /// Keys the "backend" has accepted; drives idempotent replays.
  final Set<String> accepted = {};

  /// Entries the "backend" holds for this account, as another device's writes
  /// would appear. Tests seed this to exercise the pull side.
  final List<LedgerEntry> remoteEntries = [];

  /// The cursor the last pull asked for, so tests can assert it advances.
  DateTime? lastSince;

  void seedRemote(List<LedgerEntry> entries) {
    remoteEntries
      ..clear()
      ..addAll(entries);
  }

  @override
  Future<Result<void>> submit(SyncOperation operation) async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    if (accepted.contains(operation.idempotencyKey)) {
      return const Result.ok(null);
    }
    if (rejectAll || _rejectKeys.contains(operation.idempotencyKey)) {
      return const Result.err(NetworkFailure('simulated backend rejection'));
    }
    accepted.add(operation.idempotencyKey);
    return const Result.ok(null);
  }

  @override
  Future<Result<List<LedgerEntry>>> fetchEntries({
    required String accountId,
    DateTime? since,
  }) async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    if (rejectAll) {
      return const Result.err(NetworkFailure('simulated backend rejection'));
    }
    lastSince = since;
    final entries = remoteEntries
        .where((entry) => entry.accountId == accountId)
        .where((entry) => since == null || !entry.createdAt.isBefore(since))
        .toList(growable: false);
    return Result.ok(entries);
  }
}
