import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/domain/failure.dart';
import '../../../core/domain/result.dart';
import '../domain/ledger_entry.dart';
import '../domain/ledger_repository.dart';
import 'app_database.dart';
import 'mappers.dart';

class DriftLedgerRepository implements LedgerRepository {
  DriftLedgerRepository(this._db);

  final AppDatabase _db;
  static const _uuid = Uuid();

  @override
  Future<Result<LedgerEntry>> record({
    required String accountId,
    required LedgerKind kind,
    required int amountMinor,
    String? counterparty,
    String? note,
  }) async {
    if (amountMinor <= 0) {
      return const Result.err(ValidationFailure('Amount must be positive'));
    }
    final account = await (_db.select(
      _db.walletAccounts,
    )..where((row) => row.id.equals(accountId))).getSingleOrNull();
    if (account == null) {
      return const Result.err(ValidationFailure('Unknown account'));
    }
    final now = DateTime.now().toUtc();
    final entryId = _uuid.v4();
    final idempotencyKey = _uuid.v4();
    try {
      late LedgerEntryRow inserted;
      await _db.transaction(() async {
        await _db
            .into(_db.ledgerEntries)
            .insert(
              LedgerEntriesCompanion.insert(
                id: entryId,
                accountId: accountId,
                kind: kind.name,
                amountMinor: amountMinor,
                currencyCode: account.currencyCode,
                status: SyncStatus.pending.name,
                idempotencyKey: idempotencyKey,
                counterparty: Value(counterparty),
                note: Value(note),
                createdAt: now,
                updatedAt: now,
              ),
            );
        await _db
            .into(_db.outboxOperations)
            .insert(
              OutboxOperationsCompanion.insert(
                id: _uuid.v4(),
                idempotencyKey: idempotencyKey,
                operationType: 'recordLedgerEntry',
                payloadJson: jsonEncode({
                  'entryId': entryId,
                  'accountId': accountId,
                  'kind': kind.name,
                  'amountMinor': amountMinor,
                  'currencyCode': account.currencyCode,
                  if (counterparty != null) 'counterparty': counterparty,
                  if (note != null) 'note': note,
                }),
                createdAt: now,
              ),
            );
        inserted = await (_db.select(
          _db.ledgerEntries,
        )..where((row) => row.id.equals(entryId))).getSingle();
      });
      return Result.ok(inserted.toDomain());
    } on Exception catch (error) {
      return Result.err(StorageFailure(error.toString()));
    }
  }

  @override
  Stream<List<LedgerEntry>> watchEntries(String accountId, {int limit = 50}) {
    final query = _db.select(_db.ledgerEntries)
      ..where((row) => row.accountId.equals(accountId))
      ..orderBy([(row) => OrderingTerm.desc(row.createdAt)])
      ..limit(limit);
    return query.watch().map(
      (rows) => rows.map((row) => row.toDomain()).toList(),
    );
  }

  @override
  Future<Result<void>> markSynced(String idempotencyKey) {
    return _setStatus(idempotencyKey, SyncStatus.synced);
  }

  @override
  Future<Result<void>> markFailed(String idempotencyKey, String reason) {
    return _setStatus(idempotencyKey, SyncStatus.failed);
  }

  Future<Result<void>> _setStatus(String key, SyncStatus status) async {
    try {
      final updated =
          await (_db.update(
            _db.ledgerEntries,
          )..where((row) => row.idempotencyKey.equals(key))).write(
            LedgerEntriesCompanion(
              status: Value(status.name),
              updatedAt: Value(DateTime.now().toUtc()),
            ),
          );
      if (updated == 0) {
        return const Result.err(
          StorageFailure('No ledger entry for idempotency key'),
        );
      }
      return const Result.ok(null);
    } on Exception catch (error) {
      return Result.err(StorageFailure(error.toString()));
    }
  }
}
