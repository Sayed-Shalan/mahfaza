import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
    final account = ref.read(primaryAccountProvider).valueOrNull;
    final balance = ref.read(balanceProvider).valueOrNull;
    if (account == null || balance == null) return;
    final recipient = _recipientController.text.trim();
    if (recipient.isEmpty) {
      setState(() => _error = 'Enter the recipient name');
      return;
    }
    final Money amount;
    try {
      amount = Money.parse(_amountController.text, account.currency);
    } on FormatException {
      setState(() => _error = 'Enter a valid amount');
      return;
    }
    if (!amount.isPositive) {
      setState(() => _error = 'Amount must be greater than zero');
      return;
    }
    if (amount > balance) {
      setState(
        () => _error = 'Insufficient balance: you have ${formatMoney(balance)}',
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
        _error = 'Could not record the transfer. Please try again.';
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final balance = ref.watch(balanceProvider).valueOrNull;
    return Scaffold(
      appBar: AppBar(title: const Text('Send money')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          if (balance != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(
                'Available: ${formatMoney(balance)}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          TextField(
            controller: _recipientController,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Recipient',
              hintText: 'Who are you sending to?',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _amountController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Amount',
              hintText: '0.00',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _noteController,
            decoration: const InputDecoration(
              labelText: 'Note (optional)',
              border: OutlineInputBorder(),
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
                : const Text('Confirm transfer'),
          ),
        ],
      ),
    );
  }
}
