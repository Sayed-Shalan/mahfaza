import '../../../core/domain/currency.dart';
import '../../../core/domain/money.dart';
import '../domain/account_profile.dart';
import '../domain/ledger_entry.dart' as domain;
import '../domain/wallet_account.dart' as domain;
import 'app_database.dart';

extension WalletAccountRowMapper on WalletAccountRow {
  domain.WalletAccount toDomain() {
    return domain.WalletAccount(
      id: id,
      ownerName: ownerName,
      currency: Currency.fromCode(currencyCode),
      createdAt: createdAt,
    );
  }
}

extension AccountProfileRowMapper on WalletAccountRow {
  /// The mutable profile view of this row. A row written before schema v2 has
  /// no version stamps, so it reads as revision 1 written at creation.
  AccountProfile toProfile() {
    return AccountProfile(
      accountId: id,
      ownerName: ownerName,
      currency: Currency.fromCode(currencyCode),
      updatedAt: updatedAt ?? createdAt,
      revision: revision ?? 1,
    );
  }
}

extension LedgerEntryRowMapper on LedgerEntryRow {
  domain.LedgerEntry toDomain() {
    return domain.LedgerEntry(
      id: id,
      accountId: accountId,
      kind: domain.LedgerKind.values.byName(kind),
      amount: Money(amountMinor, Currency.fromCode(currencyCode)),
      status: domain.SyncStatus.values.byName(status),
      idempotencyKey: idempotencyKey,
      counterparty: counterparty,
      note: note,
      failureReason: failureReason,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}
