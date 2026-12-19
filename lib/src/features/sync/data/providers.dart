import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../wallet/data/providers.dart';
import '../domain/conflict_repository.dart';
import '../domain/profile_conflict.dart';
import '../domain/profile_gateway.dart';
import '../domain/profile_sync_service.dart';
import '../domain/sync_engine.dart';
import '../domain/sync_gateway.dart';
import '../domain/sync_metadata_store.dart';
import 'drift_conflict_repository.dart';
import 'drift_outbox_queue.dart';
import 'drift_sync_metadata_store.dart';
import 'fake_profile_gateway.dart';
import 'fake_sync_gateway.dart';

/// The gateway the engine drains into. The demo uses the simulated
/// backend; a real deployment swaps this one provider for an HTTP
/// implementation and nothing else changes.
final syncGatewayProvider = Provider<SyncGateway>((ref) {
  return FakeSyncGateway();
});

final outboxQueueProvider = Provider<OutboxQueue>((ref) {
  return DriftOutboxQueue(ref.watch(appDatabaseProvider));
});

final syncEngineProvider = Provider<SyncEngine>((ref) {
  return SyncEngine(
    queue: ref.watch(outboxQueueProvider),
    gateway: ref.watch(syncGatewayProvider),
    ledger: ref.watch(ledgerRepositoryProvider),
    metadata: ref.watch(syncMetadataStoreProvider),
  );
});

/// The simulated backend's mutable-record half.
final profileGatewayProvider = Provider<ProfileGateway>((ref) {
  return FakeProfileGateway();
});

final syncMetadataStoreProvider = Provider<SyncMetadataStore>((ref) {
  return DriftSyncMetadataStore(ref.watch(appDatabaseProvider));
});

final conflictRepositoryProvider = Provider<ConflictRepository>((ref) {
  return DriftConflictRepository(ref.watch(appDatabaseProvider));
});

/// Conflicts the owner has not dismissed yet, newest first.
final unacknowledgedConflictsProvider = StreamProvider<List<ProfileConflict>>((
  ref,
) {
  return ref.watch(conflictRepositoryProvider).watchUnacknowledged();
});

final profileSyncServiceProvider = Provider<ProfileSyncService>((ref) {
  return ProfileSyncService(
    wallet: ref.watch(walletRepositoryProvider),
    gateway: ref.watch(profileGatewayProvider),
    metadata: ref.watch(syncMetadataStoreProvider),
    conflicts: ref.watch(conflictRepositoryProvider),
  );
});

/// When the outbox last drained successfully, for the home screen's freshness
/// line. The sync controller invalidates it after each run.
final lastSyncAtProvider = FutureProvider<DateTime?>((ref) {
  return ref.watch(outboxQueueProvider).lastSync();
});
