import '../../../core/domain/money.dart';
import '../../../core/domain/result.dart';
import 'account_profile.dart';
import 'wallet_account.dart';

/// Read access to the wallet account and its derived balance.
///
/// The balance is never stored: it is the sum of the ledger, computed by the
/// database, so it cannot disagree with the transaction history.
abstract interface class WalletRepository {
  Future<Result<WalletAccount>> createAccount({
    required String ownerName,
    required String currencyCode,
  });

  /// The device's primary account, or null before onboarding completes.
  Stream<WalletAccount?> watchPrimaryAccount();

  /// The primary account, read once. Sync needs the id, not a subscription.
  Future<WalletAccount?> primaryAccount();

  /// The mutable profile of [accountId], or null when the row is gone.
  Future<AccountProfile?> profileOf(String accountId);

  /// Stores a profile exactly as the server sent it, version stamps included:
  /// the server's stamps are the truth for a version this device did not
  /// write, so they must not be bumped locally.
  Future<Result<void>> applyRemoteProfile(AccountProfile profile);

  /// A local edit of the mutable profile. The version moves forward, because
  /// this device is the side that changed: the next sync has to see it as
  /// newer than the copy the server holds.
  ///
  /// The currency may only change while the ledger is empty. Amounts are
  /// stored in minor units and read in the account's currency, so relabelling
  /// an account that already holds money would restate every past entry as a
  /// different currency. That is a migration decision, not an edit.
  Future<Result<AccountProfile>> updateProfile({
    required String accountId,
    required String ownerName,
    required String currencyCode,
  });

  /// Sum of the ledger effects that stand, for [accountId]; zero when empty.
  ///
  /// Pending entries count, because the citizen made the write and it is on
  /// its way. Failed entries do not: the backend refused the request or holds
  /// a different amount, so that money never moved.
  Stream<Money> watchBalance(String accountId);
}
