import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mahfaza/src/core/domain/currency.dart';
import 'package:mahfaza/src/features/sync/data/providers.dart';
import 'package:mahfaza/src/features/sync/domain/conflict_repository.dart';
import 'package:mahfaza/src/features/sync/domain/profile_conflict.dart';
import 'package:mahfaza/src/features/wallet/data/app_database.dart';
import 'package:mahfaza/src/features/wallet/data/drift_wallet_repository.dart';
import 'package:mahfaza/src/features/wallet/data/providers.dart';
import 'package:mahfaza/src/features/wallet/domain/account_profile.dart';
import 'package:mahfaza/src/features/wallet/presentation/home_screen.dart';

import '../../../l10n_test_app.dart';
import '../../../sqlite_test_setup.dart';

class _FakeConflictRepository implements ConflictRepository {
  _FakeConflictRepository(this.conflicts);

  final List<ProfileConflict> conflicts;
  final List<String> acknowledged = [];

  @override
  Future<void> record(ProfileConflict conflict) async =>
      conflicts.add(conflict);

  @override
  Stream<List<ProfileConflict>> watchUnacknowledged() =>
      Stream.value(List.unmodifiable(conflicts));

  @override
  Future<void> acknowledge(String conflictId) async {
    acknowledged.add(conflictId);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(overrideSqliteForHostTests);

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('names the value that replaced a local edit, until dismissed', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final db = AppDatabase.forTesting();
      final wallets = DriftWalletRepository(db);
      final account = await wallets.createAccount(
        ownerName: 'Local Name',
        currencyCode: 'EGP',
      );
      final accountId = account.valueOrNull!.id;
      final resolvedAt = DateTime.utc(2026, 12, 11, 7);
      final repository = _FakeConflictRepository([
        ProfileConflict(
          id: 'conflict-1',
          accountId: accountId,
          winner: AccountProfile(
            accountId: accountId,
            ownerName: 'Remote Name',
            currency: Currency.egp,
            updatedAt: resolvedAt,
            revision: 4,
          ),
          loser: AccountProfile(
            accountId: accountId,
            ownerName: 'Local Name',
            currency: Currency.egp,
            updatedAt: resolvedAt.subtract(const Duration(minutes: 5)),
            revision: 2,
          ),
          resolvedAt: resolvedAt,
        ),
      ]);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            conflictRepositoryProvider.overrideWithValue(repository),
          ],
          child: localizedTestApp(const HomeScreen()),
        ),
      );
      await settle(tester);

      expect(find.text('Account updated on another device'), findsOneWidget);
      expect(
        find.textContaining('the name on this account is now Remote Name'),
        findsOneWidget,
      );

      await tester.tap(find.text('Dismiss'));
      await settle(tester);
      expect(repository.acknowledged, ['conflict-1']);

      await tester.pumpWidget(const SizedBox.shrink());
      await settle(tester);
      await db.close();
    });
  });
}
