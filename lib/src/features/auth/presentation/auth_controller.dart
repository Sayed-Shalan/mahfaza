import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/providers.dart';
import '../domain/auth_repository.dart';

/// Where the app stands on device access.
enum AuthStatus { unknown, needsSetup, locked, unlocked }

/// User-facing auth failures, typed so the presentation layer localizes
/// them. Repository failures still travel as diagnostic [AuthState.errorMessage].
enum AuthUserError { wrongPin, pinsDoNotMatch }

class AuthState {
  const AuthState({
    required this.status,
    this.userError,
    this.errorMessage,
    this.busy = false,
  });

  final AuthStatus status;

  /// Typed user-facing error, localized by the widget that renders it.
  final AuthUserError? userError;

  /// Diagnostic text for the last repository failure, shown under the PIN pad.
  final String? errorMessage;
  final bool busy;

  AuthState copyWith({
    AuthStatus? status,
    AuthUserError? Function()? userError,
    String? Function()? errorMessage,
    bool? busy,
  }) {
    return AuthState(
      status: status ?? this.status,
      userError: userError != null ? userError() : this.userError,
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
    state = state.copyWith(
      busy: true,
      userError: () => null,
      errorMessage: () => null,
    );
    final result = await _repository.setUpPin(pin);
    state = result.fold(
      (_) => const AuthState(status: AuthStatus.unlocked),
      (failure) =>
          state.copyWith(busy: false, errorMessage: () => failure.message),
    );
    return state.status == AuthStatus.unlocked;
  }

  Future<bool> verifyPin(String pin) async {
    state = state.copyWith(
      busy: true,
      userError: () => null,
      errorMessage: () => null,
    );
    final result = await _repository.verifyPin(pin);
    return result.fold(
      (matches) {
        if (matches) {
          state = const AuthState(status: AuthStatus.unlocked);
          return true;
        }
        state = state.copyWith(
          busy: false,
          userError: () => AuthUserError.wrongPin,
        );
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

  /// Surfaces a UI-level failure (like a PIN mismatch during setup) through
  /// the same channel as repository failures, typed for localization.
  void reportUserError(AuthUserError error) {
    state = state.copyWith(userError: () => error);
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);
