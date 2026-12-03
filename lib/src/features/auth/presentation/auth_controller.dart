import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/providers.dart';
import '../domain/auth_repository.dart';

/// Where the app stands on device access.
enum AuthStatus { unknown, needsSetup, locked, unlocked }

class AuthState {
  const AuthState({required this.status, this.errorMessage, this.busy = false});

  final AuthStatus status;

  /// Diagnostic text for the last failed attempt, shown under the PIN pad.
  final String? errorMessage;
  final bool busy;

  AuthState copyWith({
    AuthStatus? status,
    String? Function()? errorMessage,
    bool? busy,
  }) {
    return AuthState(
      status: status ?? this.status,
      errorMessage: errorMessage != null ? errorMessage() : this.errorMessage,
      busy: busy ?? this.busy,
    );
  }
}

class AuthController extends Notifier<AuthState> {
  AuthRepository get _repository => ref.read(authRepositoryProvider);

  @override
  AuthState build() {
    _bootstrap();
    return const AuthState(status: AuthStatus.unknown);
  }

  Future<void> _bootstrap() async {
    final hasPin = await _repository.hasPin();
    state = AuthState(
      status: hasPin ? AuthStatus.locked : AuthStatus.needsSetup,
    );
  }

  Future<bool> setUpPin(String pin) async {
    state = state.copyWith(busy: true, errorMessage: () => null);
    final result = await _repository.setUpPin(pin);
    state = result.fold(
      (_) => const AuthState(status: AuthStatus.unlocked),
      (failure) =>
          state.copyWith(busy: false, errorMessage: () => failure.message),
    );
    return state.status == AuthStatus.unlocked;
  }

  Future<bool> verifyPin(String pin) async {
    state = state.copyWith(busy: true, errorMessage: () => null);
    final result = await _repository.verifyPin(pin);
    return result.fold(
      (matches) {
        if (matches) {
          state = const AuthState(status: AuthStatus.unlocked);
          return true;
        }
        state = state.copyWith(busy: false, errorMessage: () => 'Wrong PIN');
        return false;
      },
      (failure) {
        state = state.copyWith(
          busy: false,
          errorMessage: () => failure.message,
        );
        return false;
      },
    );
  }

  Future<void> unlockWithBiometrics() async {
    final result = await _repository.unlockWithBiometrics();
    result.fold(
      (matches) {
        if (matches) {
          state = const AuthState(status: AuthStatus.unlocked);
        }
      },
      (failure) {
        state = state.copyWith(errorMessage: () => failure.message);
      },
    );
  }

  Future<bool> biometricsAvailable() => _repository.biometricsAvailable();

  /// Surfaces a UI-level error (like a PIN mismatch during setup) through
  /// the same channel as repository failures.
  void reportError(String message) {
    state = state.copyWith(errorMessage: () => message);
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);
