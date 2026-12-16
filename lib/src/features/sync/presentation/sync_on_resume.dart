import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'sync_controller.dart';

/// Syncs when the app comes back to the foreground.
///
/// A wallet is usually reopened after being away, which is exactly when the
/// outbox has writes to drain and the backend has news: the moment the app
/// resumes is a better sync trigger than a timer, because it costs nothing
/// while the app is closed and it runs when someone is about to look at the
/// numbers. The manual button stays for the impatient case.
class SyncOnResume extends ConsumerStatefulWidget {
  const SyncOnResume({super.key, required this.accountId, required this.child});

  final String accountId;
  final Widget child;

  @override
  ConsumerState<SyncOnResume> createState() => _SyncOnResumeState();
}

class _SyncOnResumeState extends ConsumerState<SyncOnResume>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    // The controller refuses to overlap runs, so a resume during a manual
    // sync is dropped rather than queued.
    ref.read(syncControllerProvider.notifier).run(widget.accountId);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
