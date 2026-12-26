import 'package:flutter_test/flutter_test.dart';

import '../../../../sqlite_test_setup.dart';
import 'package:mahfaza/src/core/domain/currency.dart';
import 'package:mahfaza/src/core/domain/failure.dart';
import 'package:mahfaza/src/core/domain/money.dart';
import 'package:mahfaza/src/features/wallet/data/app_database.dart';
import 'package:mahfaza/src/features/wallet/data/drift_ledger_repository.dart';
import 'package:mahfaza/src/features/wallet/data/drift_wallet_repository.dart';
import 'package:mahfaza/src/features/wallet/domain/ledger_entry.dart';

void main() {
  late AppDatabase db;
  late DriftWalletRepository wallets;
  late DriftLedgerRepository ledger;

  setUp(() {
    overrideSqliteForHostTests();
    db = AppDatabase.forTesting();
    wallets = DriftWalletRepository(db);
    ledger = DriftLedgerRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  Future<String> createAccount({
    String owner = 'Sayed',
    String currency = 'EGP',
  }) async {
    final result = await wallets.createAccount(
      ownerName: owner,
      currencyCode: currency,
    );
    expect(result.isOk, isTrue, reason: '${result.failureOrNull}');
    return result.valueOrNull!.id;
  }

  group('createAccount', () {
    test('persists the account and returns it', () async {
      final id = await createAccount(currency: 'SAR');
      final account = await wallets.watchPrimaryAccount().first;
      expect(account, isNotNull);
      expect(account!.id, id);
      expect(account.ownerName, 'Sayed');
      expect(account.currency, Currency.sar);
    });

    test('rejects an unsupported currency with ValidationFailure', () async {
      final result = await wallets.createAccount(
        ownerName: 'Sayed',
        currencyCode: 'XXX',
      );
      expect(result.isErr, isTrue);
      expect(result.failureOrNull, isA<ValidationFailure>());
    });
  });

  group('watchPrimaryAccount', () {
    test('is null before onboarding and the account after', () async {
      // Awaiting each emission separately keeps the test deterministic:
      // asserting mid-stream ordering against a concurrent write is racy.
      final before = await wallets.watchPrimaryAccount().first;
      expect(before, isNull);

      await createAccount();

      final after = await wallets.watchPrimaryAccount().first;
      expect(after, isNotNull);
      expect(after!.ownerName, 'Sayed');
    });
  });

  group('watchBalance', () {
    test('is zero in the account currency when the ledger is empty', () async {
      final id = await createAccount(currency: 'AED');
      final balance = await wallets.watchBalance(id).first;
      expect(balance.minorAmount, 0);
      expect(balance.currency, Currency.aed);
    });

    test('sums credits and debits as exact minor units', () async {
      final id = await createAccount();
      await ledger.record(
        accountId: id,
        kind: LedgerKind.topUp,
        amountMinor: 10000,
      );
      await ledger.record(
        accountId: id,
        kind: LedgerKind.transferOut,
        amountMinor: 2500,
        counterparty: 'Coffee shop',
      );
      await ledger.record(
        accountId: id,
        kind: LedgerKind.transferIn,
        amountMinor: 500,
      );

      final balance = await wallets.watchBalance(id).first;
      expect(balance.minorAmount, 8000);
      expect(balance.currency, Currency.egp);
    });

    test('a failed entry does not count', () async {
      final id = await createAccount();
      await ledger.record(
        accountId: id,
        kind: LedgerKind.topUp,
        amountMinor: 10000,
      );
      final rejected = await ledger.record(
        accountId: id,
        kind: LedgerKind.transferOut,
        amountMinor: 2500,
        counterparty: 'Coffee shop',
      );
      await ledger.markFailed(
        rejected.valueOrNull!.idempotencyKey,
        'insufficient funds',
      );

      // The transfer never happened, so the balance must not show it gone.
      final balance = await wallets.watchBalance(id).first;
      expect(balance.minorAmount, 10000);
    });

    test('a diverged entry does not count either', () async {
      final id = await createAccount();
      await ledger.record(
        accountId: id,
        kind: LedgerKind.topUp,
        amountMinor: 10000,
      );
      final local = (await ledger.record(
        accountId: id,
        kind: LedgerKind.transferOut,
        amountMinor: 2500,
      )).valueOrNull!;
      // The backend holds the same write for a different amount (ADR 0009).
      await ledger.upsertRemote([
        LedgerEntry(
          id: 'remote-diverged',
          accountId: id,
          kind: LedgerKind.transferOut,
          amount: Money(9900, local.amount.currency),
          status: SyncStatus.synced,
          idempotencyKey: local.idempotencyKey,
          createdAt: local.createdAt,
          updatedAt: local.createdAt,
        ),
      ]);

      // Neither the local amount nor the backend's: the entry stands for
      // nothing until the owner resolves it.
      final balance = await wallets.watchBalance(id).first;
      expect(balance.minorAmount, 10000);
    });

    test('a pending entry still counts', () async {
      final id = await createAccount();
      await ledger.record(
        accountId: id,
        kind: LedgerKind.topUp,
        amountMinor: 10000,
      );
      await ledger.record(
        accountId: id,
        kind: LedgerKind.transferOut,
        amountMinor: 2500,
      );

      // Offline-first: the citizen made the write, so it is reflected while it
      // is on its way.
      final balance = await wallets.watchBalance(id).first;
      expect(balance.minorAmount, 7500);
    });

    test('a retried entry counts again once it is back in the queue', () async {
      final id = await createAccount();
      await ledger.record(
        accountId: id,
        kind: LedgerKind.topUp,
        amountMinor: 10000,
      );
      final rejected = await ledger.record(
        accountId: id,
        kind: LedgerKind.transferOut,
        amountMinor: 2500,
      );
      final key = rejected.valueOrNull!.idempotencyKey;
      await ledger.markFailed(key, 'timeout');
      await ledger.retryFailed(key);

      final balance = await wallets.watchBalance(id).first;
      expect(balance.minorAmount, 7500);
    });
  });

  group('updateProfile', () {
    test('moves the version forward and stores the trimmed name', () async {
      final id = await createAccount();
      final before = (await wallets.profileOf(id))!;

      final result = await wallets.updateProfile(
        accountId: id,
        ownerName: '  Sayed Shalan  ',
        currencyCode: 'EGP',
      );

      final updated = result.valueOrNull!;
      expect(updated.ownerName, 'Sayed Shalan');
      expect(updated.revision, before.revision + 1);
      expect(
        updated.updatedAt.compareTo(before.updatedAt) >= 0,
        isTrue,
        reason: 'an edit must not look older than the version it replaced',
      );
      expect(await wallets.profileOf(id), updated);
    });

    test('rejects an empty name without touching the row', () async {
      final id = await createAccount();
      final before = await wallets.profileOf(id);

      final result = await wallets.updateProfile(
        accountId: id,
        ownerName: '   ',
        currencyCode: 'EGP',
      );

      expect(result.failureOrNull, isA<ValidationFailure>());
      expect(await wallets.profileOf(id), before);
    });

    test('changes the currency while the ledger is empty', () async {
      final id = await createAccount();

      final result = await wallets.updateProfile(
        accountId: id,
        ownerName: 'Sayed',
        currencyCode: 'SAR',
      );

      final updated = result.valueOrNull!;
      expect(updated.currency, Currency.sar);
      expect((await wallets.profileOf(id))?.currency, Currency.sar);
    });

    test('refuses to relabel the currency once money has moved', () async {
      final id = await createAccount();
      await ledger.record(
        accountId: id,
        kind: LedgerKind.topUp,
        amountMinor: 10000,
      );
      final before = await wallets.profileOf(id);

      final result = await wallets.updateProfile(
        accountId: id,
        ownerName: 'Sayed',
        currencyCode: 'SAR',
      );

      expect(result.failureOrNull, isA<ValidationFailure>());
      expect(await wallets.profileOf(id), before);
    });

    test('still allows a name change when the ledger has entries', () async {
      final id = await createAccount();
      await ledger.record(
        accountId: id,
        kind: LedgerKind.topUp,
        amountMinor: 10000,
      );

      final result = await wallets.updateProfile(
        accountId: id,
        ownerName: 'Sayed Shalan',
        currencyCode: 'EGP',
      );

      expect(result.valueOrNull?.ownerName, 'Sayed Shalan');
      expect(result.valueOrNull?.currency, Currency.egp);
    });

    test('rejects a currency this build does not support', () async {
      final id = await createAccount();

      final result = await wallets.updateProfile(
        accountId: id,
        ownerName: 'Sayed',
        currencyCode: 'XYZ',
      );

      expect(result.failureOrNull, isA<ValidationFailure>());
    });

    test('reports a missing account', () async {
      final result = await wallets.updateProfile(
        accountId: 'no-such-account',
        ownerName: 'Sayed',
        currencyCode: 'EGP',
      );

      expect(result.failureOrNull, isA<StorageFailure>());
    });
  });
}
