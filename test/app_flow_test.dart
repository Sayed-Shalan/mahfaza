import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mahfaza/main.dart';
import 'package:mahfaza/src/core/domain/result.dart';
import 'package:mahfaza/src/features/auth/data/providers.dart';
import 'package:mahfaza/src/features/auth/data/secure_auth_repository.dart';
import 'package:mahfaza/src/features/auth/domain/auth_repository.dart';
import 'package:mahfaza/src/features/wallet/data/app_database.dart';
import 'package:mahfaza/src/features/wallet/data/providers.dart';

import 'prefs_helper.dart';
import 'sqlite_test_setup.dart';

class _NoBiometrics implements BiometricGateway {
  @override
  Future<bool> isAvailable() async => false;

  @override
  Future<Result<bool>> authenticate({required String reason}) async =>
      const Result.ok(false);
}

/// End-to-end journey through the real app widget: first-run PIN, wallet
/// creation, top up, send, then a sync pass that clears the pending state.
/// Only the platform edges are faked (secure storage, biometrics, the
/// in-memory database); every screen, controller and repository is real.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(overrideSqliteForHostTests);

  // Drift streams notify through real timers: see home_screen_test.dart.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> enterPin(WidgetTester tester, String pin) async {
    for (final digit in pin.split('')) {
      await tester.tap(find.bySemanticsLabel('Digit $digit'));
      await tester.pump();
    }
    await settle(tester);
  }

  testWidgets('PIN, wallet, top up, send, sync', (tester) async {
    await tester.runAsync(() async {
      FlutterSecureStorage.setMockInitialValues({});
      final db = AppDatabase.forTesting();
      final prefs = await sharedPreferencesOverride();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            prefs,
            authRepositoryProvider.overrideWithValue(
              SecureAuthRepository(biometrics: _NoBiometrics()),
            ),
            appDatabaseProvider.overrideWithValue(db),
          ],
          child: const MahfazaApp(),
        ),
      );
      await settle(tester);

      // First run: create and confirm a PIN.
      expect(find.text('Create your PIN'), findsOneWidget);
      await enterPin(tester, '135790');
      expect(find.text('Confirm your PIN'), findsOneWidget);
      await enterPin(tester, '135790');

      // Wallet creation.
      expect(find.text('Set up your wallet'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Owner name'),
        'Sayed',
      );
      await tester.tap(find.text('Create wallet'));
      await settle(tester);
      expect(find.text('EGP 0.00'), findsOneWidget);

      // Top up 500.
      await tester.tap(find.text('Top up'));
      await settle(tester);
      await tester.enterText(find.widgetWithText(TextField, 'Amount'), '500');
      await tester.tap(find.text('Confirm top up'));
      await settle(tester);
      expect(find.text('EGP 500.00'), findsWidgets);

      // Send 120.
      await tester.tap(find.text('Send'));
      await settle(tester);
      await tester.enterText(
        find.widgetWithText(TextField, 'Recipient'),
        'Mona',
      );
      await tester.enterText(find.widgetWithText(TextField, 'Amount'), '120');
      await tester.tap(find.text('Confirm transfer'));
      await settle(tester);
      expect(find.text('EGP 380.00'), findsOneWidget);
      expect(find.text('Pending'), findsNWidgets(2));

      // A sync pass acknowledges both entries.
      await tester.tap(find.byIcon(Icons.sync));
      await settle(tester);
      expect(find.text('Pending'), findsNothing);
      expect(find.text('EGP 380.00'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await settle(tester);
      await db.close();
    });
  });
}
