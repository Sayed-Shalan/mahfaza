import 'package:flutter_test/flutter_test.dart';

import '../../../../sqlite_test_setup.dart';
import 'package:mahfaza/src/core/domain/currency.dart';
import 'package:mahfaza/src/core/domain/failure.dart';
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
  });
}
