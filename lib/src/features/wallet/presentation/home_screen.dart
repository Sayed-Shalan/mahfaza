import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../core/domain/money.dart';
import '../../../core/l10n/locale_controller.dart';
import '../../sync/data/providers.dart';
import '../domain/ledger_entry.dart';
import 'account_setup_screen.dart';
import 'send_screen.dart';
import 'ledger_entry_tile.dart';
import 'money_format.dart';
import 'top_up_sheet.dart';
import 'wallet_providers.dart';

/// The wallet home: live balance, primary actions, and the recent ledger.
///
/// Everything on this screen is stream-driven from the encrypted local
/// database, so it renders fully offline and updates the moment any write
/// lands, including writes made by the sync engine.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final account = ref.watch(primaryAccountProvider);
    return account.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (error, _) =>
          Scaffold(body: Center(child: Text(l10n.walletLoadError('$error')))),
      data: (value) =>
          value == null ? const AccountSetupScreen() : const _WalletHome(),
    );
  }
}

class _WalletHome extends ConsumerWidget {
  const _WalletHome();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final balance = ref.watch(balanceProvider).valueOrNull;
    final entries = ref.watch(ledgerEntriesProvider).valueOrNull ?? const [];
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.appTitle),
        actions: const [_LanguageMenu(), _SyncAction()],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _BalanceCard(balance: balance),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => showTopUpSheet(context),
                  icon: const Icon(Icons.add),
                  label: Text(l10n.topUp),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (context) => const SendScreen(),
                    ),
                  ),
                  icon: const Icon(Icons.send),
                  label: Text(l10n.send),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text(l10n.activity, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          if (entries.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Center(child: Text(l10n.noTransactionsYet)),
            )
          else
            for (final LedgerEntry entry in entries)
              LedgerEntryTile(entry: entry),
        ],
      ),
    );
  }
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({required Money? balance}) : _balance = balance;

  final Money? _balance;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.totalBalance,
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _balance == null
                  ? '...'
                  : formatMoney(
                      _balance,
                      locale: Localizations.localeOf(context).toLanguageTag(),
                    ),
              style: theme.textTheme.headlineMedium?.copyWith(
                color: theme.colorScheme.onPrimaryContainer,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// In-app language switch. Arabic renders the whole shell right-to-left,
/// including the PIN pad and ledger tiles, because directionality comes
/// from the locale, not from per-widget overrides.
class _LanguageMenu extends ConsumerWidget {
  const _LanguageMenu();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    // A null-valued PopupMenuItem never fires onSelected (popups treat null
    // as "dismissed"), so the system-default option goes through a sentinel.
    return PopupMenuButton<_LanguageChoice>(
      icon: const Icon(Icons.language),
      tooltip: l10n.languageMenuLabel,
      onSelected: (choice) {
        final locale = switch (choice) {
          _LanguageChoice.system => null,
          _LanguageChoice.english => const Locale('en'),
          _LanguageChoice.arabic => const Locale('ar'),
        };
        ref.read(localeControllerProvider.notifier).setLocale(locale);
      },
      itemBuilder: (context) => [
        PopupMenuItem<_LanguageChoice>(
          value: _LanguageChoice.system,
          child: Text(l10n.languageSystem),
        ),
        PopupMenuItem<_LanguageChoice>(
          value: _LanguageChoice.english,
          child: Text(l10n.languageEnglish),
        ),
        PopupMenuItem<_LanguageChoice>(
          value: _LanguageChoice.arabic,
          child: Text(l10n.languageArabic),
        ),
      ],
    );
  }
}

enum _LanguageChoice { system, english, arabic }

/// Manual sync trigger. The engine drains the outbox FIFO; the activity
/// list's pending chips flip as entries are acknowledged, because every
/// read on this screen is stream-driven.
class _SyncAction extends ConsumerWidget {
  const _SyncAction();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return IconButton(
      icon: const Icon(Icons.sync),
      tooltip: l10n.syncNow,
      onPressed: () async {
        final summary = await ref.read(syncEngineProvider).syncOnce();
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              summary.processed == 0
                  ? l10n.everythingSynced
                  : l10n.syncSummary(
                      summary.synced,
                      summary.retried,
                      summary.failed,
                    ),
            ),
          ),
        );
      },
    );
  }
}
