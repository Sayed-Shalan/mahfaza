import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../domain/ledger_entry.dart';
import 'money_format.dart';

/// One row in the activity list: what happened, with whom, when, how much,
/// and where the entry stands against the backend.
class LedgerEntryTile extends StatelessWidget {
  const LedgerEntryTile({super.key, required this.entry});

  final LedgerEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final outgoing = entry.signedAmount.isNegative;
    return ListTile(
      leading: CircleAvatar(child: Icon(_iconFor(entry.kind))),
      title: Text(_titleFor(entry.kind)),
      subtitle: Text(
        [
          if (entry.counterparty != null) entry.counterparty!,
          if (entry.note != null) entry.note!,
          DateFormat.yMMMd().add_Hm().format(entry.createdAt.toLocal()),
        ].join(' · '),
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            formatSignedAmount(entry.signedAmount),
            style: theme.textTheme.titleSmall?.copyWith(
              color: outgoing
                  ? theme.colorScheme.error
                  : theme.colorScheme.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (entry.status != SyncStatus.synced) _StatusChip(entry.status),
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

  String _titleFor(LedgerKind kind) => switch (kind) {
    LedgerKind.topUp => 'Top up',
    LedgerKind.transferOut => 'Sent',
    LedgerKind.transferIn => 'Received',
    LedgerKind.adjustment => 'Adjustment',
  };
}

/// Honest sync state: an offline-first wallet must never pretend a pending
/// write already happened remotely.
class _StatusChip extends StatelessWidget {
  const _StatusChip(this.status);

  final SyncStatus status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (label, color) = switch (status) {
      SyncStatus.pending => ('Pending', theme.colorScheme.tertiary),
      SyncStatus.failed => ('Failed', theme.colorScheme.error),
      SyncStatus.synced => ('', theme.colorScheme.primary),
    };
    return Text(
      label,
      style: theme.textTheme.labelSmall?.copyWith(color: color),
    );
  }
}
