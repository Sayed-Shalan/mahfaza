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

  /// Whether the pass did nothing at all: nothing to send, nothing new from
  /// the backend, nothing reconciled, and nothing the backend disagreed with.
  ///
  /// A pass that settles a pending write or finds a disagreement did work even
  /// though no new entry arrived, and reporting that as "everything is synced"
  /// would hide exactly what the owner needs to see.
  bool get hadNothingToDo =>
      pushed.processed == 0 &&
      pulled.inserted == 0 &&
      pulled.reconciled == 0 &&
      pulled.diverged == 0;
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
      final failure = pulled.failureOrNull ?? profile.failureOrNull;
      if (failure == null) {
        // Freshness means "the last pass finished", not "the last pass had
        // something to send": a quiet pass still reached the backend, and the
        // screen would otherwise claim the wallet was never synced.
        await ref
            .read(outboxQueueProvider)
            .recordLastSync(DateTime.now().toUtc());
      }
      return SyncRun(
        pushed: pushed,
        pulled:
            pulled.valueOrNull ?? const PullSummary(fetched: 0, inserted: 0),
        failure: failure,
      );
    } finally {
      state = false;
      // The freshness line on the home screen reads the stored timestamp, so
      // it has to re-read it after the pass that just wrote it.
      ref.invalidate(lastSyncAtProvider);
    }
  }
}

final syncControllerProvider = NotifierProvider<SyncController, bool>(
  SyncController.new,
);
