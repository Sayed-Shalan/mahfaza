import '../../../core/domain/currency.dart';

/// The mutable part of a wallet account: the fields the owner can edit, and
/// therefore the fields two devices can disagree about.
///
/// A profile is versioned by [updatedAt] and [revision] so that a sync pass
/// can decide which copy is newer without trusting a server clock. Immutable
/// ledger entries never need this: only records that can be edited do.
final class AccountProfile {
  const AccountProfile({
    required this.accountId,
    required this.ownerName,
    required this.currency,
    required this.updatedAt,
    required this.revision,
  });

  final String accountId;
  final String ownerName;
  final Currency currency;

  /// When this version was written, in UTC. The primary ordering key for
  /// last-writer-wins.
  final DateTime updatedAt;

  /// How many times this device has written the record. Breaks ties when two
  /// devices wrote at the same instant, without trusting wall clocks to agree
  /// to the microsecond.
  final int revision;

  /// Content equality, ignoring the version stamps: two devices that typed
  /// the same name hold the same value even if they wrote it at different
  /// times, and that is not a conflict.
  bool sameContentAs(AccountProfile other) =>
      accountId == other.accountId &&
      ownerName == other.ownerName &&
      currency == other.currency;

  /// A total order over versions of the same record.
  ///
  /// Every device evaluates the same comparison on the same two versions and
  /// reaches the same answer, so a conflict resolves identically on both sides
  /// without a coordinator. The last two keys exist only to keep the order
  /// total: two devices that wrote at the same microsecond still converge on
  /// one value.
  int compareVersion(AccountProfile other) {
    final byTime = updatedAt.compareTo(other.updatedAt);
    if (byTime != 0) return byTime;
    final byRevision = revision.compareTo(other.revision);
    if (byRevision != 0) return byRevision;
    final byName = ownerName.compareTo(other.ownerName);
    if (byName != 0) return byName;
    return currency.code.compareTo(other.currency.code);
  }

  Map<String, Object?> toJson() => {
    'accountId': accountId,
    'ownerName': ownerName,
    'currencyCode': currency.code,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
    'revision': revision,
  };

  factory AccountProfile.fromJson(Map<String, Object?> json) {
    return AccountProfile(
      accountId: json['accountId']! as String,
      ownerName: json['ownerName']! as String,
      currency: Currency.fromCode(json['currencyCode']! as String),
      updatedAt: DateTime.parse(json['updatedAt']! as String).toUtc(),
      revision: json['revision']! as int,
    );
  }

  AccountProfile copyWith({
    String? ownerName,
    Currency? currency,
    DateTime? updatedAt,
    int? revision,
  }) {
    return AccountProfile(
      accountId: accountId,
      ownerName: ownerName ?? this.ownerName,
      currency: currency ?? this.currency,
      updatedAt: updatedAt ?? this.updatedAt,
      revision: revision ?? this.revision,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AccountProfile &&
      other.accountId == accountId &&
      other.ownerName == ownerName &&
      other.currency == currency &&
      other.updatedAt == updatedAt &&
      other.revision == revision;

  @override
  int get hashCode =>
      Object.hash(accountId, ownerName, currency, updatedAt, revision);

  @override
  String toString() =>
      'AccountProfile($accountId, $ownerName, ${currency.code}, '
      'updatedAt: $updatedAt, revision: $revision)';
}
