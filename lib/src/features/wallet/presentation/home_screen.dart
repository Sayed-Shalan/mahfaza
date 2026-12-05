import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/domain/money.dart';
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
    final account = ref.watch(primaryAccountProvider);
    return account.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (error, _) => Scaffold(
        body: Center(child: Text('Could not load the wallet: $error')),
      ),
      data: (value) =>
          value == null ? const AccountSetupScreen() : const _WalletHome(),
    );
  }
}

class _WalletHome extends ConsumerWidget {
  const _WalletHome();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balance = ref.watch(balanceProvider).valueOrNull;
    final entries = ref.watch(ledgerEntriesProvider).valueOrNull ?? const [];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mahfaza'),
        actions: const [_SyncAction()],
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
                  label: const Text('Top up'),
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
                  label: const Text('Send'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text('Activity', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          if (entries.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(
                child: Text('No transactions yet. Top up to get started.'),
              ),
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
    final theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Total balance',
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _balance == null ? '...' : formatMoney(_balance),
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

/// Manual sync trigger. The engine drains the outbox FIFO; the activity
/// list's pending chips flip as entries are acknowledged, because every
/// read on this screen is stream-driven.
class _SyncAction extends ConsumerWidget {
  const _SyncAction();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return IconButton(
      icon: const Icon(Icons.sync),
      tooltip: 'Sync now',
      onPressed: () async {
        final summary = await ref.read(syncEngineProvider).syncOnce();
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              summary.processed == 0
                  ? 'Everything is synced'
                  : 'Synced ${summary.synced}, '
                        'retrying ${summary.retried}, '
                        'failed ${summary.failed}',
            ),
          ),
        );
      },
    );
  }
}
