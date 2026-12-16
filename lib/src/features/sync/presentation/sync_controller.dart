import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/domain/failure.dart';
import '../data/providers.dart';
import '../domain/sync_engine.dart';

/// What one full sync run did.
final class SyncRun {
  const SyncRun({required this.pushed, required this.pulled, this.failure});

  final SyncSummary pushed;
  final PullSummary pulled;

  /// Set when the pull or the profile reconciliation failed. The push summary
  /// is still meaningful in that case, so the run is reported rather than
  /// thrown away.
  final Failure? failure;

  bool get hadNothingToDo => pushed.processed == 0 && pulled.inserted == 0;
}

/// One place that knows what "sync" means for this app.
///
/// The order matters and is not obvious: drain the outbox, then pull what the
/// backend holds, then reconcile the mutable profile. Keeping it here means
/// the button and the resume observer cannot drift apart, and the guard means
/// a resume during a manual sync does not start a second overlapping pass.
class SyncController extends Notifier<bool> {
  @override
  bool build() => false;

  /// Runs a full sync. Returns null when a run is already in flight.
  Future<SyncRun?> run(String accountId) async {
    if (state) return null;
    state = true;
    try {
      final engine = ref.read(syncEngineProvider);
      final pushed = await engine.syncOnce();
      final pulled = await engine.pullOnce(accountId);
      final profile = await ref.read(profileSyncServiceProvider).reconcile();
      return SyncRun(
        pushed: pushed,
        pulled:
            pulled.valueOrNull ?? const PullSummary(fetched: 0, inserted: 0),
        failure: pulled.failureOrNull ?? profile.failureOrNull,
      );
    } finally {
      state = false;
    }
  }
}

final syncControllerProvider = NotifierProvider<SyncController, bool>(
  SyncController.new,
);
