import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mahfaza/src/core/domain/failure.dart';
import 'package:mahfaza/src/core/domain/result.dart';
import 'package:mahfaza/src/features/auth/data/secure_auth_repository.dart';
import 'package:mahfaza/src/features/auth/domain/auth_repository.dart';

class FakeBiometricGateway implements BiometricGateway {
  FakeBiometricGateway({this.available = true, this.nextResult = true});

  bool available;
  bool nextResult;
  var authenticateCalls = 0;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<Result<bool>> authenticate({required String reason}) async {
    authenticateCalls++;
    return Result.ok(nextResult);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SecureAuthRepository repository;
  late FakeBiometricGateway biometrics;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    biometrics = FakeBiometricGateway();
    repository = SecureAuthRepository(biometrics: biometrics);
  });

  group('PIN lifecycle', () {
    test('hasPin is false before setup and true after', () async {
      expect(await repository.hasPin(), isFalse);
      await repository.setUpPin('123456');
      expect(await repository.hasPin(), isTrue);
    });

    test('setup rejects a malformed PIN', () async {
      final result = await repository.setUpPin('12');
      expect(result.failureOrNull, isA<ValidationFailure>());
      expect(await repository.hasPin(), isFalse);
    });

    test('verify accepts the configured PIN and rejects others', () async {
      await repository.setUpPin('987654');
      expect((await repository.verifyPin('987654')).valueOrNull, isTrue);
      expect((await repository.verifyPin('000000')).valueOrNull, isFalse);
    });
  });

  group('lockout policy', () {
    test('locks out after five consecutive failures', () async {
      await repository.setUpPin('123456');
      for (var i = 0; i < 5; i++) {
        expect((await repository.verifyPin('999999')).valueOrNull, isFalse);
      }
      final locked = await repository.verifyPin('123456');
      expect(
        locked.failureOrNull,
        isA<SecurityFailure>(),
        reason: 'even the correct PIN is refused while locked out',
      );
    });

    test('a correct PIN resets the attempt counter', () async {
      await repository.setUpPin('123456');
      for (var i = 0; i < 4; i++) {
        await repository.verifyPin('999999');
      }
      expect((await repository.verifyPin('123456')).valueOrNull, isTrue);
      // Four more failures are allowed before lockout.
      for (var i = 0; i < 4; i++) {
        expect((await repository.verifyPin('999999')).valueOrNull, isFalse);
      }
    });

    test('a successful biometric unlock clears the lockout', () async {
      await repository.setUpPin('123456');
      for (var i = 0; i < 5; i++) {
        await repository.verifyPin('999999');
      }
      expect(
        (await repository.verifyPin('123456')).failureOrNull,
        isA<SecurityFailure>(),
      );

      final unlock = await repository.unlockWithBiometrics();
      expect(unlock.valueOrNull, isTrue);
      expect(biometrics.authenticateCalls, 1);
      expect((await repository.verifyPin('123456')).valueOrNull, isTrue);
    });

    test('a failed biometric attempt keeps the lockout', () async {
      biometrics.nextResult = false;
      await repository.setUpPin('123456');
      for (var i = 0; i < 5; i++) {
        await repository.verifyPin('999999');
      }
      await repository.unlockWithBiometrics();
      expect(
        (await repository.verifyPin('123456')).failureOrNull,
        isA<SecurityFailure>(),
      );
    });
  });

  group('biometrics', () {
    test('reports availability from the gateway', () async {
      expect(await repository.biometricsAvailable(), isTrue);
      biometrics.available = false;
      expect(await repository.biometricsAvailable(), isFalse);
    });
  });
}
