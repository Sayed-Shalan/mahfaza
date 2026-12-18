import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mahfaza/src/features/wallet/data/app_database.dart';
import 'package:sqlite3/sqlite3.dart';

import '../../../../sqlite_test_setup.dart';

/// A version 1 database, written out by hand exactly as schema v1 created it.
/// The migration has to cope with real rows, not with an empty file.
Database _versionOneDatabase() {
  final raw = sqlite3.openInMemory()
    ..execute('''
    CREATE TABLE wallet_accounts (
      id TEXT NOT NULL,
      owner_name TEXT NOT NULL,
      currency_code TEXT NOT NULL,
      created_at TEXT NOT NULL,
      PRIMARY KEY (id)
    );
  ''')
    ..execute('''
    CREATE TABLE ledger_entries (
      id TEXT NOT NULL,
      account_id TEXT NOT NULL REFERENCES wallet_accounts (id),
      kind TEXT NOT NULL,
      amount_minor INTEGER NOT NULL,
      currency_code TEXT NOT NULL,
      status TEXT NOT NULL,
      idempotency_key TEXT NOT NULL UNIQUE,
      counterparty TEXT,
      note TEXT,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      PRIMARY KEY (id)
    );
  ''')
    ..execute('''
    CREATE TABLE outbox_operations (
      id TEXT NOT NULL,
      idempotency_key TEXT NOT NULL UNIQUE,
      operation_type TEXT NOT NULL,
      payload_json TEXT NOT NULL,
      attempts INTEGER NOT NULL DEFAULT 0,
      last_error TEXT,
      created_at TEXT NOT NULL,
      PRIMARY KEY (id)
    );
  ''')
    ..execute('''
    CREATE TABLE sync_metadata (
      key TEXT NOT NULL,
      value TEXT NOT NULL,
      PRIMARY KEY (key)
    );
  ''')
    ..execute('PRAGMA user_version = 1;');
  return raw;
}

void main() {
  setUp(overrideSqliteForHostTests);

  test('upgrading a v1 database backfills the profile version columns', () async {
    final raw = _versionOneDatabase();
    final createdAt = DateTime.utc(2026, 11, 1, 9);
    raw.execute(
      'INSERT INTO wallet_accounts (id, owner_name, currency_code, created_at) '
      'VALUES (?, ?, ?, ?)',
      ['account-1', 'Sayed', 'EGP', createdAt.toIso8601String()],
    );

    final db = AppDatabase(NativeDatabase.opened(raw));
    addTearDown(db.close);

    final row = await db.select(db.walletAccounts).getSingle();
    expect(row.ownerName, 'Sayed');
    expect(row.updatedAt, createdAt);
    expect(row.revision, 1);

    // The table added in v2 exists and takes rows.
    await db
        .into(db.syncConflicts)
        .insert(
          SyncConflictsCompanion.insert(
            id: 'conflict-1',
            accountId: 'account-1',
            recordType: 'profile',
            winnerJson: '{}',
            loserJson: '{}',
            resolvedAt: createdAt,
          ),
        );
    expect(await db.select(db.syncConflicts).get(), hasLength(1));

    // The failure reason column arrived in v3 and starts empty for old rows.
    await db
        .into(db.ledgerEntries)
        .insert(
          LedgerEntriesCompanion.insert(
            id: 'entry-1',
            accountId: 'account-1',
            kind: 'topUp',
            amountMinor: 100,
            currencyCode: 'EGP',
            status: 'failed',
            idempotencyKey: 'key-1',
            createdAt: createdAt,
            updatedAt: createdAt,
            failureReason: const Value('server rejected'),
          ),
        );
    final entry = await db.select(db.ledgerEntries).getSingle();
    expect(entry.failureReason, 'server rejected');
  });

  test('a fresh database starts at schema version 3', () async {
    final db = AppDatabase.forTesting();
    addTearDown(db.close);
    expect(db.schemaVersion, 3);
    await db
        .into(db.walletAccounts)
        .insert(
          WalletAccountsCompanion.insert(
            id: 'account-2',
            ownerName: 'Sayed',
            currencyCode: 'EGP',
            createdAt: DateTime.utc(2026, 12, 11),
          ),
        );
    final row = await db.select(db.walletAccounts).getSingle();
    expect(row.ownerName, 'Sayed');
  });
}
