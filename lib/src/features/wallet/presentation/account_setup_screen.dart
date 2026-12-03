import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/domain/currency.dart';
import '../data/providers.dart';

/// First-run wallet creation: owner name and account currency. This is the
/// only screen that writes the account row; afterwards the primary account
/// stream drives the home screen directly.
class AccountSetupScreen extends ConsumerStatefulWidget {
  const AccountSetupScreen({super.key});

  @override
  ConsumerState<AccountSetupScreen> createState() => _AccountSetupScreenState();
}

class _AccountSetupScreenState extends ConsumerState<AccountSetupScreen> {
  final _nameController = TextEditingController();
  Currency _currency = Currency.egp;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Enter the account owner name');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final result = await ref
        .read(walletRepositoryProvider)
        .createAccount(ownerName: name, currencyCode: _currency.code);
    result.fold(
      (_) {
        // The primary-account stream moves the app to the home screen.
      },
      (failure) {
        if (mounted) {
          // Failure messages are diagnostic, not user-facing copy.
          setState(() {
            _saving = false;
            _error = 'Could not create the wallet. Please try again.';
          });
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Set up your wallet')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Owner name',
                hintText: 'Name on the account',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<Currency>(
              initialValue: _currency,
              decoration: const InputDecoration(
                labelText: 'Currency',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final currency in Currency.supported)
                  DropdownMenuItem(value: currency, child: Text(currency.code)),
              ],
              onChanged: (currency) {
                if (currency != null) setState(() => _currency = currency);
              },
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
              onPressed: _saving ? null : _create,
              child: _saving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Create wallet'),
            ),
          ],
        ),
      ),
    );
  }
}
