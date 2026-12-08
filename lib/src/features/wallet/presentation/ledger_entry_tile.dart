import 'package:flutter/material.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../core/format/app_date_format.dart';
import '../domain/ledger_entry.dart';
import 'money_format.dart';

/// One row in the activity list: what happened, with whom, when, how much,
/// and where the entry stands against the backend.
class LedgerEntryTile extends StatelessWidget {
  const LedgerEntryTile({super.key, required this.entry});

  final LedgerEntry entry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final theme = Theme.of(context);
    final outgoing = entry.signedAmount.isNegative;
    final meta = [
      if (entry.counterparty != null) entry.counterparty!,
      if (entry.note != null) entry.note!,
    ].join(' · ');
    return ListTile(
      leading: CircleAvatar(child: Icon(_iconFor(entry.kind))),
      title: Text(_titleFor(l10n, entry.kind)),
      // The date and time get their own line. Joined into one paragraph they
      // wrap inside the date, which strands the year under the month and
      // reads as a broken date in Arabic.
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (meta.isNotEmpty) Text(meta),
          Text(
            formatLedgerDate(entry.createdAt, locale),
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            formatSignedAmount(entry.signedAmount, locale: locale),
            style: theme.textTheme.titleSmall?.copyWith(
              color: outgoing
                  ? theme.colorScheme.error
                  : theme.colorScheme.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (entry.status != SyncStatus.synced)
            _StatusChip(status: entry.status),
        ],
      ),
    );
  }

  IconData _iconFor(LedgerKind kind) => switch (kind) {
    LedgerKind.topUp => Icons.add_circle_outline,
    LedgerKind.transferOut => Icons.north_east,
    LedgerKind.transferIn => Icons.south_west,
    LedgerKind.adjustment => Icons.tune,
  };

  String _titleFor(AppLocalizations l10n, LedgerKind kind) => switch (kind) {
    LedgerKind.topUp => l10n.kindTopUp,
    LedgerKind.transferOut => l10n.kindSent,
    LedgerKind.transferIn => l10n.kindReceived,
    LedgerKind.adjustment => l10n.kindAdjustment,
  };
}

/// Honest sync state: an offline-first wallet must never pretend a pending
/// write already happened remotely.
class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final SyncStatus status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final (label, color) = switch (status) {
      SyncStatus.pending => (l10n.statusPending, theme.colorScheme.tertiary),
      SyncStatus.failed => (l10n.statusFailed, theme.colorScheme.error),
      SyncStatus.synced => ('', theme.colorScheme.primary),
    };
    return Text(
      label,
      style: theme.textTheme.labelSmall?.copyWith(color: color),
    );
  }
}
