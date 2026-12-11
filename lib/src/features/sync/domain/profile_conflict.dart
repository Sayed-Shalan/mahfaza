import '../../wallet/domain/account_profile.dart';

/// A profile write that replaced a different value held on the other side.
///
/// Recording it is the difference between resolving a conflict and hiding
/// one: the winner is applied, but the value it replaced stays readable until
/// the owner dismisses it.
final class ProfileConflict {
  const ProfileConflict({
    required this.id,
    required this.accountId,
    required this.winner,
    required this.loser,
    required this.resolvedAt,
    this.acknowledgedAt,
  });

  final String id;
  final String accountId;

  /// The version that was kept and is now the truth on both sides.
  final AccountProfile winner;

  /// The version that was replaced.
  final AccountProfile loser;

  final DateTime resolvedAt;
  final DateTime? acknowledgedAt;

  bool get isAcknowledged => acknowledgedAt != null;

  @override
  bool operator ==(Object other) =>
      other is ProfileConflict &&
      other.id == id &&
      other.accountId == accountId &&
      other.winner == winner &&
      other.loser == loser &&
      other.resolvedAt == resolvedAt &&
      other.acknowledgedAt == acknowledgedAt;

  @override
  int get hashCode =>
      Object.hash(id, accountId, winner, loser, resolvedAt, acknowledgedAt);
}
