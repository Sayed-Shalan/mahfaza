import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth_controller.dart';
import 'pin_screen.dart';

/// Gates the whole app behind device access. The wallet home lands in the
/// next milestone; for now unlocking shows a placeholder.
class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(authControllerProvider).status;
    return switch (status) {
      AuthStatus.unknown => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      AuthStatus.needsSetup => const PinScreen(isSetup: true),
      AuthStatus.locked => const PinScreen(isSetup: false),
      AuthStatus.unlocked => const Scaffold(
        body: Center(child: Text('Mahfaza')),
      ),
    };
  }
}
