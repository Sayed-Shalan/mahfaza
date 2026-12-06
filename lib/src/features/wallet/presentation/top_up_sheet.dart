import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../core/domain/money.dart';
import '../data/providers.dart';
import '../domain/ledger_entry.dart';
import 'wallet_providers.dart';

/// Modal sheet that records a top-up. The write goes through
/// [LedgerRepository.record], so the entry and its outbox operation are
/// committed in one transaction and the balance updates through the same
/// stream the sync engine will write into later.
Future<void> showTopUpSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) => const TopUpSheet(),
  );
}

class TopUpSheet extends ConsumerStatefulWidget {
  const TopUpSheet({super.key});

  @override
  ConsumerState<TopUpSheet> createState() => _TopUpSheetState();
}

class _TopUpSheetState extends ConsumerState<TopUpSheet> {
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    final l10n = AppLocalizations.of(context);
    final account = ref.read(primaryAccountProvider).valueOrNull;
    if (account == null) return;
    final Money amount;
    try {
      amount = Money.parse(_amountController.text, account.currency);
    } on FormatException {
      setState(() => _error = l10n.errorInvalidAmount);
      return;
    }
    if (!amount.isPositive) {
      setState(() => _error = l10n.errorAmountPositive);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final note = _noteController.text.trim();
    final result = await ref
        .read(ledgerRepositoryProvider)
        .record(
          accountId: account.id,
          kind: LedgerKind.topUp,
          amountMinor: amount.minorAmount,
          note: note.isEmpty ? null : note,
        );
    if (!mounted) return;
    result.fold((_) => Navigator.of(context).pop(), (failure) {
      // Failure messages are diagnostic, not user-facing copy.
      setState(() {
        _saving = false;
        _error = l10n.errorTopUpFailed;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ).add(const EdgeInsets.all(24)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.topUp, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          TextField(
            controller: _amountController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            autofocus: true,
            decoration: InputDecoration(
              labelText: l10n.amountLabel,
              hintText: '0.00',
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _noteController,
            decoration: InputDecoration(
              labelText: l10n.noteOptionalLabel,
              border: const OutlineInputBorder(),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _saving ? null : _confirm,
            child: _saving
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(l10n.confirmTopUp),
          ),
        ],
      ),
    );
  }
}
