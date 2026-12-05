import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../wallet/data/providers.dart';
import '../domain/sync_engine.dart';
import '../domain/sync_gateway.dart';
import 'drift_outbox_queue.dart';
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
  );
});
