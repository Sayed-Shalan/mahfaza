// Renders the app's primary screens to docs/screenshots for the README.
//
// Not part of `flutter test` (it lives outside `test/`), because the output
// is documentation rather than an assertion:
//
//   flutter test tool/screenshots_test.dart --update-goldens
//
// Real fonts are loaded by hand: the test binding substitutes a placeholder
// font that draws every glyph as a box, and the Arabic screens need a font
// with Arabic coverage.
// ignore_for_file: invalid_use_of_visible_for_testing_member

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mahfaza/l10n/app_localizations.dart';
import 'package:mahfaza/src/core/domain/result.dart';
import 'package:mahfaza/src/features/auth/data/providers.dart';
import 'package:mahfaza/src/features/auth/data/secure_auth_repository.dart';
import 'package:mahfaza/src/features/auth/domain/auth_repository.dart';
import 'package:mahfaza/src/features/auth/presentation/pin_screen.dart';
import 'package:mahfaza/src/features/wallet/data/app_database.dart';
import 'package:mahfaza/src/features/wallet/data/drift_ledger_repository.dart';
import 'package:mahfaza/src/features/wallet/data/drift_wallet_repository.dart';
import 'package:mahfaza/src/features/wallet/data/providers.dart';
import 'package:mahfaza/src/features/wallet/domain/ledger_entry.dart';
import 'package:mahfaza/src/features/wallet/presentation/home_screen.dart';
import 'package:mahfaza/src/features/wallet/presentation/send_screen.dart';

import '../test/sqlite_test_setup.dart';

class _NoBiometrics implements BiometricGateway {
  @override
  Future<bool> isAvailable() async => false;

  @override
  Future<Result<bool>> authenticate({required String reason}) async =>
      const Result.ok(false);
}

Future<void> loadFont(String family, String path) async {
  final file = File(path);
  if (!file.existsSync()) return;
  final bytes = await file.readAsBytes();
  final loader = FontLoader(family)
    ..addFont(Future.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

Widget app(Widget home, {Locale locale = const Locale('en')}) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0B6E4F)),
      useMaterial3: true,
      fontFamily: 'Roboto',
      fontFamilyFallback: const ['NotoKufiArabic'],
    ),
    home: home,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(overrideSqliteForHostTests);

  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? '';
  final fonts = [
    (
      'Roboto',
      '$flutterRoot/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
    ),
    (
      'MaterialIcons',
      '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ),
    (
      'NotoKufiArabic',
      '/usr/share/fonts/truetype/noto/NotoKufiArabic-Regular.ttf',
    ),
  ];

  setUp(() async {
    for (final (family, path) in fonts) {
      await loadFont(family, path);
    }
  });

  /// Drift notifies stream listeners through real event-loop timers, which
  /// the fake-async zone would leave pending; see home_screen_test.dart.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<AppDatabase> wallet(WidgetTester tester) async {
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
      note: 'Salary',
    );
    await ledger.record(
      accountId: accountId,
      kind: LedgerKind.transferOut,
      amountMinor: 15050,
      counterparty: 'Mona',
      note: 'Rent share',
    );
    await ledger.record(
      accountId: accountId,
      kind: LedgerKind.transferIn,
      amountMinor: 25000,
      counterparty: 'Karim',
    );
    return db;
  }

  /// Builds the widget tree inside `runAsync` (drift needs real timers) and
  /// returns the database so the caller can close it after the capture.
  Future<void> prepare(
    WidgetTester tester,
    Widget home, {
    Locale locale = const Locale('en'),
    AppDatabase? db,
  }) async {
    tester.view.physicalSize = const Size(1080, 2160);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.runAsync(() async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            if (db != null) appDatabaseProvider.overrideWithValue(db),
          ],
          child: app(home, locale: locale),
        ),
      );
      await settle(tester);
    });
  }

  /// The golden matcher drives `runAsync` itself, so captures happen outside
  /// the async zone the screens were pumped in.
  Future<void> capture(WidgetTester tester, String name) async {
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../docs/screenshots/$name.png'),
    );
  }

  Future<void> teardown(WidgetTester tester, AppDatabase? db) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await settle(tester);
      await db?.close();
    });
  }

  testWidgets('home (en)', (tester) async {
    final db = (await tester.runAsync(() => wallet(tester)))!;
    await prepare(tester, const HomeScreen(), db: db);
    await capture(tester, 'home_en');
    await teardown(tester, db);
  });

  testWidgets('home (ar)', (tester) async {
    final db = (await tester.runAsync(() => wallet(tester)))!;
    await prepare(
      tester,
      const HomeScreen(),
      locale: const Locale('ar'),
      db: db,
    );
    await capture(tester, 'home_ar');
    await teardown(tester, db);
  });

  testWidgets('send money (en)', (tester) async {
    final db = (await tester.runAsync(() => wallet(tester)))!;
    await prepare(tester, const SendScreen(), db: db);
    await capture(tester, 'send_en');
    await teardown(tester, db);
  });

  testWidgets('pin setup (en)', (tester) async {
    await tester.runAsync(() async {
      FlutterSecureStorage.setMockInitialValues({});
    });
    tester.view.physicalSize = const Size(1080, 2160);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.runAsync(() async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(
              SecureAuthRepository(biometrics: _NoBiometrics()),
            ),
          ],
          child: app(const PinScreen(isSetup: true)),
        ),
      );
      await settle(tester);
    });
    await capture(tester, 'pin_setup_en');
    await teardown(tester, null);
  });
}
