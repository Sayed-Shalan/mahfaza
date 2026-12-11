import 'dart:convert';

import 'package:drift/drift.dart';

import '../../wallet/data/app_database.dart';
import '../../wallet/domain/account_profile.dart';
import '../domain/conflict_repository.dart';
import '../domain/profile_conflict.dart';

/// Conflicts live in the encrypted database next to the data they describe, so
/// a conflict survives a restart instead of vanishing with the widget that
/// showed it.
class DriftConflictRepository implements ConflictRepository {
  DriftConflictRepository(this._db);

  final AppDatabase _db;

  @override
  Future<void> record(ProfileConflict conflict) async {
    await _db
        .into(_db.syncConflicts)
        .insert(
          SyncConflictsCompanion.insert(
            id: conflict.id,
            accountId: conflict.accountId,
            recordType: 'profile',
            winnerJson: jsonEncode(conflict.winner.toJson()),
            loserJson: jsonEncode(conflict.loser.toJson()),
            resolvedAt: conflict.resolvedAt,
          ),
        );
  }

  @override
  Stream<List<ProfileConflict>> watchUnacknowledged() {
    final query = _db.select(_db.syncConflicts)
      ..where((row) => row.acknowledgedAt.isNull())
      ..orderBy([(row) => OrderingTerm.desc(row.resolvedAt)]);
    return query.watch().map(
      (rows) => rows.map(_toDomain).toList(growable: false),
    );
  }

  @override
  Future<void> acknowledge(String conflictId) async {
    await (_db.update(
      _db.syncConflicts,
    )..where((row) => row.id.equals(conflictId))).write(
      SyncConflictsCompanion(acknowledgedAt: Value(DateTime.now().toUtc())),
    );
  }

  ProfileConflict _toDomain(SyncConflictRow row) {
    return ProfileConflict(
      id: row.id,
      accountId: row.accountId,
      winner: AccountProfile.fromJson(
        jsonDecode(row.winnerJson) as Map<String, Object?>,
      ),
      loser: AccountProfile.fromJson(
        jsonDecode(row.loserJson) as Map<String, Object?>,
      ),
      resolvedAt: row.resolvedAt,
      acknowledgedAt: row.acknowledgedAt,
    );
  }
}
