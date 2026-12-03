import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

import '../../../core/domain/failure.dart';
import '../../../core/domain/result.dart';
import '../domain/auth_repository.dart';

/// Biometric gate backed by the platform (fingerprint, face, or device
/// credentials) through local_auth.
class LocalAuthBiometricGateway implements BiometricGateway {
  LocalAuthBiometricGateway({LocalAuthentication? localAuth})
    : _localAuth = localAuth ?? LocalAuthentication();

  final LocalAuthentication _localAuth;

  @override
  Future<bool> isAvailable() async {
    try {
      final canCheck = await _localAuth.canCheckBiometrics;
      final supported = await _localAuth.isDeviceSupported();
      return canCheck || supported;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<Result<bool>> authenticate({required String reason}) async {
    try {
      final didAuthenticate = await _localAuth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: false,
        ),
      );
      return Result.ok(didAuthenticate);
    } on PlatformException catch (error) {
      return Result.err(
        SecurityFailure(error.message ?? 'Biometric prompt failed'),
      );
    }
  }
}
