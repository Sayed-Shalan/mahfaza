import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../data/providers.dart';
import '../../../core/format/app_date_format.dart';
import '../../sync/domain/ledger_failure.dart';
import '../domain/ledger_entry.dart';
import 'money_format.dart';

/// One row in the activity list: what happened, with whom, when, how much,
/// and where the entry stands against the backend.
///
/// The date sits on its own full-width line under the row instead of in the
/// subtitle column. In the subtitle it shares space with the amount, and a
/// wide amount (a four-figure top-up) squeezes the date until it wraps inside
/// itself, which strands the year under the month and reads as a broken date
/// in Arabic. A line of its own cannot be squeezed.
class LedgerEntryTile extends ConsumerWidget {
  const LedgerEntryTile({super.key, required this.entry});

  final LedgerEntry entry;

  /// Left inset that lines the date up with the title, matching the leading
  /// avatar (40) plus its gap (16).
  static const double _textInset = 56;

  /// The reason, in the language the citizen is reading.
  ///
  /// A backend rejection is shown as the backend wrote it: it is that
  /// service's message, and paraphrasing it would hide its wording. A
  /// disagreement is ours, so it is said in the app's language with both
  /// amounts formatted for the reader.
  static String _failureText(
    AppLocalizations l10n,
    String locale,
    LedgerFailure failure,
  ) {
    return switch (failure) {
      BackendRejection(:final message) => message,
      StoredDifferently(:final localAmount, :final remoteAmount) =>
        l10n.entryStoredDifferently(
          formatMoney(remoteAmount, locale: locale),
          formatMoney(localAmount, locale: locale),
        ),
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final theme = Theme.of(context);
    final outgoing = entry.signedAmount.isNegative;
    final meta = [
      if (entry.counterparty != null) entry.counterparty!,
      if (entry.note != null) entry.note!,
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(child: Icon(_iconFor(entry.kind))),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _titleFor(l10n, entry.kind),
                      style: theme.textTheme.bodyLarge,
                    ),
                    if (meta.isNotEmpty)
                      Text(meta, style: theme.textTheme.bodyMedium),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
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
                  // A disagreement is not a failed request: there is nothing
                  // to send again, so no retry is offered for it.
                  if (entry.status == SyncStatus.failed &&
                      entry.failure is! StoredDifferently)
                    _RetryButton(idempotencyKey: entry.idempotencyKey),
                  // A disagreement has one way out: take the amount the
                  // backend actually stored, which is what it will hold
                  // anyway.
                  if (entry.status == SyncStatus.failed &&
                      entry.failure is StoredDifferently)
                    _AcceptAmountButton(idempotencyKey: entry.idempotencyKey),
                  if (entry.status == SyncStatus.failed &&
                      entry.failure != null)
                    SizedBox(
                      width: 160,
                      child: Text(
                        _failureText(l10n, locale, entry.failure!),
                        textAlign: TextAlign.end,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: _textInset,
              top: 4,
            ),
            child: Text(
              formatLedgerDate(entry.createdAt, locale),
              style: theme.textTheme.bodySmall,
              maxLines: 1,
              softWrap: false,
            ),
          ),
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

/// Retries an entry the backend kept rejecting.
///
/// The retry keeps the original idempotency key, so a request that did reach
/// the backend before failing is replayed rather than repeated: the citizen
/// gets another attempt without risking a second transfer.
/// Takes the backend's amount for an entry it stored differently (ADR 0009).
class _AcceptAmountButton extends ConsumerWidget {
  const _AcceptAmountButton({required this.idempotencyKey});

  final String idempotencyKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return TextButton(
      style: TextButton.styleFrom(
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        minimumSize: const Size(48, 32),
      ),
      onPressed: () async {
        final result = await ref
            .read(ledgerRepositoryProvider)
            .acceptRemoteAmount(idempotencyKey);
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.isOk ? l10n.backendAmountAccepted : l10n.retryFailed,
            ),
          ),
        );
      },
      child: Text(l10n.acceptBackendAmount),
    );
  }
}

class _RetryButton extends ConsumerWidget {
  const _RetryButton({required this.idempotencyKey});

  final String idempotencyKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return TextButton(
      style: TextButton.styleFrom(
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        minimumSize: const Size(48, 32),
      ),
      onPressed: () async {
        final result = await ref
            .read(ledgerRepositoryProvider)
            .retryFailed(idempotencyKey);
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result.isOk ? l10n.retryQueued : l10n.retryFailed),
          ),
        );
      },
      child: Text(l10n.retry),
    );
  }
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
