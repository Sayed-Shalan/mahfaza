import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mahfaza/src/core/domain/result.dart';
import 'package:mahfaza/src/features/auth/data/providers.dart';
import 'package:mahfaza/src/features/auth/data/secure_auth_repository.dart';
import 'package:mahfaza/src/features/auth/domain/auth_repository.dart';
import 'package:mahfaza/src/core/domain/currency.dart';
import 'package:mahfaza/src/core/domain/money.dart';
import 'package:mahfaza/src/features/auth/presentation/auth_gate.dart';
import 'package:mahfaza/src/features/wallet/presentation/wallet_providers.dart';

import '../../../../l10n_test_app.dart';

class FakeBiometricGateway implements BiometricGateway {
  @override
  Future<bool> isAvailable() async => false;

  @override
  Future<Result<bool>> authenticate({required String reason}) async =>
      const Result.ok(false);
}

Widget buildSubject({required bool withPin}) {
  FlutterSecureStorage.setMockInitialValues({});
  final repository = SecureAuthRepository(biometrics: FakeBiometricGateway());
  if (withPin) {
    repository.setUpPin('123456');
  }
  return ProviderScope(
    overrides: [
      authRepositoryProvider.overrideWithValue(repository),
      // Unlocking lands on the wallet home; fake its streams so the auth
      // tests do not need a database.
      primaryAccountProvider.overrideWith((ref) => Stream.value(null)),
      balanceProvider.overrideWith(
        (ref) => Stream.value(Money.zero(Currency.egp)),
      ),
      ledgerEntriesProvider.overrideWith((ref) => Stream.value(const [])),
    ],
    child: localizedTestApp(const AuthGate()),
  );
}

Future<void> enterPin(WidgetTester tester, String pin) async {
  for (final digit in pin.split('')) {
    await tester.tap(find.bySemanticsLabel('Digit $digit'));
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('first launch walks through PIN setup and confirms', (
    tester,
  ) async {
    await tester.pumpWidget(buildSubject(withPin: false));
    await tester.pumpAndSettle();

    expect(find.text('Create your PIN'), findsOneWidget);
    await enterPin(tester, '246810');

    expect(find.text('Confirm your PIN'), findsOneWidget);
    await enterPin(tester, '246810');

    expect(
      find.text('Set up your wallet'),
      findsOneWidget,
      reason: 'unlocking after setup lands on the wallet home',
    );

    // Unmount and flush drift's stream-update timer (a Timer.run the
    // widget-test binding would otherwise fail on as still pending).
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pump();
  });

  testWidgets('mismatched confirmation restarts setup with an error', (
    tester,
  ) async {
    await tester.pumpWidget(buildSubject(withPin: false));
    await tester.pumpAndSettle();

    await enterPin(tester, '246810');
    await enterPin(tester, '111111');

    expect(find.text('PINs do not match. Try again.'), findsOneWidget);
    expect(find.text('Create your PIN'), findsOneWidget);
  });

  testWidgets('a wrong PIN shows an error, the right PIN unlocks', (
    tester,
  ) async {
    await tester.pumpWidget(buildSubject(withPin: true));
    await tester.pumpAndSettle();

    expect(find.text('Enter your PIN'), findsOneWidget);
    await enterPin(tester, '000000');
    expect(find.text('Wrong PIN'), findsOneWidget);

    await enterPin(tester, '123456');
    expect(find.text('Set up your wallet'), findsOneWidget);

    // Unmount and flush drift's stream-update timer (a Timer.run the
    // widget-test binding would otherwise fail on as still pending).
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pump();
  });

  testWidgets('delete removes the last digit', (tester) async {
    await tester.pumpWidget(buildSubject(withPin: true));
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('Digit 1'));
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Digit 2'));
    await tester.pump();
    expect(find.bySemanticsLabel('6 digit PIN, 2 entered'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Delete digit'));
    await tester.pump();
    expect(find.bySemanticsLabel('6 digit PIN, 1 entered'), findsOneWidget);
  });
}
