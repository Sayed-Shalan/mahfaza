import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mahfaza/src/core/domain/currency.dart';
import 'package:mahfaza/src/core/domain/money.dart';
import 'package:mahfaza/src/features/sync/data/drift_outbox_queue.dart';
import 'package:mahfaza/src/features/sync/data/drift_sync_metadata_store.dart';
import 'package:mahfaza/src/features/sync/data/fake_profile_gateway.dart';
import 'package:mahfaza/src/features/sync/data/fake_sync_gateway.dart';
import 'package:mahfaza/src/features/sync/data/providers.dart';
import 'package:mahfaza/src/features/sync/domain/sync_engine.dart';
import 'package:mahfaza/src/features/sync/presentation/sync_controller.dart';
import 'package:mahfaza/src/features/wallet/data/app_database.dart';
import 'package:mahfaza/src/features/wallet/data/drift_ledger_repository.dart';
import 'package:mahfaza/src/features/wallet/data/drift_wallet_repository.dart';
import 'package:mahfaza/src/features/wallet/data/providers.dart';
import 'package:mahfaza/src/features/wallet/domain/ledger_entry.dart';

import '../../../sqlite_test_setup.dart';

void main() {
  late AppDatabase db;
  late DriftWalletRepository wallets;
  late DriftLedgerRepository ledger;
  late FakeSyncGateway gateway;
  late FakeProfileGateway profileGateway;
  late String accountId;
  late ProviderContainer container;

  setUp(() async {
    overrideSqliteForHostTests();
    db = AppDatabase.forTesting();
    wallets = DriftWalletRepository(db);
    ledger = DriftLedgerRepository(db);
    gateway = FakeSyncGateway();
    profileGateway = FakeProfileGateway();
    final account = await wallets.createAccount(
      ownerName: 'Sayed',
      currencyCode: 'EGP',
    );
    accountId = account.valueOrNull!.id;
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        syncGatewayProvider.overrideWithValue(gateway),
        profileGatewayProvider.overrideWithValue(profileGateway),
        syncEngineProvider.overrideWith(
          (ref) => SyncEngine(
            queue: DriftOutboxQueue(db),
            gateway: gateway,
            ledger: ledger,
            metadata: DriftSyncMetadataStore(db),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'one run drains the outbox, pulls, and reconciles the profile',
    () async {
      await ledger.record(
        accountId: accountId,
        kind: LedgerKind.topUp,
        amountMinor: 20000,
      );
      gateway.seedRemote([
        LedgerEntry(
          id: 'remote-1',
          accountId: accountId,
          kind: LedgerKind.transferIn,
          amount: Money(7500, Currency.egp),
          status: SyncStatus.synced,
          idempotencyKey: 'remote-key-1',
          createdAt: DateTime.utc(2026, 12, 16, 7),
          updatedAt: DateTime.utc(2026, 12, 16, 7),
        ),
      ]);

      final run = await container
          .read(syncControllerProvider.notifier)
          .run(accountId);

      expect(run, isNotNull);
      expect(run!.pushed.synced, 1);
      expect(run.pulled.inserted, 1);
      expect(run.failure, isNull);
      expect(run.hadNothingToDo, isFalse);
      // The push landed and the pulled entry arrived.
      expect(await DriftOutboxQueue(db).pending(), isEmpty);
      expect(await ledger.watchEntries(accountId).first, hasLength(2));
      expect((await wallets.watchBalance(accountId).first).minorAmount, 27500);
    },
  );

  test('a pull the backend stored differently is work, not nothing', () async {
    final local = (await ledger.record(
      accountId: accountId,
      kind: LedgerKind.transferOut,
      amountMinor: 15000,
      counterparty: 'Mona',
    )).valueOrNull!;
    // The push has to fail for the entry to still be pending when the pull
    // runs: a push that lands marks it synced first, and a settled entry is
    // never rewritten by a pull.
    gateway = FakeSyncGateway(rejectKeys: {local.idempotencyKey});
    container.dispose();
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        syncGatewayProvider.overrideWithValue(gateway),
        profileGatewayProvider.overrideWithValue(profileGateway),
        syncEngineProvider.overrideWith(
          (ref) => SyncEngine(
            queue: DriftOutboxQueue(db),
            gateway: gateway,
            ledger: ledger,
            metadata: DriftSyncMetadataStore(db),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    gateway.seedRemote([
      LedgerEntry(
        id: 'remote-diverged',
        accountId: accountId,
        kind: LedgerKind.transferOut,
        amount: Money(99000, Currency.egp),
        status: SyncStatus.synced,
        idempotencyKey: local.idempotencyKey,
        createdAt: local.createdAt,
        updatedAt: local.createdAt,
        counterparty: 'Mona',
      ),
    ]);

    final run = await container
        .read(syncControllerProvider.notifier)
        .run(accountId);

    expect(run!.pulled.diverged, 1);
    // Nothing was pushed and nothing new arrived, but the pass has to be
    // reported as having done something: the disagreement is the news.
    expect(run.hadNothingToDo, isFalse);
  });

  test('a second run reports that there was nothing to do', () async {
    await container.read(syncControllerProvider.notifier).run(accountId);

    final run = await container
        .read(syncControllerProvider.notifier)
        .run(accountId);

    expect(run?.hadNothingToDo, isTrue);
  });

  test('a run in flight makes a second call a no-op', () async {
    final controller = container.read(syncControllerProvider.notifier);

    final first = controller.run(accountId);
    final second = await controller.run(accountId);
    final finished = await first;

    expect(second, isNull, reason: 'the second call must not start a pass');
    expect(finished, isNotNull);
  });
}
