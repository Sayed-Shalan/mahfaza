import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/domain/currency.dart';
import '../../../core/domain/failure.dart';
import '../../../core/domain/money.dart';
import '../../../core/domain/result.dart';
import '../domain/account_profile.dart';
import '../domain/wallet_account.dart';
import '../domain/wallet_repository.dart';
import 'app_database.dart';
import 'mappers.dart';

class DriftWalletRepository implements WalletRepository {
  DriftWalletRepository(this._db);

  final AppDatabase _db;
  static const _uuid = Uuid();

  @override
  Future<Result<WalletAccount>> createAccount({
    required String ownerName,
    required String currencyCode,
  }) async {
    try {
      final account = WalletAccount(
        id: _uuid.v4(),
        ownerName: ownerName,
        currency: _parseCurrency(currencyCode),
        createdAt: DateTime.now().toUtc(),
      );
      await _db
          .into(_db.walletAccounts)
          .insert(
            WalletAccountsCompanion.insert(
              id: account.id,
              ownerName: account.ownerName,
              currencyCode: account.currency.code,
              createdAt: account.createdAt,
              updatedAt: Value(account.createdAt),
              revision: const Value(1),
            ),
          );
      return Result.ok(account);
    } on ArgumentError catch (error) {
      return Result.err(ValidationFailure(error.message.toString()));
    } on Exception catch (error) {
      return Result.err(StorageFailure(error.toString()));
    }
  }

  @override
  Stream<WalletAccount?> watchPrimaryAccount() {
    final query = _db.select(_db.walletAccounts)..limit(1);
    return query.watchSingleOrNull().map((row) => row?.toDomain());
  }

  @override
  Future<WalletAccount?> primaryAccount() async {
    final query = _db.select(_db.walletAccounts)..limit(1);
    final row = await query.getSingleOrNull();
    return row?.toDomain();
  }

  @override
  Future<AccountProfile?> profileOf(String accountId) async {
    final query = _db.select(_db.walletAccounts)
      ..where((account) => account.id.equals(accountId));
    final row = await query.getSingleOrNull();
    return row?.toProfile();
  }

  @override
  Future<Result<void>> applyRemoteProfile(AccountProfile profile) async {
    try {
      final changed =
          await (_db.update(
            _db.walletAccounts,
          )..where((account) => account.id.equals(profile.accountId))).write(
            WalletAccountsCompanion(
              ownerName: Value(profile.ownerName),
              currencyCode: Value(profile.currency.code),
              updatedAt: Value(profile.updatedAt),
              revision: Value(profile.revision),
            ),
          );
      if (changed == 0) {
        return const Err(StorageFailure('Account not found'));
      }
      return const Ok(null);
    } on Exception catch (error) {
      return Err(StorageFailure(error.toString()));
    }
  }

  @override
  Future<Result<AccountProfile>> updateProfile({
    required String accountId,
    required String ownerName,
    required String currencyCode,
  }) async {
    final trimmed = ownerName.trim();
    if (trimmed.isEmpty) {
      return const Err(ValidationFailure('Owner name cannot be empty'));
    }
    final Currency currency;
    try {
      currency = Currency.fromCode(currencyCode);
    } on ArgumentError catch (error) {
      return Err(ValidationFailure(error.message.toString()));
    }
    try {
      final current = await profileOf(accountId);
      if (current == null) {
        return const Err(StorageFailure('Account not found'));
      }
      if (currency != current.currency) {
        // Every ledger entry is read in the account's currency, so relabelling
        // an account that already holds entries would restate its history.
        final entries = await (_db.select(
          _db.ledgerEntries,
        )..where((entry) => entry.accountId.equals(accountId))).get();
        if (entries.isNotEmpty) {
          return const Err(
            ValidationFailure(
              'Currency cannot change once the ledger has entries',
            ),
          );
        }
      }
      final updated = current.copyWith(
        ownerName: trimmed,
        currency: currency,
        updatedAt: DateTime.now().toUtc(),
        revision: current.revision + 1,
      );
      final changed =
          await (_db.update(
            _db.walletAccounts,
          )..where((account) => account.id.equals(accountId))).write(
            WalletAccountsCompanion(
              ownerName: Value(updated.ownerName),
              currencyCode: Value(updated.currency.code),
              updatedAt: Value(updated.updatedAt),
              revision: Value(updated.revision),
            ),
          );
      if (changed == 0) {
        return const Err(StorageFailure('Account not found'));
      }
      return Ok(updated);
    } on Exception catch (error) {
      return Err(StorageFailure(error.toString()));
    }
  }

  @override
  Stream<Money> watchBalance(String accountId) {
    final accountQuery = _db.select(_db.walletAccounts)
      ..where((account) => account.id.equals(accountId));
    final entriesQuery = _db.select(_db.ledgerEntries)
      ..where((entry) => entry.accountId.equals(accountId));
    return entriesQuery.watch().asyncMap((rows) async {
      final account = await accountQuery.getSingleOrNull();
      final currency = account != null
          ? Currency.fromCode(account.currencyCode)
          : (rows.isEmpty
                ? Currency.egp
                : Currency.fromCode(rows.first.currencyCode));
      var total = 0;
      for (final row in rows) {
        // A failed entry is money that did not move: the backend refused the
        // request, or stored a different amount than this device did. Counting
        // it would show a balance the wallet does not have. A pending entry
        // still counts, because the citizen made the write and it is on its
        // way; that is what offline-first means.
        if (row.status == 'failed') continue;
        total += row.kind == 'transferOut' ? -row.amountMinor : row.amountMinor;
      }
      return Money(total, currency);
    });
  }

  static Currency _parseCurrency(String currencyCode) =>
      Currency.fromCode(currencyCode);
}
