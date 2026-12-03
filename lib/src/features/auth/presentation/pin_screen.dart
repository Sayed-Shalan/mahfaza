import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth_controller.dart';

/// The PIN pad screen, used in three modes: first-time setup (enter and
/// confirm) and daily unlock.
class PinScreen extends ConsumerStatefulWidget {
  const PinScreen({super.key, required this.isSetup});

  final bool isSetup;

  @override
  ConsumerState<PinScreen> createState() => _PinScreenState();
}

class _PinScreenState extends ConsumerState<PinScreen> {
  String _entered = '';
  String? _firstPin;
  bool _biometricsShown = false;

  static const _pinLength = 6;

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final theme = Theme.of(context);

    if (!widget.isSetup && !_biometricsShown) {
      _biometricsShown = true;
      _offerBiometrics();
    }

    final title = switch ((widget.isSetup, _firstPin)) {
      (true, null) => 'Create your PIN',
      (true, _) => 'Confirm your PIN',
      (false, _) => 'Enter your PIN',
    };

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const Spacer(),
            Text(title, style: theme.textTheme.headlineSmall),
            const SizedBox(height: 24),
            Semantics(
              label: '$_pinLength digit PIN, ${_entered.length} entered',
              liveRegion: true,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < _pinLength; i++)
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: Icon(
                        i < _entered.length
                            ? Icons.circle
                            : Icons.circle_outlined,
                        size: 16,
                      ),
                    ),
                ],
              ),
            ),
            if (authState.errorMessage != null) ...[
              const SizedBox(height: 8),
              Text(
                authState.errorMessage!,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
            const Spacer(),
            _PinPad(
              onDigit: _onDigit,
              onDelete: _onDelete,
              onBiometrics: widget.isSetup ? null : _onBiometricsPressed,
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Future<void> _offerBiometrics() async {
    final controller = ref.read(authControllerProvider.notifier);
    if (await controller.biometricsAvailable()) {
      await controller.unlockWithBiometrics();
    }
  }

  void _onDigit(String digit) {
    if (_entered.length >= _pinLength) return;
    setState(() => _entered += digit);
    if (_entered.length == _pinLength) {
      _submit();
    }
  }

  void _onDelete() {
    if (_entered.isEmpty) return;
    setState(() => _entered = _entered.substring(0, _entered.length - 1));
  }

  void _onBiometricsPressed() {
    ref.read(authControllerProvider.notifier).unlockWithBiometrics();
  }

  Future<void> _submit() async {
    final controller = ref.read(authControllerProvider.notifier);
    if (widget.isSetup) {
      final first = _firstPin;
      if (first == null) {
        setState(() {
          _firstPin = _entered;
          _entered = '';
        });
        return;
      }
      if (first != _entered) {
        setState(() {
          _firstPin = null;
          _entered = '';
        });
        // Surface the mismatch through the shared error line.
        controller.reportError('PINs do not match. Try again.');
        return;
      }
      await controller.setUpPin(_entered);
    } else {
      final unlocked = await controller.verifyPin(_entered);
      if (!unlocked && mounted) {
        setState(() => _entered = '');
      }
    }
  }
}

class _PinPad extends StatelessWidget {
  const _PinPad({
    required this.onDigit,
    required this.onDelete,
    this.onBiometrics,
  });

  final ValueChanged<String> onDigit;
  final VoidCallback onDelete;
  final VoidCallback? onBiometrics;

  @override
  Widget build(BuildContext context) {
    const keys = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['bio', '0', 'del'],
    ];
    return Column(
      children: [
        for (final row in keys)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final key in row)
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: switch (key) {
                    'bio' => _PadButton(
                      semanticLabel: 'Unlock with biometrics',
                      onTap: onBiometrics,
                      child: Icon(
                        Icons.fingerprint,
                        color: onBiometrics == null ? Colors.transparent : null,
                      ),
                    ),
                    'del' => _PadButton(
                      semanticLabel: 'Delete digit',
                      onTap: onDelete,
                      child: const Icon(Icons.backspace_outlined),
                    ),
                    _ => _PadButton(
                      semanticLabel: 'Digit $key',
                      onTap: () => onDigit(key),
                      child: Text(
                        key,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ),
                  },
                ),
            ],
          ),
      ],
    );
  }
}

class _PadButton extends StatelessWidget {
  const _PadButton({
    required this.semanticLabel,
    required this.onTap,
    required this.child,
  });

  final String semanticLabel;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: semanticLabel,
      onTap: onTap,
      child: ExcludeSemantics(
        child: InkWell(
          onTap: onTap,
          excludeFromSemantics: true,
          customBorder: const CircleBorder(),
          child: SizedBox(width: 72, height: 72, child: Center(child: child)),
        ),
      ),
    );
  }
}
