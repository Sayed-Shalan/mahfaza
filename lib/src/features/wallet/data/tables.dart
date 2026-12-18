import 'package:drift/drift.dart';

/// Wallet accounts. One row per account; the demo uses a single row.
@DataClassName('WalletAccountRow')
class WalletAccounts extends Table {
  TextColumn get id => text()();
  TextColumn get ownerName => text()();
  TextColumn get currencyCode => text()();
  DateTimeColumn get createdAt => dateTime()();

  /// When the profile fields were last written, in UTC. Nullable in SQL only
  /// so the schema v2 migration can add it to existing rows with a plain
  /// ALTER; the repository always writes it, and the mapper falls back to
  /// [createdAt] for a row that predates it.
  DateTimeColumn get updatedAt => dateTime().nullable()();

  /// Writes this device has made to the profile. Breaks ties between two
  /// devices that wrote at the same instant.
  IntColumn get revision => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Append-only ledger. Rows are never updated in content, only their
/// [LedgerEntries.status] moves as sync progresses.
@DataClassName('LedgerEntryRow')
class LedgerEntries extends Table {
  TextColumn get id => text()();
  TextColumn get accountId => text().references(WalletAccounts, #id)();
  TextColumn get kind => text()();
  IntColumn get amountMinor => integer()();
  TextColumn get currencyCode => text()();
  TextColumn get status => text()();

  /// Why the backend rejected this entry, when it did. Kept on the entry
  /// because the outbox row that carried it is deleted when the entry is
  /// declared poison, and "failed" with no reason tells the owner nothing.
  TextColumn get failureReason => text().nullable()();

  TextColumn get idempotencyKey => text().unique()();
  TextColumn get counterparty => text().nullable()();
  TextColumn get note => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Operations waiting to reach the backend, in creation order.
@DataClassName('OutboxOperationRow')
class OutboxOperations extends Table {
  TextColumn get id => text()();
  TextColumn get idempotencyKey => text().unique()();
  TextColumn get operationType => text()();
  TextColumn get payloadJson => text()();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  TextColumn get lastError => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Mutable-record conflicts that have been resolved, kept until the owner
/// dismisses them. The losing value is stored in full so nothing is lost
/// silently.
@DataClassName('SyncConflictRow')
class SyncConflicts extends Table {
  TextColumn get id => text()();
  TextColumn get accountId => text()();
  TextColumn get recordType => text()();
  TextColumn get winnerJson => text()();
  TextColumn get loserJson => text()();
  DateTimeColumn get resolvedAt => dateTime()();
  DateTimeColumn get acknowledgedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Small key-value table for sync state: pull cursor, last sync time.
@DataClassName('SyncMetadataRow')
class SyncMetadata extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}
