import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [WalletAccounts, LedgerEntries, OutboxOperations, SyncMetadata],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  /// In-memory database for tests: no file, no encryption, same schema.
  AppDatabase.forTesting() : super(NativeDatabase.memory());

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onCreate: (migrator) => migrator.createAll(),
      // No migrations yet. Every schema bump adds a step here and a
      // migration test under test/src/features/wallet/data.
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
