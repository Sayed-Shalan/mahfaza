import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mahfaza/main.dart';
import 'package:mahfaza/src/core/domain/result.dart';
import 'package:mahfaza/src/features/auth/data/providers.dart';
import 'package:mahfaza/src/features/auth/data/secure_auth_repository.dart';
import 'package:mahfaza/src/features/auth/domain/auth_repository.dart';

import 'prefs_helper.dart';

class _NoBiometrics implements BiometricGateway {
  @override
  Future<bool> isAvailable() async => false;

  @override
  Future<Result<bool>> authenticate({required String reason}) async =>
      const Result.ok(false);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('app boots into first-run PIN setup', (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    final prefs = await sharedPreferencesOverride();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          prefs,
          authRepositoryProvider.overrideWithValue(
            SecureAuthRepository(biometrics: _NoBiometrics()),
          ),
        ],
        child: const MahfazaApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Create your PIN'), findsOneWidget);
  });
}
