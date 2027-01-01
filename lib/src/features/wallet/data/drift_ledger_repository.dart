import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/domain/failure.dart';
import '../../../core/domain/result.dart';
import '../../../core/domain/currency.dart';
import '../../../core/domain/money.dart';
import '../../sync/domain/ledger_failure.dart';
import '../domain/ledger_entry.dart';
import '../domain/ledger_repository.dart';
import '../domain/month_flow.dart';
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
  Stream<MonthFlow> watchMonthFlow(String accountId, DateTime month) {
    // The month is a local-calendar idea and the entries are stored in UTC, so
    // the boundaries are built locally and converted, not the other way round.
    final start = DateTime(month.year, month.month).toUtc();
    final end = DateTime(month.year, month.month + 1).toUtc();
    final query = _db.select(_db.ledgerEntries)
      ..where(
        (row) =>
            row.accountId.equals(accountId) &
            row.createdAt.isBiggerOrEqualValue(start) &
            row.createdAt.isSmallerThanValue(end),
      );
    return query.watch().map((rows) {
      final currency = rows.isEmpty
          ? Currency.egp
          : Currency.fromCode(rows.first.currencyCode);
      var moneyIn = 0;
      var moneyOut = 0;
      for (final row in rows) {
        if (row.status == SyncStatus.failed.name) continue;
        if (row.kind == LedgerKind.transferOut.name) {
          moneyOut += row.amountMinor;
        } else {
          moneyIn += row.amountMinor;
        }
      }
      return MonthFlow(
        month: DateTime(month.year, month.month),
        moneyIn: Money(moneyIn, currency),
        moneyOut: Money(moneyOut, currency),
      );
    });
  }

  @override
  Future<Result<RemoteUpsert>> upsertRemote(List<LedgerEntry> entries) async {
    if (entries.isEmpty) {
      return const Result.ok(RemoteUpsert(inserted: 0, reconciled: 0));
    }
    try {
      var inserted = 0;
      var reconciled = 0;
      var diverged = 0;
      await _db.transaction(() async {
        for (final entry in entries) {
          // insertOrIgnore covers both conflict paths: the same entry id, and
          // the same idempotency key (a write of ours the backend accepted
          // before we marked it synced). Either way the row already exists and
          // the backend's copy must not overwrite what is on screen.
          // Checked rather than inferred from the insert: an ignored insert
          // still reports a row id, so counting its return value would count
          // duplicates as new.
          final existing =
              await (_db.select(_db.ledgerEntries)
                    ..where(
                      (row) =>
                          row.id.equals(entry.id) |
                          row.idempotencyKey.equals(entry.idempotencyKey),
                    )
                    ..limit(1))
                  .getSingleOrNull();
          if (existing != null) {
            // The backend holds this write, so our copy is no longer pending:
            // it landed while this device was offline. The local row keeps its
            // own content, and the outbox row that would re-send it is dropped
            // because there is nothing left to send.
            if (existing.status != SyncStatus.synced.name) {
              final difference = _describeDifference(existing, entry);
              await (_db.update(
                _db.ledgerEntries,
              )..where((row) => row.id.equals(existing.id))).write(
                LedgerEntriesCompanion(
                  // Same entry on both sides: the write simply landed.
                  // Different content: the backend stored something else under
                  // our key, so the entry is failed with the difference named
                  // instead of being reported as landed. Resending would be an
                  // idempotent replay and would not change the stored copy.
                  status: Value(
                    difference == null
                        ? SyncStatus.synced.name
                        : SyncStatus.failed.name,
                  ),
                  updatedAt: Value(DateTime.now().toUtc()),
                  failureReason: Value(
                    difference == null
                        ? null
                        : _failureFor(existing, entry, difference),
                  ),
                ),
              );
              await (_db.delete(_db.outboxOperations)..where(
                    (row) => row.idempotencyKey.equals(existing.idempotencyKey),
                  ))
                  .go();
              if (difference == null) {
                reconciled++;
              } else {
                diverged++;
              }
            }
            continue;
          }
          await _db
              .into(_db.ledgerEntries)
              .insert(
                LedgerEntriesCompanion.insert(
                  id: entry.id,
                  accountId: entry.accountId,
                  kind: entry.kind.name,
                  amountMinor: entry.amount.minorAmount,
                  currencyCode: entry.amount.currency.code,
                  status: SyncStatus.synced.name,
                  idempotencyKey: entry.idempotencyKey,
                  counterparty: Value(entry.counterparty),
                  note: Value(entry.note),
                  createdAt: entry.createdAt,
                  updatedAt: entry.updatedAt,
                ),
                // Belt and braces: a concurrent pull can still race the check.
                mode: InsertMode.insertOrIgnore,
              );
          inserted++;
        }
      });
      return Result.ok(
        RemoteUpsert(
          inserted: inserted,
          reconciled: reconciled,
          diverged: diverged,
        ),
      );
    } on Exception catch (error) {
      return Result.err(StorageFailure(error.toString()));
    }
  }

  /// The reason to store for a disagreement.
  ///
  /// A different amount is stored as the two amounts, so the screen can say it
  /// in the citizen's language; any other difference keeps the field list,
  /// which is a diagnostic for whoever reads the log.
  static String _failureFor(
    LedgerEntryRow row,
    LedgerEntry remote,
    String difference,
  ) {
    final local = Money(row.amountMinor, Currency.fromCode(row.currencyCode));
    if (row.amountMinor != remote.amount.minorAmount ||
        row.currencyCode != remote.amount.currency.code) {
      return StoredDifferently(
        localAmount: local,
        remoteAmount: remote.amount,
      ).toStorage();
    }
    return 'The backend holds a different version of this entry: $difference';
  }

  /// Where the stored row and the backend's copy disagree, or null when they
  /// hold the same entry.
  ///
  /// Status and the timestamps are deliberately not compared: a local row is
  /// pending and the backend's copy is by definition settled, and the times
  /// differ by whenever each side wrote them. What matters is the money and
  /// what it is for.
  static String? _describeDifference(LedgerEntryRow row, LedgerEntry remote) {
    final differences = <String>[
      if (row.kind != remote.kind.name)
        'kind ${row.kind} vs ${remote.kind.name}',
      if (row.amountMinor != remote.amount.minorAmount ||
          row.currencyCode != remote.amount.currency.code)
        'amount ${row.amountMinor} ${row.currencyCode} vs '
            '${remote.amount.minorAmount} ${remote.amount.currency.code}',
      if (row.counterparty != remote.counterparty)
        'counterparty ${row.counterparty ?? 'none'} vs '
            '${remote.counterparty ?? 'none'}',
      if (row.note != remote.note)
        'note ${row.note ?? 'none'} vs ${remote.note ?? 'none'}',
    ];
    return differences.isEmpty ? null : differences.join(', ');
  }

  /// Where the replaced amount of an accepted entry is kept.
  static String acceptedKey(String idempotencyKey) =>
      'acceptedDivergence:$idempotencyKey';

  @override
  Future<Result<void>> acceptRemoteAmount(String idempotencyKey) async {
    try {
      final entry =
          await (_db.select(_db.ledgerEntries)
                ..where((row) => row.idempotencyKey.equals(idempotencyKey)))
              .getSingleOrNull();
      if (entry == null) {
        return const Result.err(StorageFailure('No ledger entry to accept'));
      }
      final failure = entry.failureReason == null
          ? null
          : LedgerFailure.parse(entry.failureReason!);
      if (failure is! StoredDifferently) {
        return const Result.err(
          ValidationFailure(
            'Only a disagreement with the backend can be accepted',
          ),
        );
      }
      final now = DateTime.now().toUtc();
      await _db.transaction(() async {
        await (_db.update(
          _db.ledgerEntries,
        )..where((row) => row.id.equals(entry.id))).write(
          LedgerEntriesCompanion(
            amountMinor: Value(failure.remoteAmount.minorAmount),
            currencyCode: Value(failure.remoteAmount.currency.code),
            status: Value(SyncStatus.synced.name),
            updatedAt: Value(now),
            failureReason: const Value(null),
          ),
        );
        // The row now matches the backend, so nothing is left to send.
        await (_db.delete(
          _db.outboxOperations,
        )..where((row) => row.idempotencyKey.equals(idempotencyKey))).go();
        await _db
            .into(_db.syncMetadata)
            .insertOnConflictUpdate(
              SyncMetadataCompanion(
                key: Value(acceptedKey(idempotencyKey)),
                value: Value(
                  jsonEncode({
                    'replacedMinor': entry.amountMinor,
                    'replacedCurrency': entry.currencyCode,
                    'acceptedMinor': failure.remoteAmount.minorAmount,
                    'currency': failure.remoteAmount.currency.code,
                    'acceptedAt': now.toIso8601String(),
                  }),
                ),
              ),
            );
      });
      return const Result.ok(null);
    } on Exception catch (error) {
      return Result.err(StorageFailure(error.toString()));
    }
  }

  @override
  Future<Result<void>> retryFailed(String idempotencyKey) async {
    try {
      final entry =
          await (_db.select(_db.ledgerEntries)
                ..where((row) => row.idempotencyKey.equals(idempotencyKey)))
              .getSingleOrNull();
      if (entry == null) {
        return const Result.err(StorageFailure('No ledger entry to retry'));
      }
      if (entry.status != SyncStatus.failed.name) {
        return const Result.err(
          ValidationFailure('Only a failed entry can be retried'),
        );
      }
      // A disagreement with the backend is not a failed request: the write is
      // there, under a different amount. Resending it is an idempotent replay
      // (ADR 0003), so the queue would drain, the next pull would find the same
      // difference, and the owner would be back where they started. Retrying
      // is a dead end, and offering it is worse than saying nothing.
      if (entry.failureReason != null &&
          LedgerFailure.parse(entry.failureReason!) is StoredDifferently) {
        return const Result.err(
          ValidationFailure(
            'The backend holds a different amount for this entry; '
            'retrying cannot change that',
          ),
        );
      }
      final now = DateTime.now().toUtc();
      await _db.transaction(() async {
        await (_db.update(
          _db.ledgerEntries,
        )..where((row) => row.id.equals(entry.id))).write(
          LedgerEntriesCompanion(
            status: Value(SyncStatus.pending.name),
            updatedAt: Value(now),
            failureReason: const Value(null),
          ),
        );
        final queued =
            await (_db.select(_db.outboxOperations)
                  ..where((row) => row.idempotencyKey.equals(idempotencyKey)))
                .getSingleOrNull();
        if (queued == null) {
          await _db
              .into(_db.outboxOperations)
              .insert(
                OutboxOperationsCompanion.insert(
                  id: _uuid.v4(),
                  idempotencyKey: idempotencyKey,
                  operationType: 'recordLedgerEntry',
                  payloadJson: jsonEncode({
                    'entryId': entry.id,
                    'accountId': entry.accountId,
                    'kind': entry.kind,
                    'amountMinor': entry.amountMinor,
                    'currencyCode': entry.currencyCode,
                    if (entry.counterparty != null)
                      'counterparty': entry.counterparty,
                    if (entry.note != null) 'note': entry.note,
                  }),
                  createdAt: now,
                ),
              );
        }
      });
      return const Result.ok(null);
    } on Exception catch (error) {
      return Result.err(StorageFailure(error.toString()));
    }
  }

  @override
  Future<Result<void>> markSynced(String idempotencyKey) {
    return _setStatus(idempotencyKey, SyncStatus.synced);
  }

  @override
  Future<Result<void>> markFailed(String idempotencyKey, String reason) {
    return _setStatus(idempotencyKey, SyncStatus.failed, reason: reason);
  }

  Future<Result<void>> _setStatus(
    String key,
    SyncStatus status, {
    String? reason,
  }) async {
    try {
      final updated =
          await (_db.update(
            _db.ledgerEntries,
          )..where((row) => row.idempotencyKey.equals(key))).write(
            LedgerEntriesCompanion(
              status: Value(status.name),
              updatedAt: Value(DateTime.now().toUtc()),
              // A retry that succeeds clears the old reason; a failure records
              // the new one.
              failureReason: Value(status == SyncStatus.failed ? reason : null),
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
