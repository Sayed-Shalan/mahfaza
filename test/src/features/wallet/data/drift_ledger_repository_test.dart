import 'package:flutter_test/flutter_test.dart';

import '../../../../sqlite_test_setup.dart';
import 'package:mahfaza/src/core/domain/failure.dart';
import 'package:mahfaza/src/core/domain/money.dart';
import 'package:mahfaza/src/features/wallet/data/app_database.dart';
import 'package:mahfaza/src/features/wallet/data/drift_ledger_repository.dart';
import 'package:mahfaza/src/features/wallet/data/drift_wallet_repository.dart';
import 'package:mahfaza/src/features/sync/data/drift_outbox_queue.dart';
import 'package:mahfaza/src/features/sync/domain/ledger_failure.dart';
import 'package:mahfaza/src/features/wallet/domain/ledger_entry.dart';
import 'package:mahfaza/src/features/wallet/domain/ledger_repository.dart';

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

  group('upsertRemote', () {
    Future<LedgerEntry> pendingEntry(String accountId) async {
      return (await ledger.record(
        accountId: accountId,
        kind: LedgerKind.transferOut,
        amountMinor: 15000,
        counterparty: 'Mona',
      )).valueOrNull!;
    }

    LedgerEntry remoteCopy(
      LedgerEntry local, {
      int? amountMinor,
      String? counterparty,
    }) {
      return LedgerEntry(
        id: 'remote-${local.id}',
        accountId: local.accountId,
        kind: local.kind,
        amount: Money(
          amountMinor ?? local.amount.minorAmount,
          local.amount.currency,
        ),
        status: SyncStatus.synced,
        idempotencyKey: local.idempotencyKey,
        createdAt: local.createdAt,
        updatedAt: local.createdAt,
        counterparty: counterparty ?? local.counterparty,
      );
    }

    test(
      'an entry it already holds with the same content is reconciled',
      () async {
        final accountId = await createAccount();
        final local = await pendingEntry(accountId);

        final result = await ledger.upsertRemote([remoteCopy(local)]);

        final upsert = result.valueOrNull!;
        expect(upsert.inserted, 0);
        expect(upsert.reconciled, 1);
        expect(upsert.diverged, 0);
        final entries = await ledger.watchEntries(accountId).first;
        expect(entries.single.status, SyncStatus.synced);
        expect(entries.single.failureReason, isNull);
        expect(await db.select(db.outboxOperations).get(), isEmpty);
      },
    );

    test(
      'a differing amount fails the entry and names the difference',
      () async {
        final accountId = await createAccount();
        final local = await pendingEntry(accountId);

        final result = await ledger.upsertRemote([
          remoteCopy(local, amountMinor: 99000),
        ]);

        final upsert = result.valueOrNull!;
        expect(upsert.reconciled, 0);
        expect(upsert.diverged, 1);
        final entries = await ledger.watchEntries(accountId).first;
        expect(entries, hasLength(1));
        expect(entries.single.status, SyncStatus.failed);
        // The reason carries both amounts as numbers, so the screen can say
        // it in the citizen's language instead of showing a stored sentence.
        final failure = entries.single.failure;
        expect(failure, isA<StoredDifferently>());
        expect((failure! as StoredDifferently).localAmount.minorAmount, 15000);
        expect((failure as StoredDifferently).remoteAmount.minorAmount, 99000);
        // The local row keeps its own content and the resend is dropped.
        expect(entries.single.amount.minorAmount, 15000);
        expect(await db.select(db.outboxOperations).get(), isEmpty);
      },
    );

    test('a differing counterparty is a difference too', () async {
      final accountId = await createAccount();
      final local = await pendingEntry(accountId);

      final result = await ledger.upsertRemote([
        remoteCopy(local, counterparty: 'Hassan'),
      ]);

      expect(result.valueOrNull?.diverged, 1);
      final entries = await ledger.watchEntries(accountId).first;
      expect(entries.single.status, SyncStatus.failed);
      // Not a money difference, so it stays a field list rather than the
      // two-amount form.
      expect(entries.single.failure, isA<BackendRejection>());
      expect(entries.single.failureReason, contains('Hassan'));
      expect(entries.single.counterparty, 'Mona');
    });
  });

  test('a disagreement with the backend cannot be retried', () async {
    final accountId = await createAccount();
    final local = (await ledger.record(
      accountId: accountId,
      kind: LedgerKind.transferOut,
      amountMinor: 15000,
      counterparty: 'Mona',
    )).valueOrNull!;
    await ledger.upsertRemote([
      LedgerEntry(
        id: 'remote-diverged',
        accountId: accountId,
        kind: LedgerKind.transferOut,
        amount: Money(99000, local.amount.currency),
        status: SyncStatus.synced,
        idempotencyKey: local.idempotencyKey,
        createdAt: local.createdAt,
        updatedAt: local.createdAt,
        counterparty: 'Mona',
      ),
    ]);
    final diverged = (await ledger.watchEntries(accountId).first).single;
    expect(diverged.status, SyncStatus.failed);

    final result = await ledger.retryFailed(diverged.idempotencyKey);

    // A resend is an idempotent replay of the key the backend already
    // stored, so it cannot change the amount the backend holds.
    expect(result.failureOrNull, isA<ValidationFailure>());
    final entries = await ledger.watchEntries(accountId).first;
    expect(entries.single.status, SyncStatus.failed);
    expect(await db.select(db.outboxOperations).get(), isEmpty);
  });

  group('acceptRemoteAmount', () {
    Future<String> divergedEntry(String accountId) async {
      final local = (await ledger.record(
        accountId: accountId,
        kind: LedgerKind.transferOut,
        amountMinor: 15000,
        counterparty: 'Mona',
      )).valueOrNull!;
      await ledger.upsertRemote([
        LedgerEntry(
          id: 'remote-diverged',
          accountId: accountId,
          kind: LedgerKind.transferOut,
          amount: Money(99000, local.amount.currency),
          status: SyncStatus.synced,
          idempotencyKey: local.idempotencyKey,
          createdAt: local.createdAt,
          updatedAt: local.createdAt,
          counterparty: 'Mona',
        ),
      ]);
      return local.idempotencyKey;
    }

    Future<String?> metadataValue(String key) async {
      final row = await (db.select(
        db.syncMetadata,
      )..where((row) => row.key.equals(key))).getSingleOrNull();
      return row?.value;
    }

    test('takes the backend amount and settles the entry', () async {
      final accountId = await createAccount();
      final key = await divergedEntry(accountId);

      final result = await ledger.acceptRemoteAmount(key);

      expect(result.isOk, isTrue);
      final entry = (await ledger.watchEntries(accountId).first).single;
      expect(entry.amount.minorAmount, 99000);
      expect(entry.status, SyncStatus.synced);
      expect(entry.failureReason, isNull);
      expect(await db.select(db.outboxOperations).get(), isEmpty);
      // What it replaced stays readable: a money value that changed has to be
      // traceable afterwards.
      final stored = await metadataValue(LedgerRepository.acceptedKey(key));
      expect(stored, isNotNull);
      expect(stored, contains('"replacedMinor":15000'));
      expect(stored, contains('"acceptedMinor":99000'));
    });

    test('a rejected entry cannot be accepted', () async {
      final accountId = await createAccount();
      final local = (await ledger.record(
        accountId: accountId,
        kind: LedgerKind.topUp,
        amountMinor: 5000,
      )).valueOrNull!;
      await ledger.markFailed(local.idempotencyKey, 'insufficient funds');

      final result = await ledger.acceptRemoteAmount(local.idempotencyKey);

      expect(result.failureOrNull, isA<ValidationFailure>());
      final entry = (await ledger.watchEntries(accountId).first).single;
      expect(entry.status, SyncStatus.failed);
      expect(entry.amount.minorAmount, 5000);
    });
  });

  group('watchMonthFlow', () {
    test(
      'separates money in from money out and skips failed entries',
      () async {
        final accountId = await createAccount();
        await ledger.record(
          accountId: accountId,
          kind: LedgerKind.topUp,
          amountMinor: 20000,
        );
        await ledger.record(
          accountId: accountId,
          kind: LedgerKind.transferOut,
          amountMinor: 5000,
        );
        final rejected = await ledger.record(
          accountId: accountId,
          kind: LedgerKind.transferOut,
          amountMinor: 9000,
        );
        await ledger.markFailed(
          rejected.valueOrNull!.idempotencyKey,
          'insufficient funds',
        );

        final now = DateTime.now();
        final flow = await ledger
            .watchMonthFlow(accountId, DateTime(now.year, now.month))
            .first;

        expect(flow.moneyIn.minorAmount, 20000);
        // The rejected transfer never happened, so it is in neither total.
        expect(flow.moneyOut.minorAmount, 5000);
        expect(flow.isEmpty, isFalse);
      },
    );

    test('a month with no entries is empty', () async {
      final accountId = await createAccount();

      final flow = await ledger
          .watchMonthFlow(accountId, DateTime(2026, 11))
          .first;

      expect(flow.isEmpty, isTrue);
      expect(flow.month, DateTime(2026, 11));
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
