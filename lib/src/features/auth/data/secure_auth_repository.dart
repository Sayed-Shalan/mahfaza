import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../core/domain/failure.dart';
import '../../../core/domain/result.dart';
import '../domain/auth_repository.dart';
import '../domain/pin_hasher.dart';

class SecureAuthRepository implements AuthRepository {
  SecureAuthRepository({
    required BiometricGateway biometrics,
    FlutterSecureStorage? storage,
    PinHasher? hasher,
  }) : _biometrics = biometrics,
       _storage = storage ?? const FlutterSecureStorage(),
       _hasher = hasher ?? PinHasher();

  static const _verifierKey = 'mahfaza_pin_verifier';
  static const _attemptsKey = 'mahfaza_pin_failed_attempts';
  static const maxAttempts = 5;

  final BiometricGateway _biometrics;
  final FlutterSecureStorage _storage;
  final PinHasher _hasher;

  @override
  Future<bool> hasPin() async {
    final verifier = await _storage.read(key: _verifierKey);
    return verifier != null && verifier.isNotEmpty;
  }

  @override
  Future<Result<void>> setUpPin(String pin) async {
    if (!_hasher.isWellFormed(pin)) {
      return const Result.err(ValidationFailure('PIN must be 6 digits'));
    }
    try {
      await _storage.write(
        key: _verifierKey,
        value: _hasher.createVerifier(pin),
      );
      await _storage.delete(key: _attemptsKey);
      return const Result.ok(null);
    } on Exception catch (error) {
      return Result.err(StorageFailure(error.toString()));
    }
  }

  @override
  Future<Result<bool>> verifyPin(String pin) async {
    try {
      final attempts = await _readAttempts();
      if (attempts >= maxAttempts) {
        return const Result.err(
          SecurityFailure(
            'Too many failed attempts. Use biometrics or reinstall.',
          ),
        );
      }
      final verifier = await _storage.read(key: _verifierKey);
      if (verifier == null) {
        return const Result.err(StorageFailure('No PIN verifier stored'));
      }
      final matches = _hasher.verify(pin, verifier);
      if (matches) {
        await _storage.delete(key: _attemptsKey);
      } else {
        await _storage.write(key: _attemptsKey, value: '${attempts + 1}');
      }
      return Result.ok(matches);
    } on Exception catch (error) {
      return Result.err(StorageFailure(error.toString()));
    }
  }

  @override
  Future<bool> biometricsAvailable() => _biometrics.isAvailable();

  @override
  Future<Result<bool>> unlockWithBiometrics() async {
    final result = await _biometrics.authenticate(reason: 'Unlock Mahfaza');
    if (result.valueOrNull == true) {
      // A successful biometric proves device possession strongly enough to
      // clear the PIN lockout; that is the documented recovery path.
      await _storage.delete(key: _attemptsKey);
    }
    return result;
  }

  Future<int> _readAttempts() async {
    final raw = await _storage.read(key: _attemptsKey);
    return raw == null ? 0 : int.tryParse(raw) ?? 0;
  }
}
