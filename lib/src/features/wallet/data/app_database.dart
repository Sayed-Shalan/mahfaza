import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    WalletAccounts,
    LedgerEntries,
    OutboxOperations,
    SyncMetadata,
    SyncConflicts,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  /// In-memory database for tests: no file, no encryption, same schema.
  AppDatabase.forTesting() : super(NativeDatabase.memory());

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onCreate: (migrator) => migrator.createAll(),
      onUpgrade: (migrator, from, to) async {
        if (from < 2) {
          // Profile versioning plus the table that records resolved
          // conflicts. Existing rows become revision 1, written when the
          // account was created, so a v1 database and a fresh v2 database
          // agree on what "the last agreed version" means.
          await migrator.addColumn(walletAccounts, walletAccounts.updatedAt);
          await migrator.addColumn(walletAccounts, walletAccounts.revision);
          await customStatement(
            'UPDATE wallet_accounts SET updated_at = created_at, revision = 1',
          );
          await migrator.createTable(syncConflicts);
        }
        if (from < 3) {
          // The rejection reason now outlives the outbox row that carried it.
          await migrator.addColumn(ledgerEntries, ledgerEntries.failureReason);
        }
      },
      // Every schema bump adds a step above and a migration test under
      // test/src/features/wallet/data.
    );
  }

  /// Production database: a SQLCipher-encrypted file in the app documents
  /// directory. [encryptionKey] is a 64-character hex string from
  /// `DatabaseKeyManager`; it never appears in logs or error messages.
  static QueryExecutor openEncrypted(String encryptionKey) {
    return LazyDatabase(() async {
      final directory = await getApplicationDocumentsDirectory();
      final file = File(p.join(directory.path, 'mahfaza.sqlite'));
      return NativeDatabase.createInBackground(
        file,
        setup: (rawDb) {
          // The key is hex-only by construction, so interpolation is safe.
          rawDb.execute("PRAGMA key = '$encryptionKey'");
        },
      );
    });
  }
}
