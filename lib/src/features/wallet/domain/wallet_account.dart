import '../../../core/domain/currency.dart';

/// A wallet account. The demo holds a single primary account per device;
/// the model already carries an id so multi-account support is an additive
/// change, not a migration of assumptions.
final class WalletAccount {
  const WalletAccount({
    required this.id,
    required this.ownerName,
    required this.currency,
    required this.createdAt,
  });

  final String id;
  final String ownerName;
  final Currency currency;
  final DateTime createdAt;

  @override
  bool operator ==(Object other) =>
      other is WalletAccount &&
      other.id == id &&
      other.ownerName == ownerName &&
      other.currency == currency &&
      other.createdAt == createdAt;

  @override
  int get hashCode => Object.hash(id, ownerName, currency, createdAt);
}
