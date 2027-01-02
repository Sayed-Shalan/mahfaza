import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mahfaza/src/core/domain/currency.dart';
import 'package:mahfaza/src/core/domain/money.dart';
import 'package:mahfaza/src/features/sync/data/fake_sync_gateway.dart';
import 'package:mahfaza/src/features/sync/data/providers.dart';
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

  /// Drift notifies stream listeners through real event-loop timers, which
  /// the widget-test fake-async zone would leave pending forever, so each
  /// test runs inside `runAsync` with short real delays instead of
  /// pumpAndSettle.
  /// Short real delays let drift's event-loop timers fire; the fake-time
  /// pump durations drive animations (sheet transitions stay frozen at 0.0
  /// without them).
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('without an account, shows setup and creates the wallet', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final db = AppDatabase.forTesting();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: localizedTestApp(const HomeScreen()),
        ),
      );
      await settle(tester);
      expect(find.text('Set up your wallet'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextField, 'Owner name'),
        'Sayed',
      );
      await tester.tap(find.text('Create wallet'));
      await settle(tester);

      expect(find.text('Total balance'), findsOneWidget);
      expect(find.text('EGP 0.00'), findsOneWidget);
      expect(
        find.text('No transactions yet. Top up to get started.'),
        findsOneWidget,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await settle(tester);
      await db.close();
    });
  });

  testWidgets('shows the balance and recent entries with sync state', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final db = AppDatabase.forTesting();
      final wallets = DriftWalletRepository(db);
      final ledger = DriftLedgerRepository(db);
      final account = await wallets.createAccount(
        ownerName: 'Sayed',
        currencyCode: 'EGP',
      );
      final accountId = account.valueOrNull!.id;
      await ledger.record(
        accountId: accountId,
        kind: LedgerKind.topUp,
        amountMinor: 100000,
        note: 'Initial cash',
      );
      await ledger.record(
        accountId: accountId,
        kind: LedgerKind.transferOut,
        amountMinor: 15050,
        counterparty: 'Mona',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: localizedTestApp(const HomeScreen()),
        ),
      );
      await settle(tester);

      // 1000.00 in, 150.50 out.
      expect(find.text('EGP 849.50'), findsOneWidget);
      expect(find.widgetWithText(LedgerEntryTile, 'Top up'), findsOneWidget);
      expect(find.widgetWithText(LedgerEntryTile, 'Sent'), findsOneWidget);
      expect(find.text('+EGP 1,000.00'), findsOneWidget);
      expect(find.text('-EGP 150.50'), findsOneWidget);
      // Both entries are pending until the sync engine acknowledges them.
      expect(find.text('Pending'), findsNWidgets(2));

      await tester.pumpWidget(const SizedBox.shrink());
      await settle(tester);
      await db.close();
    });
  });

  testWidgets('says when the wallet last synced', (tester) async {
    await tester.runAsync(() async {
      final db = AppDatabase.forTesting();
      final wallets = DriftWalletRepository(db);
      await wallets.createAccount(ownerName: 'Sayed', currencyCode: 'EGP');

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: localizedTestApp(const HomeScreen()),
        ),
      );
      await settle(tester);
      expect(find.text('Not synced yet'), findsOneWidget);

      await tester.tap(find.byTooltip('Sync now'));
      await settle(tester);
      expect(find.text('Not synced yet'), findsNothing);
      expect(find.textContaining('Last synced'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await settle(tester);
      await db.close();
    });
  });

  testWidgets('a failed entry can be retried from the list', (tester) async {
    await tester.runAsync(() async {
      final db = AppDatabase.forTesting();
      final wallets = DriftWalletRepository(db);
      final ledger = DriftLedgerRepository(db);
      final account = await wallets.createAccount(
        ownerName: 'Sayed',
        currencyCode: 'EGP',
      );
      final recorded = await ledger.record(
        accountId: account.valueOrNull!.id,
        kind: LedgerKind.transferOut,
        amountMinor: 1500,
        counterparty: 'Mona',
      );
      await ledger.markFailed(
        recorded.valueOrNull!.idempotencyKey,
        'server rejected',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: localizedTestApp(const HomeScreen()),
        ),
      );
      await settle(tester);
      expect(find.text('Failed'), findsOneWidget);
      // The reason the backend gave is on the row, not just the word failed.
      expect(find.text('server rejected'), findsOneWidget);

      await tester.tap(find.text('Retry'));
      await settle(tester);

      expect(find.text('Queued for another attempt'), findsOneWidget);
      expect(find.text('Pending'), findsOneWidget);
      expect(find.text('Failed'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await settle(tester);
      await db.close();
    });
  });

  testWidgets('syncs when the app comes back to the foreground', (
    tester,
  ) async {
    await tester.runAsync(() async {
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
        amountMinor: 5000,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: localizedTestApp(const HomeScreen()),
        ),
      );
      await settle(tester);
      expect(find.text('Pending'), findsOneWidget);

      // Leaving and returning is the moment a wallet catches up.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settle(tester);

      expect(find.text('Pending'), findsNothing);
      expect(find.text('Synced'), findsNothing);
      expect(find.text('+EGP 50.00'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await settle(tester);
      await db.close();
    });
  });

  testWidgets('says how many entries the balance is holding back', (
    tester,
  ) async {
    await tester.runAsync(() async {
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
        amountMinor: 10000,
      );
      final rejected = await ledger.record(
        accountId: account.valueOrNull!.id,
        kind: LedgerKind.transferOut,
        amountMinor: 2500,
        counterparty: 'Mona',
      );
      await ledger.markFailed(
        rejected.valueOrNull!.idempotencyKey,
        'insufficient funds',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: localizedTestApp(const HomeScreen()),
        ),
      );
      await settle(tester);

      // The balance leaves the rejected transfer out (ADR 0010), so the screen
      // has to say why it is smaller than the list below it.
      expect(find.text('+EGP 100.00'), findsOneWidget);
      expect(
        find.text(
          '1 entry is not counted in this balance: the backend did not '
          'accept it.',
        ),
        findsOneWidget,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await settle(tester);
      await db.close();
    });
  });

  testWidgets('a sync that finds a disagreement says so instead of "synced"', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final db = AppDatabase.forTesting();
      final wallets = DriftWalletRepository(db);
      final ledger = DriftLedgerRepository(db);
      final account = await wallets.createAccount(
        ownerName: 'Sayed',
        currencyCode: 'EGP',
      );
      final recorded = (await ledger.record(
        accountId: account.valueOrNull!.id,
        kind: LedgerKind.transferOut,
        amountMinor: 15000,
        counterparty: 'Mona',
      )).valueOrNull!;
      // The backend holds the same write with a different amount. The push is
      // rejected so the entry is still pending when the pull runs, which is
      // the only state a pull compares against.
      final gateway = FakeSyncGateway(rejectKeys: {recorded.idempotencyKey})
        ..seedRemote([
          LedgerEntry(
            id: 'remote-diverged',
            accountId: recorded.accountId,
            kind: LedgerKind.transferOut,
            amount: Money(99000, Currency.egp),
            status: SyncStatus.synced,
            idempotencyKey: recorded.idempotencyKey,
            createdAt: recorded.createdAt,
            updatedAt: recorded.createdAt,
            counterparty: 'Mona',
          ),
        ]);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            syncGatewayProvider.overrideWithValue(gateway),
          ],
          child: localizedTestApp(const HomeScreen()),
        ),
      );
      await settle(tester);

      await tester.tap(find.byTooltip('Sync now'));
      await settle(tester);

      // The one outcome the owner has to act on is not folded into a count.
      expect(
        find.text(
          'The backend stored 1 entries differently than this device. '
          'Check the activity list.',
        ),
        findsOneWidget,
      );
      expect(find.text('Everything is synced'), findsNothing);
      // Nothing to send again, so the row offers no retry.
      expect(find.text('Retry'), findsNothing);
      // The row explains the difference with both amounts in the reader's
      // language, rather than showing a stored English sentence.
      expect(
        find.text('The backend holds EGP 990.00, this device has EGP 150.00'),
        findsOneWidget,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await settle(tester);
      await db.close();
    });
  });

  testWidgets('renders at 2x text scale without overflowing', (tester) async {
    await tester.runAsync(() async {
      final db = AppDatabase.forTesting();
      final wallets = DriftWalletRepository(db);
      final ledger = DriftLedgerRepository(db);
      final account = await wallets.createAccount(
        ownerName: 'Sayed Shalan',
        currencyCode: 'EGP',
      );
      await ledger.record(
        accountId: account.valueOrNull!.id,
        kind: LedgerKind.topUp,
        amountMinor: 12345678,
      );
      final rejected = await ledger.record(
        accountId: account.valueOrNull!.id,
        kind: LedgerKind.transferOut,
        amountMinor: 2500,
        counterparty: 'Mona',
      );
      await ledger.markFailed(
        rejected.valueOrNull!.idempotencyKey,
        'insufficient funds',
      );

      tester.view.physicalSize = const Size(720, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: localizedTestApp(const HomeScreen()),
          ),
        ),
      );
      await settle(tester);

      // A long balance, a long owner name, the uncounted notice and the
      // freshness line all stack here; double text size is where a fixed
      // height or a bare Row would show up as a yellow-and-black stripe.
      expect(tester.takeException(), isNull);
      expect(find.text('+EGP 123,456.78'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await settle(tester);
      await db.close();
    });
  });

  testWidgets('the owner can take the backend amount for a diverged entry', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final db = AppDatabase.forTesting();
      final wallets = DriftWalletRepository(db);
      final ledger = DriftLedgerRepository(db);
      final account = await wallets.createAccount(
        ownerName: 'Sayed',
        currencyCode: 'EGP',
      );
      final recorded = (await ledger.record(
        accountId: account.valueOrNull!.id,
        kind: LedgerKind.transferOut,
        amountMinor: 15000,
        counterparty: 'Mona',
      )).valueOrNull!;
      final gateway = FakeSyncGateway(rejectKeys: {recorded.idempotencyKey})
        ..seedRemote([
          LedgerEntry(
            id: 'remote-diverged',
            accountId: recorded.accountId,
            kind: LedgerKind.transferOut,
            amount: Money(99000, Currency.egp),
            status: SyncStatus.synced,
            idempotencyKey: recorded.idempotencyKey,
            createdAt: recorded.createdAt,
            updatedAt: recorded.createdAt,
            counterparty: 'Mona',
          ),
        ]);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            syncGatewayProvider.overrideWithValue(gateway),
          ],
          child: localizedTestApp(const HomeScreen()),
        ),
      );
      await settle(tester);
      await tester.tap(find.byTooltip('Sync now'));
      await settle(tester);

      // The disagreement is a dead end without an action; this is the action.
      await tester.tap(find.text("Use the backend's amount"));
      await settle(tester);

      final entry =
          (await ledger.watchEntries(account.valueOrNull!.id).first).single;
      expect(entry.amount.minorAmount, 99000);
      expect(entry.status, SyncStatus.synced);
      expect(find.text('Failed'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await settle(tester);
      await db.close();
    });
  });

  testWidgets('the activity filter narrows the list to what needs attention', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final db = AppDatabase.forTesting();
      final wallets = DriftWalletRepository(db);
      final ledger = DriftLedgerRepository(db);
      final account = await wallets.createAccount(
        ownerName: 'Sayed',
        currencyCode: 'EGP',
      );
      final accountId = account.valueOrNull!.id;
      final topUp = await ledger.record(
        accountId: accountId,
        kind: LedgerKind.topUp,
        amountMinor: 10000,
      );
      await ledger.markSynced(topUp.valueOrNull!.idempotencyKey);
      final rejected = await ledger.record(
        accountId: accountId,
        kind: LedgerKind.transferOut,
        amountMinor: 2500,
        counterparty: 'Mona',
      );
      await ledger.markFailed(
        rejected.valueOrNull!.idempotencyKey,
        'insufficient funds',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: localizedTestApp(const HomeScreen()),
        ),
      );
      await settle(tester);

      // Both entries are visible under All.
      expect(find.text('Mona'), findsOneWidget);
      expect(find.text('Failed'), findsWidgets);

      await tester.tap(find.widgetWithText(FilterChip, 'Needs attention'));
      await settle(tester);

      // Only the entry that needs the owner survives the filter.
      expect(find.text('Mona'), findsOneWidget);
      expect(find.text('insufficient funds'), findsOneWidget);
      expect(find.text('+EGP 100.00'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await settle(tester);
      await db.close();
    });
  });

  testWidgets('pulling the list down runs a sync', (tester) async {
    await tester.runAsync(() async {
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
        amountMinor: 5000,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: localizedTestApp(const HomeScreen()),
        ),
      );
      await settle(tester);
      expect(find.text('Pending'), findsOneWidget);

      // The gesture a phone user tries before looking for a button.
      await tester.fling(find.byType(ListView), const Offset(0, 400), 1200);
      await settle(tester);

      final entries = await ledger.watchEntries(account.valueOrNull!.id).first;
      expect(entries.single.status, SyncStatus.synced);
      expect(find.text('Pending'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await settle(tester);
      await db.close();
    });
  });

  testWidgets('shows what moved in and out this month', (tester) async {
    await tester.runAsync(() async {
      final db = AppDatabase.forTesting();
      final wallets = DriftWalletRepository(db);
      final ledger = DriftLedgerRepository(db);
      final account = await wallets.createAccount(
        ownerName: 'Sayed',
        currencyCode: 'EGP',
      );
      final accountId = account.valueOrNull!.id;
      await ledger.record(
        accountId: accountId,
        kind: LedgerKind.topUp,
        amountMinor: 20000,
      );
      await ledger.record(
        accountId: accountId,
        kind: LedgerKind.transferOut,
        amountMinor: 5000,
        counterparty: 'Mona',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: localizedTestApp(const HomeScreen()),
        ),
      );
      await settle(tester);

      // The balance says how much is there; this says whether the month was
      // calm.
      expect(
        find.text('This month: EGP 200.00 in, EGP 50.00 out'),
        findsOneWidget,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await settle(tester);
      await db.close();
    });
  });

  testWidgets('tapping an entry opens its full record', (tester) async {
    await tester.runAsync(() async {
      final db = AppDatabase.forTesting();
      final wallets = DriftWalletRepository(db);
      final ledger = DriftLedgerRepository(db);
      final account = await wallets.createAccount(
        ownerName: 'Sayed',
        currencyCode: 'EGP',
      );
      final recorded = (await ledger.record(
        accountId: account.valueOrNull!.id,
        kind: LedgerKind.transferOut,
        amountMinor: 1500,
        counterparty: 'Mona',
        note: 'Dinner',
      )).valueOrNull!;
      await ledger.markFailed(recorded.idempotencyKey, 'insufficient funds');

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: localizedTestApp(const HomeScreen()),
        ),
      );
      await settle(tester);

      await tester.tap(find.textContaining('Dinner'));
      await settle(tester);

      // The sheet carries what the row cannot: when it was created, when it
      // last changed, and the reason in full.
      expect(find.textContaining('Created '), findsOneWidget);
      expect(find.textContaining('Last changed '), findsOneWidget);
      expect(find.text('insufficient funds'), findsWidgets);

      await tester.pumpWidget(const SizedBox.shrink());
      await settle(tester);
      await db.close();
    });
  });

  testWidgets('an accepted amount shows what it replaced', (tester) async {
    await tester.runAsync(() async {
      final db = AppDatabase.forTesting();
      final wallets = DriftWalletRepository(db);
      final ledger = DriftLedgerRepository(db);
      final account = await wallets.createAccount(
        ownerName: 'Sayed',
        currencyCode: 'EGP',
      );
      final recorded = (await ledger.record(
        accountId: account.valueOrNull!.id,
        kind: LedgerKind.transferOut,
        amountMinor: 15000,
        counterparty: 'Mona',
      )).valueOrNull!;
      final gateway = FakeSyncGateway(rejectKeys: {recorded.idempotencyKey})
        ..seedRemote([
          LedgerEntry(
            id: 'remote-diverged',
            accountId: recorded.accountId,
            kind: LedgerKind.transferOut,
            amount: Money(99000, Currency.egp),
            status: SyncStatus.synced,
            idempotencyKey: recorded.idempotencyKey,
            createdAt: recorded.createdAt,
            updatedAt: recorded.createdAt,
            counterparty: 'Mona',
          ),
        ]);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            syncGatewayProvider.overrideWithValue(gateway),
          ],
          child: localizedTestApp(const HomeScreen()),
        ),
      );
      await settle(tester);
      await tester.tap(find.byTooltip('Sync now'));
      await settle(tester);
      await tester.tap(find.text("Use the backend's amount"));
      await settle(tester);

      await tester.tap(find.textContaining('Mona'));
      await settle(tester);

      // The replaced amount is stored, so the sheet can say what changed.
      expect(find.text('It replaced EGP 150.00'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await settle(tester);
      await db.close();
    });
  });

  testWidgets('edits the account holder and shows the new name', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final db = AppDatabase.forTesting();
      final wallets = DriftWalletRepository(db);
      final account = await wallets.createAccount(
        ownerName: 'Sayed',
        currencyCode: 'EGP',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: localizedTestApp(const HomeScreen()),
        ),
      );
      await settle(tester);
      expect(find.text('Account holder: Sayed'), findsOneWidget);

      await tester.tap(find.byTooltip('Edit account holder'));
      await settle(tester);
      await tester.enterText(
        find.widgetWithText(TextField, 'Owner name'),
        'Sayed Shalan',
      );
      await tester.tap(find.text('Save'));
      await settle(tester);

      expect(find.text('Account holder: Sayed Shalan'), findsOneWidget);
      final profile = await wallets.profileOf(account.valueOrNull!.id);
      expect(profile?.ownerName, 'Sayed Shalan');
      expect(profile?.revision, 2);

      await tester.pumpWidget(const SizedBox.shrink());
      await settle(tester);
      await db.close();
    });
  });

  testWidgets('top up records an entry and updates the balance', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final db = AppDatabase.forTesting();
      final wallets = DriftWalletRepository(db);
      await wallets.createAccount(ownerName: 'Sayed', currencyCode: 'EGP');

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: localizedTestApp(const HomeScreen()),
        ),
      );
      await settle(tester);
      expect(find.text('EGP 0.00'), findsOneWidget);

      await tester.tap(find.text('Top up'));
      await settle(tester);
      await tester.enterText(find.widgetWithText(TextField, 'Amount'), '25.50');
      await tester.enterText(
        find.widgetWithText(TextField, 'Note (optional)'),
        'Pocket money',
      );
      await tester.tap(find.text('Confirm top up'));
      await settle(tester);

      expect(find.text('EGP 25.50'), findsOneWidget);
      expect(find.text('+EGP 25.50'), findsOneWidget);
      expect(find.textContaining('Pocket money'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await settle(tester);
      await db.close();
    });
  });

  testWidgets('rejects an invalid top-up amount', (tester) async {
    await tester.runAsync(() async {
      final db = AppDatabase.forTesting();
      final wallets = DriftWalletRepository(db);
      await wallets.createAccount(ownerName: 'Sayed', currencyCode: 'EGP');

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: localizedTestApp(const HomeScreen()),
        ),
      );
      await settle(tester);

      await tester.tap(find.text('Top up'));
      await settle(tester);
      await tester.enterText(find.widgetWithText(TextField, 'Amount'), 'abc');
      await tester.tap(find.text('Confirm top up'));
      await settle(tester);

      expect(find.text('Enter a valid amount'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await settle(tester);
      await db.close();
    });
  });
}
