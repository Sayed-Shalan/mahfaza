import '../../../core/domain/result.dart';

/// Device-level biometric gate, abstracted so tests can fake the platform.
abstract interface class BiometricGateway {
  /// Whether the device can offer biometrics or device credentials right now.
  Future<bool> isAvailable();

  /// Prompts the user. Returns true only on a successful match.
  Future<Result<bool>> authenticate({required String reason});
}

/// The device lock for the wallet: a local PIN with an optional biometric
/// shortcut.
///
/// This gates access to the app on this device only. It is not account
/// authentication against a server; see the threat model.
abstract interface class AuthRepository {
  /// Whether a PIN has been set up on this device.
  Future<bool> hasPin();

  /// Stores a verifier for [pin]. The PIN itself is never persisted.
  Future<Result<void>> setUpPin(String pin);

  /// Checks [pin] against the stored verifier, applying the lockout policy:
  /// after [maxAttempts] consecutive failures the repository reports
  /// [SecurityFailure] until [resetAttempts] is called with a correct PIN.
  Future<Result<bool>> verifyPin(String pin);

  /// Biometric/device-credential unlock, when the hardware offers it.
  Future<bool> biometricsAvailable();

  Future<Result<bool>> unlockWithBiometrics();
}
