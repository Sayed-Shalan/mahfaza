import 'package:flutter_test/flutter_test.dart';
import 'package:mahfaza/src/features/sync/data/drift_outbox_queue.dart';
import 'package:mahfaza/src/core/domain/currency.dart';
import 'package:mahfaza/src/core/domain/money.dart';
import 'package:mahfaza/src/features/sync/data/drift_sync_metadata_store.dart';
import 'package:mahfaza/src/features/sync/data/fake_sync_gateway.dart';
import 'package:mahfaza/src/features/sync/domain/ledger_failure.dart';
import 'package:mahfaza/src/features/sync/domain/sync_engine.dart';
import 'package:mahfaza/src/features/wallet/data/app_database.dart';
import 'package:mahfaza/src/features/wallet/data/drift_ledger_repository.dart';
import 'package:mahfaza/src/features/wallet/data/drift_wallet_repository.dart';
import 'package:mahfaza/src/features/wallet/domain/ledger_entry.dart';

import '../../../sqlite_test_setup.dart';

void main() {
  late AppDatabase db;
  late DriftWalletRepository wallets;
  late DriftLedgerRepository ledger;
  late DriftOutboxQueue queue;
  late String accountId;

  setUp(() async {
    overrideSqliteForHostTests();
    db = AppDatabase.forTesting();
    wallets = DriftWalletRepository(db);
    ledger = DriftLedgerRepository(db);
    queue = DriftOutboxQueue(db);
    final account = await wallets.createAccount(
      ownerName: 'Sayed',
      currencyCode: 'EGP',
    );
    accountId = account.valueOrNull!.id;
  });

  tearDown(() async {
    await db.close();
  });

  SyncEngine engineWith(FakeSyncGateway gateway, {int maxAttempts = 5}) {
    return SyncEngine(
      queue: queue,
      gateway: gateway,
      ledger: ledger,
      maxAttempts: maxAttempts,
    );
  }

  Future<LedgerEntry> recordTransfer({int amountMinor = 1000}) async {
    final result = await ledger.record(
      accountId: accountId,
      kind: LedgerKind.transferOut,
      amountMinor: amountMinor,
      counterparty: 'Mona',
    );
    return result.valueOrNull!;
  }

  test('drains the queue FIFO and marks entries synced', () async {
    final first = await recordTransfer(amountMinor: 1000);
    final second = await recordTransfer(amountMinor: 2000);
    final gateway = FakeSyncGateway();

    final summary = await engineWith(gateway).syncOnce();

    expect(summary.processed, 2);
    expect(summary.synced, 2);
    expect(summary.failed, 0);
    // FIFO: the earlier entry's key reached the backend first.
    expect(gateway.accepted.toList(), [
      first.idempotencyKey,
      second.idempotencyKey,
    ]);
    expect(await queue.pending(), isEmpty);
    final entries = await ledger.watchEntries(accountId).first;
    expect(entries.every((e) => e.status == SyncStatus.synced), isTrue);
  });

  test('rejected operations stay queued with their attempts counted', () async {
    final entry = await recordTransfer();
    final gateway = FakeSyncGateway(rejectKeys: {entry.idempotencyKey});

    final summary = await engineWith(gateway).syncOnce();

    expect(summary.retried, 1);
    expect(summary.synced, 0);
    final pending = await queue.pending();
    expect(pending, hasLength(1));
    expect(pending.single.attempts, 1);
    expect(pending.single.idempotencyKey, entry.idempotencyKey);
    final entries = await ledger.watchEntries(accountId).first;
    expect(entries.single.status, SyncStatus.pending);
  });

  test(
    'a later successful pass settles a previously rejected operation',
    () async {
      final entry = await recordTransfer();
      final gateway = FakeSyncGateway(rejectKeys: {entry.idempotencyKey});
      final engine = engineWith(gateway);

      await engine.syncOnce();
      // The backend "recovers": a gateway without the rejection accepts
      // the retry, and the accepted key makes any further replay a no-op.
      final recovered = FakeSyncGateway()..accepted.add(entry.idempotencyKey);
      final summary = await engineWith(recovered).syncOnce();

      expect(summary.synced, 1);
      expect(await queue.pending(), isEmpty);
      final entries = await ledger.watchEntries(accountId).first;
      expect(entries.single.status, SyncStatus.synced);
    },
  );

  test(
    'exhausting attempts marks the entry failed and drops the operation',
    () async {
      await recordTransfer();
      final gateway = FakeSyncGateway(rejectAll: true);
      final engine = engineWith(gateway, maxAttempts: 2);

      final first = await engine.syncOnce();
      expect(first.retried, 1);
      final second = await engine.syncOnce();
      expect(second.failed, 1);

      expect(await queue.pending(), isEmpty);
      final entries = await ledger.watchEntries(accountId).first;
      expect(entries.single.status, SyncStatus.failed);
    },
  );

  test(
    'an idempotent replay after a crash mid-pass does not double-apply',
    () async {
      final entry = await recordTransfer();
      final gateway = FakeSyncGateway();
      // Simulate: the backend accepted the operation, then the app crashed
      // before the outbox row was removed. The next pass re-submits.
      gateway.accepted.add(entry.idempotencyKey);

      final summary = await engineWith(gateway).syncOnce();

      expect(summary.synced, 1);
      expect(await queue.pending(), isEmpty);
      final entries = await ledger.watchEntries(accountId).first;
      expect(entries.single.status, SyncStatus.synced);
      // The balance reflects the entry exactly once.
      final balance = await wallets.watchBalance(accountId).first;
      expect(balance.minorAmount, -1000);
    },
  );

  test('an empty queue is a no-op', () async {
    final summary = await engineWith(FakeSyncGateway()).syncOnce();
    expect(summary.processed, 0);
  });

  test('the queue reports when it last drained', () async {
    expect(await queue.lastSync(), isNull);

    final at = DateTime.utc(2026, 12, 19, 6);
    await queue.recordLastSync(at);

    expect(await queue.lastSync(), at.toLocal());
  });

  group('pull', () {
    LedgerEntry remoteEntry({
      required String id,
      required String key,
      required int amountMinor,
      required LedgerKind kind,
      required DateTime createdAt,
      String? counterparty,
    }) {
      return LedgerEntry(
        id: id,
        accountId: accountId,
        kind: kind,
        amount: Money(amountMinor, Currency.egp),
        status: SyncStatus.synced,
        idempotencyKey: key,
        createdAt: createdAt,
        updatedAt: createdAt,
        counterparty: counterparty,
      );
    }

    SyncEngine pullEngineWith(FakeSyncGateway gateway) {
      return SyncEngine(
        queue: queue,
        gateway: gateway,
        ledger: ledger,
        metadata: DriftSyncMetadataStore(db),
      );
    }

    test('stores entries another device wrote and marks them synced', () async {
      final gateway = FakeSyncGateway()
        ..seedRemote([
          remoteEntry(
            id: 'remote-1',
            key: 'key-1',
            amountMinor: 25000,
            kind: LedgerKind.transferIn,
            createdAt: DateTime.utc(2026, 12, 14, 8),
            counterparty: 'Karim',
          ),
        ]);

      final result = await pullEngineWith(gateway).pullOnce(accountId);

      expect(result.valueOrNull?.fetched, 1);
      expect(result.valueOrNull?.inserted, 1);
      final entries = await ledger.watchEntries(accountId).first;
      expect(entries.single.id, 'remote-1');
      expect(entries.single.status, SyncStatus.synced);
      // The balance now includes money that arrived while offline.
      expect((await wallets.watchBalance(accountId).first).minorAmount, 25000);
    });

    test('a second pull inserts nothing and keeps the cursor moving', () async {
      final gateway = FakeSyncGateway()
        ..seedRemote([
          remoteEntry(
            id: 'remote-1',
            key: 'key-1',
            amountMinor: 10000,
            kind: LedgerKind.topUp,
            createdAt: DateTime.utc(2026, 12, 14, 8),
          ),
        ]);
      final engine = pullEngineWith(gateway);

      await engine.pullOnce(accountId);
      final second = await engine.pullOnce(accountId);

      // The boundary entry is fetched again rather than risk skipping one
      // written in the same instant, and the insert drops it.
      expect(second.valueOrNull?.fetched, 1);
      expect(second.valueOrNull?.inserted, 0);
      expect(gateway.lastSince, DateTime.utc(2026, 12, 14, 8));
      expect((await ledger.watchEntries(accountId).first), hasLength(1));
      expect((await wallets.watchBalance(accountId).first).minorAmount, 10000);
    });

    test(
      'a pulled entry never overwrites a row this device already has',
      () async {
        final local = (await ledger.record(
          accountId: accountId,
          kind: LedgerKind.transferOut,
          amountMinor: 15000,
          counterparty: 'Mona',
        )).valueOrNull!;
        final gateway = FakeSyncGateway()
          ..seedRemote([
            remoteEntry(
              id: 'remote-conflict',
              key: local.idempotencyKey,
              amountMinor: 15000,
              kind: LedgerKind.transferOut,
              counterparty: 'Mona',
              createdAt: local.createdAt,
            ),
          ]);

        final result = await pullEngineWith(gateway).pullOnce(accountId);

        // Nothing new to insert, but the write the backend holds is no longer
        // pending: it landed while this device was offline.
        expect(result.valueOrNull?.inserted, 0);
        expect(result.valueOrNull?.reconciled, 1);
        expect(result.valueOrNull?.diverged, 0);
        final entries = await ledger.watchEntries(accountId).first;
        expect(entries, hasLength(1));
        expect(entries.single.amount.minorAmount, 15000);
        expect(entries.single.status, SyncStatus.synced);
        // The outbox row that would re-send it is gone.
        expect(await queue.pending(), isEmpty);
      },
    );

    test(
      'a pulled entry the backend stored differently fails the local write',
      () async {
        final local = (await ledger.record(
          accountId: accountId,
          kind: LedgerKind.transferOut,
          amountMinor: 15000,
          counterparty: 'Mona',
        )).valueOrNull!;
        final gateway = FakeSyncGateway()
          ..seedRemote([
            remoteEntry(
              id: 'remote-diverged',
              key: local.idempotencyKey,
              amountMinor: 99000,
              kind: LedgerKind.transferOut,
              counterparty: 'Mona',
              createdAt: local.createdAt,
            ),
          ]);

        final result = await pullEngineWith(gateway).pullOnce(accountId);

        // The backend holds our key, but not our amount. Reporting the write as
        // landed would show a transfer the backend never recorded.
        expect(result.valueOrNull?.reconciled, 0);
        expect(result.valueOrNull?.diverged, 1);
        final entries = await ledger.watchEntries(accountId).first;
        expect(entries, hasLength(1));
        expect(entries.single.status, SyncStatus.failed);
        final failure = entries.single.failure;
        expect(failure, isA<StoredDifferently>());
        expect((failure! as StoredDifferently).remoteAmount.minorAmount, 99000);
        // Still our amount on screen, and no resend queued: a replay cannot
        // repair a stored difference.
        expect(entries.single.amount.minorAmount, 15000);
        expect(await queue.pending(), isEmpty);
      },
    );

    test('an entry this device already synced is left alone', () async {
      final local = (await ledger.record(
        accountId: accountId,
        kind: LedgerKind.topUp,
        amountMinor: 5000,
      )).valueOrNull!;
      await ledger.markSynced(local.idempotencyKey);
      final gateway = FakeSyncGateway()
        ..seedRemote([
          remoteEntry(
            id: 'remote-copy',
            key: local.idempotencyKey,
            amountMinor: 5000,
            kind: LedgerKind.topUp,
            createdAt: local.createdAt,
          ),
        ]);

      final result = await pullEngineWith(gateway).pullOnce(accountId);

      expect(result.valueOrNull?.inserted, 0);
      expect(result.valueOrNull?.reconciled, 0);
      expect(await ledger.watchEntries(accountId).first, hasLength(1));
    });

    test('a failing pull leaves the ledger untouched', () async {
      final gateway = FakeSyncGateway(rejectAll: true)
        ..seedRemote([
          remoteEntry(
            id: 'remote-1',
            key: 'key-1',
            amountMinor: 10000,
            kind: LedgerKind.topUp,
            createdAt: DateTime.utc(2026, 12, 14, 8),
          ),
        ]);

      final result = await pullEngineWith(gateway).pullOnce(accountId);

      expect(result.isErr, isTrue);
      expect(await ledger.watchEntries(accountId).first, isEmpty);
    });
  });
}
