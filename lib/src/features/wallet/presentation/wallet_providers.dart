import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/domain/currency.dart';
import '../../../core/domain/money.dart';
import '../data/providers.dart';
import '../domain/ledger_entry.dart';
import '../domain/month_flow.dart';
import '../domain/wallet_account.dart';

/// The device's primary wallet account, or null before onboarding.
final primaryAccountProvider = StreamProvider<WalletAccount?>((ref) {
  return ref.watch(walletRepositoryProvider).watchPrimaryAccount();
});

/// Live balance of the primary account: the database-summed ledger, never
/// a stored value, so the UI cannot disagree with the history.
final balanceProvider = StreamProvider<Money>((ref) {
  final account = ref.watch(primaryAccountProvider).valueOrNull;
  if (account == null) {
    return Stream.value(Money.zero(Currency.egp));
  }
  return ref.watch(walletRepositoryProvider).watchBalance(account.id);
});

/// The most recent ledger entries of the primary account, newest first.
final ledgerEntriesProvider = StreamProvider<List<LedgerEntry>>((ref) {
  final account = ref.watch(primaryAccountProvider).valueOrNull;
  if (account == null) {
    return Stream.value(const <LedgerEntry>[]);
  }
  return ref.watch(ledgerRepositoryProvider).watchEntries(account.id);
});

/// What moved in and out of the wallet this month, for the home screen.
final monthFlowProvider = StreamProvider<MonthFlow>((ref) {
  final account = ref.watch(primaryAccountProvider).valueOrNull;
  final now = DateTime.now();
  if (account == null) {
    return Stream.value(
      MonthFlow(
        month: DateTime(now.year, now.month),
        moneyIn: Money.zero(Currency.egp),
        moneyOut: Money.zero(Currency.egp),
      ),
    );
  }
  return ref
      .watch(ledgerRepositoryProvider)
      .watchMonthFlow(account.id, DateTime(now.year, now.month));
});
