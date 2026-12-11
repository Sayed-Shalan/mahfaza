import '../../wallet/domain/account_profile.dart';

/// What one reconciliation pass decided about the account profile.
enum ReconciliationOutcome {
  /// Both sides already hold the same content; nothing to write.
  inSync,

  /// Only the server changed: the local copy fast-forwards.
  remoteApplied,

  /// Only this device changed: the server fast-forwards.
  localPushed,

  /// Both sides changed since the last sync and the newer server version won.
  conflictRemoteWon,

  /// Both sides changed since the last sync and the newer local version won.
  conflictLocalWon,
}

/// The result of comparing a local profile with the server's copy.
final class ProfileReconciliation {
  const ProfileReconciliation({
    required this.outcome,
    required this.winner,
    this.loser,
  });

  final ReconciliationOutcome outcome;

  /// The version both sides should end up holding.
  final AccountProfile winner;

  /// The version that was replaced, present only when both sides had changed.
  /// It is kept so a replaced value is never silently lost.
  final AccountProfile? loser;

  bool get isConflict =>
      outcome == ReconciliationOutcome.conflictRemoteWon ||
      outcome == ReconciliationOutcome.conflictLocalWon;

  /// Whether the local row has to be rewritten from the server's version.
  bool get remoteChanged =>
      outcome == ReconciliationOutcome.remoteApplied ||
      outcome == ReconciliationOutcome.conflictRemoteWon;

  /// Whether the server has to be told about the local version.
  bool get needsPush =>
      outcome == ReconciliationOutcome.localPushed ||
      outcome == ReconciliationOutcome.conflictLocalWon;

  @override
  String toString() =>
      'ProfileReconciliation(${outcome.name}, winner: ${winner.ownerName})';
}

/// Decides which copy of a mutable record survives a sync pass.
///
/// Three versions matter: the base (what both sides last agreed on), the local
/// copy, and the remote copy. Comparing each side with the base is what tells
/// a real conflict from a one-sided edit; comparing the two versions directly
/// would call every one-sided edit a conflict.
class ProfileConflictResolver {
  const ProfileConflictResolver();

  ProfileReconciliation reconcile({
    required AccountProfile local,
    required AccountProfile remote,
    AccountProfile? base,
  }) {
    if (local.sameContentAs(remote)) {
      return ProfileReconciliation(
        outcome: ReconciliationOutcome.inSync,
        winner: local,
      );
    }
    if (base != null && local.sameContentAs(base)) {
      return ProfileReconciliation(
        outcome: ReconciliationOutcome.remoteApplied,
        winner: remote,
      );
    }
    if (base != null && remote.sameContentAs(base)) {
      return ProfileReconciliation(
        outcome: ReconciliationOutcome.localPushed,
        winner: local,
      );
    }
    // Either both sides moved away from the base, or there is no base at all
    // (the record was created independently on two devices). Both cases are a
    // conflict, and both resolve the same way.
    final remoteWins = remote.compareVersion(local) > 0;
    return ProfileReconciliation(
      outcome: remoteWins
          ? ReconciliationOutcome.conflictRemoteWon
          : ReconciliationOutcome.conflictLocalWon,
      winner: remoteWins ? remote : local,
      loser: remoteWins ? local : remote,
    );
  }
}
