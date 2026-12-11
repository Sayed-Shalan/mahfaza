import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mahfaza/src/core/domain/currency.dart';
import 'package:mahfaza/src/features/sync/data/fake_profile_gateway.dart';
import 'package:mahfaza/src/features/sync/domain/conflict_repository.dart';
import 'package:mahfaza/src/features/sync/domain/profile_conflict.dart';
import 'package:mahfaza/src/features/sync/domain/profile_reconciliation.dart';
import 'package:mahfaza/src/features/sync/domain/profile_sync_service.dart';
import 'package:mahfaza/src/features/sync/domain/sync_metadata_store.dart';
import 'package:mahfaza/src/features/wallet/data/app_database.dart';
import 'package:mahfaza/src/features/wallet/data/drift_wallet_repository.dart';
import 'package:mahfaza/src/features/wallet/domain/account_profile.dart';

import '../../../sqlite_test_setup.dart';

class _InMemoryMetadataStore implements SyncMetadataStore {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;
}

class _InMemoryConflictRepository implements ConflictRepository {
  final List<ProfileConflict> recorded = [];
  final List<String> acknowledged = [];
  final _controller = StreamController<List<ProfileConflict>>.broadcast();

  @override
  Future<void> record(ProfileConflict conflict) async {
    recorded.add(conflict);
    _controller.add(List.unmodifiable(recorded));
  }

  @override
  Stream<List<ProfileConflict>> watchUnacknowledged() => _controller.stream;

  @override
  Future<void> acknowledge(String conflictId) async {
    acknowledged.add(conflictId);
  }
}

void main() {
  late AppDatabase db;
  late DriftWalletRepository wallets;
  late FakeProfileGateway gateway;
  late _InMemoryMetadataStore metadata;
  late _InMemoryConflictRepository conflicts;
  late ProfileSyncService service;
  late String accountId;

  final baseTime = DateTime.utc(2026, 12, 11, 6);

  setUp(() async {
    overrideSqliteForHostTests();
    db = AppDatabase.forTesting();
    wallets = DriftWalletRepository(db);
    gateway = FakeProfileGateway();
    metadata = _InMemoryMetadataStore();
    conflicts = _InMemoryConflictRepository();
    service = ProfileSyncService(
      wallet: wallets,
      gateway: gateway,
      metadata: metadata,
      conflicts: conflicts,
      clock: () => baseTime.add(const Duration(hours: 1)),
    );
    final account = await wallets.createAccount(
      ownerName: 'Sayed',
      currencyCode: 'EGP',
    );
    accountId = account.valueOrNull!.id;
  });

  tearDown(() async {
    await db.close();
  });

  Future<AccountProfile> localProfile() async =>
      (await wallets.profileOf(accountId))!;

  AccountProfile version(String name, Duration after, {int revision = 2}) {
    return AccountProfile(
      accountId: accountId,
      ownerName: name,
      currency: Currency.egp,
      updatedAt: baseTime.add(after),
      revision: revision,
    );
  }

  Future<void> writeLocal(String name, Duration after, {int revision = 2}) {
    return (db.update(
      db.walletAccounts,
    )..where((row) => row.id.equals(accountId))).write(
      WalletAccountsCompanion(
        ownerName: Value(name),
        updatedAt: Value(baseTime.add(after)),
        revision: Value(revision),
      ),
    );
  }

  Future<void> writeBase(AccountProfile base) {
    return metadata.write(
      ProfileSyncService.baseKey(accountId),
      jsonEncode(base.toJson()),
    );
  }

  test(
    'a server that has never seen the account receives the local copy',
    () async {
      final result = await service.reconcile();

      expect(result.valueOrNull?.outcome, ReconciliationOutcome.localPushed);
      expect(gateway.saveCount, 1);
      expect(gateway.remoteProfile(accountId)?.ownerName, 'Sayed');
      expect(metadata.values, contains(ProfileSyncService.baseKey(accountId)));
      expect(conflicts.recorded, isEmpty);
    },
  );

  test('a server-only edit is applied locally without a push', () async {
    final base = await localProfile();
    await writeBase(base);
    gateway = FakeProfileGateway(
      remote: {accountId: version('Sayed Shalan', const Duration(minutes: 10))},
    );
    service = ProfileSyncService(
      wallet: wallets,
      gateway: gateway,
      metadata: metadata,
      conflicts: conflicts,
      clock: () => baseTime.add(const Duration(hours: 1)),
    );

    final result = await service.reconcile();

    expect(result.valueOrNull?.outcome, ReconciliationOutcome.remoteApplied);
    expect(gateway.saveCount, 0);
    expect((await localProfile()).ownerName, 'Sayed Shalan');
    expect(conflicts.recorded, isEmpty);
  });

  test('a local-only edit is pushed instead of being flagged', () async {
    final base = await localProfile();
    await writeBase(base);
    await writeLocal('Sayed Shalan', const Duration(minutes: 15));
    gateway = FakeProfileGateway(remote: {accountId: base});
    service = ProfileSyncService(
      wallet: wallets,
      gateway: gateway,
      metadata: metadata,
      conflicts: conflicts,
      clock: () => baseTime.add(const Duration(hours: 1)),
    );

    final result = await service.reconcile();

    expect(result.valueOrNull?.outcome, ReconciliationOutcome.localPushed);
    expect(gateway.saveCount, 1);
    expect(gateway.remoteProfile(accountId)?.ownerName, 'Sayed Shalan');
    expect(conflicts.recorded, isEmpty);
  });

  test(
    'both sides edited: the newer value wins and the replaced one is recorded',
    () async {
      await writeBase(version('S. Shalan', Duration.zero, revision: 1));
      await writeLocal('Local Name', const Duration(minutes: 5));
      gateway = FakeProfileGateway(
        remote: {
          accountId: version('Remote Name', const Duration(minutes: 20)),
        },
      );
      service = ProfileSyncService(
        wallet: wallets,
        gateway: gateway,
        metadata: metadata,
        conflicts: conflicts,
        clock: () => baseTime.add(const Duration(hours: 1)),
      );

      final result = await service.reconcile();

      expect(
        result.valueOrNull?.outcome,
        ReconciliationOutcome.conflictRemoteWon,
      );
      expect((await localProfile()).ownerName, 'Remote Name');
      expect(gateway.saveCount, 0);
      expect(conflicts.recorded, hasLength(1));
      final conflict = conflicts.recorded.single;
      expect(conflict.winner.ownerName, 'Remote Name');
      expect(conflict.loser.ownerName, 'Local Name');
      expect(conflict.resolvedAt, baseTime.add(const Duration(hours: 1)));
      // The base moves to the winner, so the next pass is not a conflict again.
      final next = await service.reconcile();
      expect(next.valueOrNull?.outcome, ReconciliationOutcome.inSync);
    },
  );

  test('a failed fetch changes nothing on either side', () async {
    final before = await localProfile();
    gateway.failFetch = true;

    final result = await service.reconcile();

    expect(result.isErr, isTrue);
    expect(await localProfile(), before);
    expect(gateway.saveCount, 0);
    expect(conflicts.recorded, isEmpty);
  });
}
