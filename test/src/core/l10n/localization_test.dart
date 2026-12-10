import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mahfaza/l10n/app_localizations.dart';
import 'package:mahfaza/src/core/l10n/locale_controller.dart';
import 'package:mahfaza/src/features/wallet/data/app_database.dart';
import 'package:mahfaza/src/features/wallet/data/drift_wallet_repository.dart';
import 'package:mahfaza/src/features/wallet/data/providers.dart';
import 'package:mahfaza/src/features/wallet/presentation/home_screen.dart';

import '../../../l10n_test_app.dart';
import '../../../prefs_helper.dart';
import '../../../sqlite_test_setup.dart';

/// Mirrors how the real app wires the locale override into MaterialApp.
class _LocaleDrivenApp extends ConsumerWidget {
  const _LocaleDrivenApp({required this.home});

  final Widget home;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      locale: ref.watch(localeControllerProvider),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: home,
    );
  }
}

TextDirection directionOf(WidgetTester tester, String text) {
  return tester
      .widget<Directionality>(
        find.ancestor(
          of: find.text(text),
          matching: find.byType(Directionality),
        ),
      )
      .textDirection;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    overrideSqliteForHostTests();
  });

  /// Drift notifies stream listeners through real event-loop timers; see
  /// home_screen_test.dart for the full note on this settle pattern.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<AppDatabase> pumpWalletHome(
    WidgetTester tester, {
    Locale? locale,
  }) async {
    final db = AppDatabase.forTesting();
    await DriftWalletRepository(
      db,
    ).createAccount(ownerName: 'Sayed', currencyCode: 'EGP');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: localizedTestApp(const HomeScreen(), locale: locale),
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

  testWidgets('English renders left-to-right with English copy', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final db = await pumpWalletHome(tester, locale: const Locale('en'));
      expect(find.text('Total balance'), findsOneWidget);
      expect(directionOf(tester, 'Total balance'), TextDirection.ltr);
      await disposeAll(tester, db);
    });
  });

  testWidgets('Arabic renders right-to-left with Arabic copy', (tester) async {
    await tester.runAsync(() async {
      final db = await pumpWalletHome(tester, locale: const Locale('ar'));
      expect(find.text('الرصيد الإجمالي'), findsOneWidget);
      expect(find.text('الحركات'), findsOneWidget);
      expect(directionOf(tester, 'الرصيد الإجمالي'), TextDirection.rtl);
      await disposeAll(tester, db);
    });
  });

  testWidgets('the language choice survives a restart', (tester) async {
    await tester.runAsync(() async {
      final db = AppDatabase.forTesting();
      await DriftWalletRepository(
        db,
      ).createAccount(ownerName: 'Sayed', currencyCode: 'EGP');
      final prefs = await sharedPreferencesOverride();
      Widget buildApp() => ProviderScope(
        overrides: [prefs, appDatabaseProvider.overrideWithValue(db)],
        child: const _LocaleDrivenApp(home: HomeScreen()),
      );

      await tester.pumpWidget(buildApp());
      await settle(tester);
      expect(find.text('Total balance'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.language));
      await settle(tester);
      await tester.tap(find.text('العربية').last);
      await settle(tester);
      expect(find.text('الرصيد الإجمالي'), findsOneWidget);

      // Tear the app down and build it again: the choice is remembered, so
      // the first frame is already Arabic.
      await tester.pumpWidget(const SizedBox.shrink());
      await settle(tester);
      await tester.pumpWidget(buildApp());
      await settle(tester);
      expect(find.text('الرصيد الإجمالي'), findsOneWidget);
      expect(find.text('Total balance'), findsNothing);

      await disposeAll(tester, db);
    });
  });

  testWidgets('the language menu switches the whole shell at runtime', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final db = AppDatabase.forTesting();
      await DriftWalletRepository(
        db,
      ).createAccount(ownerName: 'Sayed', currencyCode: 'EGP');
      final prefs = await sharedPreferencesOverride();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [prefs, appDatabaseProvider.overrideWithValue(db)],
          child: const _LocaleDrivenApp(home: HomeScreen()),
        ),
      );
      await settle(tester);
      expect(find.text('Total balance'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.language));
      await settle(tester);
      await tester.tap(find.text('العربية').last);
      await settle(tester);

      expect(find.text('الرصيد الإجمالي'), findsOneWidget);
      expect(directionOf(tester, 'الرصيد الإجمالي'), TextDirection.rtl);

      // And back to the system locale (English in tests).
      await tester.tap(find.byIcon(Icons.language));
      await settle(tester);
      await tester.tap(find.text('لغة النظام'));
      await settle(tester);
      expect(find.text('Total balance'), findsOneWidget);
      expect(directionOf(tester, 'Total balance'), TextDirection.ltr);

      await disposeAll(tester, db);
    });
  });
}
