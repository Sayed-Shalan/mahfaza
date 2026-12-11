import 'package:drift/drift.dart';

import '../../wallet/data/app_database.dart';
import '../domain/sync_metadata_store.dart';

class DriftSyncMetadataStore implements SyncMetadataStore {
  DriftSyncMetadataStore(this._db);

  final AppDatabase _db;

  @override
  Future<String?> read(String key) async {
    final row = await (_db.select(
      _db.syncMetadata,
    )..where((row) => row.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  @override
  Future<void> write(String key, String value) async {
    await _db
        .into(_db.syncMetadata)
        .insertOnConflictUpdate(
          SyncMetadataCompanion(key: Value(key), value: Value(value)),
        );
  }
}
