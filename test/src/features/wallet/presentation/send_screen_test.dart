import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mahfaza/src/features/wallet/data/app_database.dart';
import 'package:mahfaza/src/features/wallet/data/drift_ledger_repository.dart';
import 'package:mahfaza/src/features/wallet/data/drift_wallet_repository.dart';
import 'package:mahfaza/src/features/wallet/data/providers.dart';
import 'package:mahfaza/src/features/wallet/domain/ledger_entry.dart';
import 'package:mahfaza/src/features/wallet/presentation/home_screen.dart';
import 'package:mahfaza/src/features/wallet/presentation/ledger_entry_tile.dart';

import '../../../../l10n_test_app.dart';

import '../../../../sqlite_test_setup.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    overrideSqliteForHostTests();
  });

  /// See home_screen_test.dart: drift's real event-loop timers require
  /// runAsync; the fake-time pump durations drive route animations.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<AppDatabase> setUpWallet(
    WidgetTester tester, {
    int topUpMinor = 100000,
  }) async {
    final db = AppDatabase.forTesting();
    final wallets = DriftWalletRepository(db);
    final ledger = DriftLedgerRepository(db);
    final account = await wallets.createAccount(
      ownerName: 'Sayed',
      currencyCode: 'EGP',
    );
    await ledger.record(
      accountId: account.valueOrNull!.id,
      kind: LedgerKind.topUp,
      amountMinor: topUpMinor,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: localizedTestApp(const HomeScreen()),
      ),
    );
    await settle(tester);
    return db;
  }

  Future<void> disposeAll(WidgetTester tester, AppDatabase db) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await settle(tester);
    await db.close();
  }

  testWidgets('sends a transfer and lands back on an updated home', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final db = await setUpWallet(tester);
      expect(find.text('EGP 1,000.00'), findsOneWidget);

      await tester.tap(find.text('Send'));
      await settle(tester);
      expect(find.text('Send money'), findsOneWidget);
      expect(find.text('Available: EGP 1,000.00'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextField, 'Recipient'),
        'Mona',
      );
      await tester.enterText(find.widgetWithText(TextField, 'Amount'), '250');
      await tester.enterText(
        find.widgetWithText(TextField, 'Note (optional)'),
        'Rent share',
      );
      await tester.tap(find.text('Confirm transfer'));
      await settle(tester);

      // Back on home: balance dropped, the transfer shows as pending.
      expect(find.text('EGP 750.00'), findsOneWidget);
      expect(find.widgetWithText(LedgerEntryTile, 'Sent'), findsOneWidget);
      expect(find.text('-EGP 250.00'), findsOneWidget);
      expect(find.textContaining('Mona'), findsWidgets);
      expect(find.text('Pending'), findsNWidgets(2));

      await disposeAll(tester, db);
    });
  });

  testWidgets('rejects a transfer above the balance', (tester) async {
    await tester.runAsync(() async {
      final db = await setUpWallet(tester, topUpMinor: 5000);

      await tester.tap(find.text('Send'));
      await settle(tester);
      await tester.enterText(
        find.widgetWithText(TextField, 'Recipient'),
        'Mona',
      );
      await tester.enterText(find.widgetWithText(TextField, 'Amount'), '75');
      await tester.tap(find.text('Confirm transfer'));
      await settle(tester);

      expect(
        find.text('Insufficient balance: you have EGP 50.00'),
        findsOneWidget,
      );
      // Still on the send screen, nothing recorded.
      expect(find.text('Send money'), findsOneWidget);

      await disposeAll(tester, db);
    });
  });

  testWidgets('requires a recipient', (tester) async {
    await tester.runAsync(() async {
      final db = await setUpWallet(tester);

      await tester.tap(find.text('Send'));
      await settle(tester);
      await tester.enterText(find.widgetWithText(TextField, 'Amount'), '10');
      await tester.tap(find.text('Confirm transfer'));
      await settle(tester);

      expect(find.text('Enter the recipient name'), findsOneWidget);

      await disposeAll(tester, db);
    });
  });

  testWidgets('rejects an unparseable amount', (tester) async {
    await tester.runAsync(() async {
      final db = await setUpWallet(tester);

      await tester.tap(find.text('Send'));
      await settle(tester);
      await tester.enterText(
        find.widgetWithText(TextField, 'Recipient'),
        'Mona',
      );
      await tester.enterText(find.widgetWithText(TextField, 'Amount'), '1.2.3');
      await tester.tap(find.text('Confirm transfer'));
      await settle(tester);

      expect(find.text('Enter a valid amount'), findsOneWidget);

      await disposeAll(tester, db);
    });
  });
}
