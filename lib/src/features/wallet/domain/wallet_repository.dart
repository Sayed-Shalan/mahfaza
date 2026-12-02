import '../../../core/domain/money.dart';
import '../../../core/domain/result.dart';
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

  /// Sum of all ledger effects for [accountId], zero when empty.
  Stream<Money> watchBalance(String accountId);
}
