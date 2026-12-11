import 'profile_conflict.dart';

/// Where resolved conflicts are kept until the owner has seen them.
abstract interface class ConflictRepository {
  Future<void> record(ProfileConflict conflict);

  /// Unacknowledged conflicts, newest first.
  Stream<List<ProfileConflict>> watchUnacknowledged();

  Future<void> acknowledge(String conflictId);
}
