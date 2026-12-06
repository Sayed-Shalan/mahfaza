import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../core/domain/money.dart';
import '../data/providers.dart';
import '../domain/ledger_entry.dart';
import 'money_format.dart';
import 'wallet_providers.dart';

/// Sends money to another wallet holder.
///
/// The write is local-first: [LedgerRepository.record] commits the entry and
/// its outbox operation in one transaction with a client-generated
/// idempotency key, so the transfer appears in the activity list as pending
/// immediately and the sync engine can retry it safely (see ADR 0003).
class SendScreen extends ConsumerStatefulWidget {
  const SendScreen({super.key});

  @override
  ConsumerState<SendScreen> createState() => _SendScreenState();
}

class _SendScreenState extends ConsumerState<SendScreen> {
  final _recipientController = TextEditingController();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _recipientController.dispose();
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final account = ref.read(primaryAccountProvider).valueOrNull;
    final balance = ref.read(balanceProvider).valueOrNull;
    if (account == null || balance == null) return;
    final recipient = _recipientController.text.trim();
    if (recipient.isEmpty) {
      setState(() => _error = l10n.errorEnterRecipient);
      return;
    }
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
    if (amount > balance) {
      setState(
        () => _error = l10n.errorInsufficientBalance(
          formatMoney(balance, locale: locale),
        ),
      );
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
          kind: LedgerKind.transferOut,
          amountMinor: amount.minorAmount,
          counterparty: recipient,
          note: note.isEmpty ? null : note,
        );
    if (!mounted) return;
    result.fold((_) => Navigator.of(context).pop(), (failure) {
      // Failure messages are diagnostic, not user-facing copy.
      setState(() {
        _saving = false;
        _error = l10n.errorTransferFailed;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final balance = ref.watch(balanceProvider).valueOrNull;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.sendMoneyTitle)),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          if (balance != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(
                l10n.availableBalance(
                  formatMoney(
                    balance,
                    locale: Localizations.localeOf(context).toLanguageTag(),
                  ),
                ),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          TextField(
            controller: _recipientController,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: l10n.recipientLabel,
              hintText: l10n.recipientHint,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _amountController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: l10n.amountLabel,
              hintText: '0.00',
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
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
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _saving ? null : _send,
            child: _saving
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(l10n.confirmTransfer),
          ),
        ],
      ),
    );
  }
}
