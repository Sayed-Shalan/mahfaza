import 'dart:convert';

import 'package:drift/drift.dart';

import '../../wallet/data/app_database.dart';
import '../domain/sync_engine.dart';
import '../domain/sync_operation.dart';

/// Outbox backed by the drift database. The queue is the single source of
/// truth for "what has not reached the backend yet"; entries and their
/// operations are written together in one transaction by the ledger
/// repository.
class DriftOutboxQueue implements OutboxQueue {
  DriftOutboxQueue(this._db);

  final AppDatabase _db;

  static const _lastSyncKey = 'lastSyncAt';

  @override
  Future<List<SyncOperation>> pending() async {
    final rows = await (_db.select(
      _db.outboxOperations,
    )..orderBy([(row) => OrderingTerm.asc(row.createdAt)])).get();
    return rows
        .map(
          (row) => SyncOperation(
            id: row.id,
            idempotencyKey: row.idempotencyKey,
            operationType: row.operationType,
            payload: (jsonDecode(row.payloadJson) as Map<String, dynamic>),
            attempts: row.attempts,
            createdAt: row.createdAt,
          ),
        )
        .toList();
  }

  @override
  Future<void> recordFailure(String operationId, String error) async {
    await (_db.update(
      _db.outboxOperations,
    )..where((row) => row.id.equals(operationId))).write(
      OutboxOperationsCompanion.custom(
        attempts: const CustomExpression<int>('attempts + 1'),
        lastError: Variable(error),
      ),
    );
  }

  @override
  Future<void> remove(String operationId) async {
    await (_db.delete(
      _db.outboxOperations,
    )..where((row) => row.id.equals(operationId))).go();
  }

  @override
  Future<DateTime?> lastSync() async {
    final row = await (_db.select(
      _db.syncMetadata,
    )..where((row) => row.key.equals(_lastSyncKey))).getSingleOrNull();
    if (row == null) return null;
    return DateTime.tryParse(row.value)?.toLocal();
  }

  @override
  Future<void> recordLastSync(DateTime at) async {
    await _db
        .into(_db.syncMetadata)
        .insertOnConflictUpdate(
          SyncMetadataCompanion(
            key: const Value(_lastSyncKey),
            value: Value(at.toIso8601String()),
          ),
        );
  }
}
