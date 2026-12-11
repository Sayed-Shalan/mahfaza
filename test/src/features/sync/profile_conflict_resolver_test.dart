import 'package:flutter_test/flutter_test.dart';
import 'package:mahfaza/src/core/domain/currency.dart';
import 'package:mahfaza/src/features/sync/domain/profile_reconciliation.dart';
import 'package:mahfaza/src/features/wallet/domain/account_profile.dart';

void main() {
  const resolver = ProfileConflictResolver();
  final baseTime = DateTime.utc(2026, 12, 11, 6);

  AccountProfile profile({
    required String name,
    required int minutesAfterBase,
    int revision = 1,
  }) {
    return AccountProfile(
      accountId: 'account-1',
      ownerName: name,
      currency: Currency.egp,
      updatedAt: baseTime.add(Duration(minutes: minutesAfterBase)),
      revision: revision,
    );
  }

  test('identical content on both sides is not a conflict', () {
    final result = resolver.reconcile(
      local: profile(name: 'Sayed', minutesAfterBase: 0),
      remote: profile(name: 'Sayed', minutesAfterBase: 30, revision: 4),
      base: profile(name: 'Sayed', minutesAfterBase: 0),
    );

    expect(result.outcome, ReconciliationOutcome.inSync);
    expect(result.isConflict, isFalse);
    expect(result.remoteChanged, isFalse);
    expect(result.needsPush, isFalse);
  });

  test('a server-only edit fast-forwards the local copy', () {
    final base = profile(name: 'Sayed', minutesAfterBase: 0);
    final result = resolver.reconcile(
      local: base,
      remote: profile(name: 'Sayed Shalan', minutesAfterBase: 20),
      base: base,
    );

    expect(result.outcome, ReconciliationOutcome.remoteApplied);
    expect(result.remoteChanged, isTrue);
    expect(result.needsPush, isFalse);
    expect(result.winner.ownerName, 'Sayed Shalan');
  });

  test('a local-only edit is pushed instead of being called a conflict', () {
    final base = profile(name: 'Sayed', minutesAfterBase: 0);
    final result = resolver.reconcile(
      local: profile(name: 'Sayed Shalan', minutesAfterBase: 20),
      remote: base,
      base: base,
    );

    expect(result.outcome, ReconciliationOutcome.localPushed);
    expect(result.needsPush, isTrue);
    expect(result.remoteChanged, isFalse);
    expect(result.winner.ownerName, 'Sayed Shalan');
  });

  test('both sides edited: the newer version wins and the other is kept', () {
    final result = resolver.reconcile(
      local: profile(name: 'Sayed', minutesAfterBase: 10),
      remote: profile(name: 'Sayed Shalan', minutesAfterBase: 25),
      base: profile(name: 'S. Shalan', minutesAfterBase: 0),
    );

    expect(result.outcome, ReconciliationOutcome.conflictRemoteWon);
    expect(result.isConflict, isTrue);
    expect(result.winner.ownerName, 'Sayed Shalan');
    expect(result.loser?.ownerName, 'Sayed');
  });

  test('both sides edited, the local version is newer', () {
    final result = resolver.reconcile(
      local: profile(name: 'Sayed', minutesAfterBase: 40),
      remote: profile(name: 'Sayed Shalan', minutesAfterBase: 25),
      base: profile(name: 'S. Shalan', minutesAfterBase: 0),
    );

    expect(result.outcome, ReconciliationOutcome.conflictLocalWon);
    expect(result.winner.ownerName, 'Sayed');
    expect(result.loser?.ownerName, 'Sayed Shalan');
  });

  test('the same instant is broken by revision, not by device order', () {
    final result = resolver.reconcile(
      local: profile(name: 'Sayed', minutesAfterBase: 30, revision: 2),
      remote: profile(name: 'Sayed Shalan', minutesAfterBase: 30, revision: 3),
      base: profile(name: 'S. Shalan', minutesAfterBase: 0),
    );

    expect(result.outcome, ReconciliationOutcome.conflictRemoteWon);
    expect(result.winner.revision, 3);
  });

  test('the comparison is total, so both devices agree without a base', () {
    final a = profile(name: 'Sayed', minutesAfterBase: 30, revision: 2);
    final b = profile(name: 'Sayed', minutesAfterBase: 30, revision: 2);

    // Same clock, same revision, different content: the tiebreak decides, and
    // it decides the same way whichever side asks.
    final fromA = resolver.reconcile(
      local: a,
      remote: b.copyWith(ownerName: 'Zainab'),
    );
    final fromB = resolver.reconcile(
      local: b.copyWith(ownerName: 'Zainab'),
      remote: a,
    );

    expect(fromA.winner.ownerName, fromB.winner.ownerName);
    expect(fromA.winner.revision, fromB.winner.revision);
    expect(fromA.loser?.ownerName, fromB.loser?.ownerName);
  });
}
