import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../core/domain/currency.dart';
import '../data/providers.dart';
import '../domain/wallet_account.dart';
import 'wallet_providers.dart';

/// Editing the account holder's name.
///
/// This is the app's only local write to a mutable record, so it is also where
/// the conflict machinery starts: saving moves the profile's revision forward,
/// which is what makes the next sync see this device as the side that changed.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key, required this.account});

  final WalletAccount account;

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  late final TextEditingController _nameController;
  late Currency _currency;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.account.ownerName);
    _currency = widget.account.currency;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = l10n.errorEnterOwnerName);
      return;
    }
    if (name == widget.account.ownerName &&
        _currency == widget.account.currency) {
      // Nothing changed, so nothing is written and no revision is burned.
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final result = await ref
        .read(walletRepositoryProvider)
        .updateProfile(
          accountId: widget.account.id,
          ownerName: name,
          currencyCode: _currency.code,
        );
    if (!mounted) return;
    result.fold(
      (_) {
        final messenger = ScaffoldMessenger.of(context);
        Navigator.of(context).pop();
        messenger.showSnackBar(SnackBar(content: Text(l10n.profileSaved)));
      },
      (failure) {
        setState(() {
          _saving = false;
          // The failure message is diagnostic; the citizen gets a sentence.
          _error = l10n.profileSaveFailed(failure.message);
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // The currency is fixed once money has moved: every entry is read in the
    // account's currency, so a relabel would restate history.
    final hasEntries =
        ref.watch(ledgerEntriesProvider).valueOrNull?.isNotEmpty ?? false;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.profileTitle)),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _nameController,
              enabled: !_saving,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: l10n.ownerNameLabel,
                border: const OutlineInputBorder(),
              ),
              onSubmitted: (_) => _save(),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<Currency>(
              initialValue: _currency,
              decoration: InputDecoration(
                labelText: l10n.currencyLabel,
                border: const OutlineInputBorder(),
                helperText: hasEntries ? l10n.currencyLockedHint : null,
              ),
              items: [
                for (final currency in Currency.supported)
                  DropdownMenuItem(value: currency, child: Text(currency.code)),
              ],
              onChanged: hasEntries || _saving
                  ? null
                  : (currency) {
                      if (currency != null) {
                        setState(() => _currency = currency);
                      }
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
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(l10n.save),
            ),
          ],
        ),
      ),
    );
  }
}
