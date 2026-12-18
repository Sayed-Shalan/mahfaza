import 'package:flutter_test/flutter_test.dart';

import '../../../../sqlite_test_setup.dart';
import 'package:mahfaza/src/core/domain/failure.dart';
import 'package:mahfaza/src/features/wallet/data/app_database.dart';
import 'package:mahfaza/src/features/wallet/data/drift_ledger_repository.dart';
import 'package:mahfaza/src/features/wallet/data/drift_wallet_repository.dart';
import 'package:mahfaza/src/features/sync/data/drift_outbox_queue.dart';
import 'package:mahfaza/src/features/wallet/domain/ledger_entry.dart';

void main() {
  late AppDatabase db;
  late DriftLedgerRepository ledger;

  setUp(() async {
    overrideSqliteForHostTests();
    db = AppDatabase.forTesting();
    ledger = DriftLedgerRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  Future<String> createAccount() async {
    final wallets = DriftWalletRepository(db);
    final result = await wallets.createAccount(
      ownerName: 'Sayed',
      currencyCode: 'EGP',
    );
    return result.valueOrNull!.id;
  }

  group('record', () {
    test('rejects a non-positive amount', () async {
      final id = await createAccount();
      final result = await ledger.record(
        accountId: id,
        kind: LedgerKind.topUp,
        amountMinor: 0,
      );
      expect(result.failureOrNull, isA<ValidationFailure>());
    });

    test('rejects an unknown account', () async {
      final result = await ledger.record(
        accountId: 'missing',
        kind: LedgerKind.topUp,
        amountMinor: 100,
      );
      expect(result.failureOrNull, isA<ValidationFailure>());
    });

    test('writes the entry pending with an idempotency key', () async {
      final id = await createAccount();
      final result = await ledger.record(
        accountId: id,
        kind: LedgerKind.transferOut,
        amountMinor: 7500,
        counterparty: 'Mona',
        note: 'Dinner',
      );
      final entry = result.valueOrNull!;
      expect(entry.status, SyncStatus.pending);
      expect(entry.idempotencyKey, isNotEmpty);
      expect(entry.amount.minorAmount, 7500);
      expect(entry.counterparty, 'Mona');
    });

    test('enqueues the outbox operation in the same transaction', () async {
      final id = await createAccount();
      final result = await ledger.record(
        accountId: id,
        kind: LedgerKind.topUp,
        amountMinor: 10000,
      );
      final entry = result.valueOrNull!;

      final operations = await db.select(db.outboxOperations).get();
      expect(operations, hasLength(1));
      expect(operations.single.idempotencyKey, entry.idempotencyKey);
      expect(operations.single.operationType, 'recordLedgerEntry');
      expect(operations.single.attempts, 0);
    });

    test('assigns a unique idempotency key per entry', () async {
      final id = await createAccount();
      final keys = <String>{};
      for (var i = 0; i < 5; i++) {
        final result = await ledger.record(
          accountId: id,
          kind: LedgerKind.topUp,
          amountMinor: 100,
        );
        keys.add(result.valueOrNull!.idempotencyKey);
      }
      expect(keys, hasLength(5));
    });
  });

  group('watchEntries', () {
    test('emits newest first', () async {
      final id = await createAccount();
      await ledger.record(
        accountId: id,
        kind: LedgerKind.topUp,
        amountMinor: 100,
        note: 'first',
      );
      // Distinct createdAt values so ordering is deterministic.
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await ledger.record(
        accountId: id,
        kind: LedgerKind.topUp,
        amountMinor: 200,
        note: 'second',
      );

      final entries = await ledger.watchEntries(id).first;
      expect(entries.map((e) => e.note), ['second', 'first']);
    });
  });

  group('status transitions', () {
    test('markSynced moves the entry to synced', () async {
      final id = await createAccount();
      final result = await ledger.record(
        accountId: id,
        kind: LedgerKind.topUp,
        amountMinor: 100,
      );
      final key = result.valueOrNull!.idempotencyKey;

      final markResult = await ledger.markSynced(key);
      expect(markResult.isOk, isTrue);

      final entries = await ledger.watchEntries(id).first;
      expect(entries.single.status, SyncStatus.synced);
    });

    test('markFailed moves the entry to failed', () async {
      final id = await createAccount();
      final result = await ledger.record(
        accountId: id,
        kind: LedgerKind.topUp,
        amountMinor: 100,
      );
      final key = result.valueOrNull!.idempotencyKey;

      await ledger.markFailed(key, 'server rejected');
      final entries = await ledger.watchEntries(id).first;
      expect(entries.single.status, SyncStatus.failed);
    });

    test('markFailed keeps the reason on the entry', () async {
      final id = await createAccount();
      final recorded = await ledger.record(
        accountId: id,
        kind: LedgerKind.transferOut,
        amountMinor: 900,
      );

      await ledger.markFailed(
        recorded.valueOrNull!.idempotencyKey,
        'insufficient funds at the backend',
      );

      final entry = (await ledger.watchEntries(id).first).single;
      expect(entry.status, SyncStatus.failed);
      expect(entry.failureReason, 'insufficient funds at the backend');
    });

    test('a later success clears the stored reason', () async {
      final id = await createAccount();
      final recorded = await ledger.record(
        accountId: id,
        kind: LedgerKind.topUp,
        amountMinor: 900,
      );
      final key = recorded.valueOrNull!.idempotencyKey;
      await ledger.markFailed(key, 'transient');

      await ledger.markSynced(key);

      final entry = (await ledger.watchEntries(id).first).single;
      expect(entry.status, SyncStatus.synced);
      expect(entry.failureReason, isNull);
    });

    test('a retry clears the stored reason', () async {
      final id = await createAccount();
      final recorded = await ledger.record(
        accountId: id,
        kind: LedgerKind.topUp,
        amountMinor: 900,
      );
      final key = recorded.valueOrNull!.idempotencyKey;
      await ledger.markFailed(key, 'transient');

      await ledger.retryFailed(key);

      final entry = (await ledger.watchEntries(id).first).single;
      expect(entry.status, SyncStatus.pending);
      expect(entry.failureReason, isNull);
    });

    test('marking an unknown key is a StorageFailure', () async {
      final result = await ledger.markSynced('no-such-key');
      expect(result.failureOrNull, isA<StorageFailure>());
    });
  });

  group('retryFailed', () {
    test('a failed entry goes back to pending and is queued again', () async {
      final id = await createAccount();
      final recorded = await ledger.record(
        accountId: id,
        kind: LedgerKind.transferOut,
        amountMinor: 2500,
        counterparty: 'Mona',
      );
      final key = recorded.valueOrNull!.idempotencyKey;
      await ledger.markFailed(key, 'server rejected');
      // The engine removes the outbox row when an operation goes poison.
      await DriftOutboxQueue(
        db,
      ).remove((await DriftOutboxQueue(db).pending()).single.id);

      final result = await ledger.retryFailed(key);

      expect(result.isOk, isTrue);
      final entry = (await ledger.watchEntries(id).first).single;
      expect(entry.status, SyncStatus.pending);
      final queued = await DriftOutboxQueue(db).pending();
      expect(queued, hasLength(1));
      expect(queued.single.idempotencyKey, key);
      expect(queued.single.attempts, 0);
    });

    test('the retry keeps the original idempotency key', () async {
      final id = await createAccount();
      final recorded = await ledger.record(
        accountId: id,
        kind: LedgerKind.topUp,
        amountMinor: 1000,
      );
      final key = recorded.valueOrNull!.idempotencyKey;
      await ledger.markFailed(key, 'server rejected');

      await ledger.retryFailed(key);

      // Same key means a request that did land is replayed, not repeated.
      final entry = (await ledger.watchEntries(id).first).single;
      expect(entry.idempotencyKey, key);
      expect(entry.amount.minorAmount, 1000);
    });

    test('an entry that is not failed cannot be retried', () async {
      final id = await createAccount();
      final recorded = await ledger.record(
        accountId: id,
        kind: LedgerKind.topUp,
        amountMinor: 1000,
      );

      final result = await ledger.retryFailed(
        recorded.valueOrNull!.idempotencyKey,
      );

      expect(result.failureOrNull, isA<ValidationFailure>());
    });

    test('an unknown key is a StorageFailure', () async {
      final result = await ledger.retryFailed('no-such-key');
      expect(result.failureOrNull, isA<StorageFailure>());
    });
  });
}
