import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../core/domain/money.dart';
import '../../../core/format/app_date_format.dart';
import '../../../core/l10n/locale_controller.dart';
import '../../sync/data/providers.dart';
import '../../sync/presentation/sync_controller.dart';
import '../../sync/presentation/sync_on_resume.dart';
import '../domain/ledger_entry.dart';
import '../domain/wallet_account.dart';
import 'account_setup_screen.dart';
import 'send_screen.dart';
import 'ledger_entry_tile.dart';
import 'money_format.dart';
import 'profile_screen.dart';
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
      data: (value) => value == null
          ? const AccountSetupScreen()
          : SyncOnResume(
              accountId: value.id,
              child: _WalletHome(account: value),
            ),
    );
  }
}

class _WalletHome extends ConsumerWidget {
  const _WalletHome({required this.account});

  final WalletAccount account;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final balance = ref.watch(balanceProvider).valueOrNull;
    final entries = ref.watch(ledgerEntriesProvider).valueOrNull ?? const [];
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.appTitle),
        actions: [
          const _LanguageMenu(),
          _ProfileAction(account: account),
          _SyncAction(account: account),
        ],
      ),
      // The same pass the sync button runs, reached the way a phone user
      // already tries first: pull the list down. It always scrolls, so the
      // gesture works even when the wallet holds two entries.
      body: RefreshIndicator(
        onRefresh: () async {
          final run = await ref
              .read(syncControllerProvider.notifier)
              .run(account.id);
          final failure = run?.failure;
          if (failure == null || !context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(l10n.profileSyncFailed(failure.message))),
          );
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            const _ProfileConflictNotice(),
            _BalanceCard(balance: balance, ownerName: account.ownerName),
            const _MonthFlowLine(),
            const _UncountedNotice(),
            const _SyncFreshness(),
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
            _ActivitySection(entries: entries),
          ],
        ),
      ),
    );
  }
}

/// Which entries the activity list is showing.
enum _ActivityFilter { all, pending, needsAttention }

/// The activity list with a filter over it.
///
/// Once a wallet has a few dozen entries, the one that needs the owner is the
/// hardest to find: it is a single failed row in a list that scrolls. The
/// filter is the shortest path to it, and "needs attention" is the state that
/// actually asks for something.
class _ActivitySection extends StatefulWidget {
  const _ActivitySection({required this.entries});

  final List<LedgerEntry> entries;

  @override
  State<_ActivitySection> createState() => _ActivitySectionState();
}

class _ActivitySectionState extends State<_ActivitySection> {
  _ActivityFilter _filter = _ActivityFilter.all;

  List<LedgerEntry> get _visible => switch (_filter) {
    _ActivityFilter.all => widget.entries,
    _ActivityFilter.pending =>
      widget.entries
          .where((entry) => entry.status == SyncStatus.pending)
          .toList(),
    _ActivityFilter.needsAttention =>
      widget.entries
          .where((entry) => entry.status == SyncStatus.failed)
          .toList(),
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final entries = _visible;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.entries.isNotEmpty)
          Wrap(
            spacing: 8,
            children: [
              for (final filter in _ActivityFilter.values)
                FilterChip(
                  label: Text(switch (filter) {
                    _ActivityFilter.all => l10n.activityFilterAll,
                    _ActivityFilter.pending => l10n.activityFilterPending,
                    _ActivityFilter.needsAttention =>
                      l10n.activityFilterNeedsAttention,
                  }),
                  selected: _filter == filter,
                  onSelected: (_) => setState(() => _filter = filter),
                ),
            ],
          ),
        if (widget.entries.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Center(child: Text(l10n.noTransactionsYet)),
          )
        else if (entries.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Center(child: Text(l10n.activityFilterEmpty)),
          )
        else
          for (final entry in entries) LedgerEntryTile(entry: entry),
      ],
    );
  }
}

/// Shown when a sync pass had to replace a profile value this device held
/// with a newer one from another device. It names the value that is in force
/// now, so the owner can see what changed without opening a log, and it stays
/// until dismissed because a silently overwritten name is exactly the kind of
/// surprise an offline-first app must not spring on someone.
class _ProfileConflictNotice extends ConsumerWidget {
  const _ProfileConflictNotice();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final conflicts =
        ref.watch(unacknowledgedConflictsProvider).valueOrNull ?? const [];
    if (conflicts.isEmpty) return const SizedBox.shrink();
    final latest = conflicts.first;
    final theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.tertiaryContainer,
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.merge_type,
              color: theme.colorScheme.onTertiaryContainer,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.profileConflictTitle,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: theme.colorScheme.onTertiaryContainer,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.profileConflictBody(latest.winner.ownerName),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onTertiaryContainer,
                    ),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: () =>
                  ref.read(conflictRepositoryProvider).acknowledge(latest.id),
              child: Text(l10n.dismiss),
            ),
          ],
        ),
      ),
    );
  }
}

/// What moved this month, under the balance it belongs to.
///
/// A balance on its own says how much is there, not whether the month was
/// calm: EGP 500 left after a quiet month and EGP 500 left after spending
/// everything that came in are different situations.
class _MonthFlowLine extends ConsumerWidget {
  const _MonthFlowLine();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final flow = ref.watch(monthFlowProvider).valueOrNull;
    if (flow == null || flow.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text(
        l10n.monthFlow(
          formatMoney(flow.moneyIn, locale: locale),
          formatMoney(flow.moneyOut, locale: locale),
        ),
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.outline,
        ),
      ),
    );
  }
}

/// Why the balance can be smaller than the list below it.
///
/// A failed entry is money that did not move (ADR 0010), so it is not in the
/// balance. Without a word here the difference looks like an arithmetic bug,
/// so the screen says how many rows it is holding back.
class _UncountedNotice extends ConsumerWidget {
  const _UncountedNotice();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    // The same list the activity list shows, so the sentence describes what
    // the citizen can see rather than a total they cannot check.
    final entries = ref.watch(ledgerEntriesProvider).valueOrNull ?? const [];
    final uncounted = entries
        .where((entry) => entry.status == SyncStatus.failed)
        .length;
    if (uncounted == 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Icon(Icons.info_outline, size: 16, color: theme.colorScheme.error),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              l10n.uncountedEntries(uncounted),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// How fresh the numbers are.
///
/// Offline-first means the balance is always shown, even when it is hours old,
/// so the screen owes the citizen one honest line about when the last pass
/// reached the backend.
class _SyncFreshness extends ConsumerWidget {
  const _SyncFreshness();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final lastSync = ref.watch(lastSyncAtProvider).valueOrNull;
    final locale = Localizations.localeOf(context).toLanguageTag();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Icon(Icons.schedule, size: 16, color: theme.colorScheme.outline),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              lastSync == null
                  ? l10n.neverSynced
                  : l10n.lastSyncedAt(formatLedgerDate(lastSync, locale)),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.outline,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({required Money? balance, required this.ownerName})
    : _balance = balance;

  final Money? _balance;

  /// The mutable half of the account, shown here so an edit is visible on the
  /// screen the citizen actually looks at.
  final String ownerName;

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
            const SizedBox(height: 4),
            Text(
              l10n.accountHolder(ownerName),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Opens the account holder screen, where the name is edited.
class _ProfileAction extends StatelessWidget {
  const _ProfileAction({required this.account});

  final WalletAccount account;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return IconButton(
      icon: const Icon(Icons.person_outline),
      tooltip: l10n.editProfileTooltip,
      onPressed: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ProfileScreen(account: account),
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
  const _SyncAction({required this.account});

  final WalletAccount account;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return IconButton(
      icon: const Icon(Icons.sync),
      tooltip: l10n.syncNow,
      onPressed: () async {
        // The controller owns the order (drain, pull, reconcile) and refuses
        // to overlap, so the button and the resume observer share one path.
        final run = await ref
            .read(syncControllerProvider.notifier)
            .run(account.id);
        if (!context.mounted || run == null) return;
        final messenger = ScaffoldMessenger.of(context);
        final failure = run.failure;
        if (failure != null) {
          messenger.showSnackBar(
            SnackBar(content: Text(l10n.profileSyncFailed(failure.message))),
          );
          return;
        }
        // A disagreement is the one outcome the owner has to act on, so it is
        // said before the counts instead of being folded into them.
        if (run.pulled.diverged > 0) {
          messenger.showSnackBar(
            SnackBar(
              content: Text(l10n.pullDivergedNotice(run.pulled.diverged)),
            ),
          );
          return;
        }
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              run.hadNothingToDo
                  ? l10n.everythingSynced
                  : l10n.syncSummary(
                      run.pushed.synced,
                      run.pushed.retried,
                      run.pushed.failed,
                    ),
            ),
          ),
        );
      },
    );
  }
}
