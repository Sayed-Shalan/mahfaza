import 'dart:convert';

import 'package:uuid/uuid.dart';

import '../../../core/domain/failure.dart';
import '../../../core/domain/result.dart';
import '../../wallet/domain/account_profile.dart';
import '../../wallet/domain/wallet_repository.dart';
import 'conflict_repository.dart';
import 'profile_conflict.dart';
import 'profile_gateway.dart';
import 'profile_reconciliation.dart';
import 'sync_metadata_store.dart';

/// Reconciles the mutable account profile with the server.
///
/// The outbox handles writes that only this device made. A profile is
/// different: another device may have edited it in the meantime, so the pass
/// reads the server's copy first, compares both sides against the last agreed
/// version, and only then writes. A pass that loses a value records what it
/// replaced instead of dropping it.
class ProfileSyncService {
  ProfileSyncService({
    required WalletRepository wallet,
    required ProfileGateway gateway,
    required SyncMetadataStore metadata,
    required ConflictRepository conflicts,
    ProfileConflictResolver resolver = const ProfileConflictResolver(),
    DateTime Function() clock = _utcNow,
  }) : _wallet = wallet,
       _gateway = gateway,
       _metadata = metadata,
       _conflicts = conflicts,
       _resolver = resolver,
       _clock = clock;

  final WalletRepository _wallet;
  final ProfileGateway _gateway;
  final SyncMetadataStore _metadata;
  final ConflictRepository _conflicts;
  final ProfileConflictResolver _resolver;
  final DateTime Function() _clock;

  static const _uuid = Uuid();

  static String baseKey(String accountId) => 'profileBase:$accountId';

  static DateTime _utcNow() => DateTime.now().toUtc();

  Future<Result<ProfileReconciliation>> reconcile() async {
    final account = await _wallet.primaryAccount();
    if (account == null) {
      return const Err(StorageFailure('No wallet account to reconcile'));
    }
    final local = await _wallet.profileOf(account.id);
    if (local == null) {
      return const Err(StorageFailure('Account row has no profile'));
    }

    final fetched = await _gateway.fetchProfile(account.id);
    final AccountProfile? remote;
    switch (fetched) {
      case Ok(:final value):
        remote = value;
      case Err(:final failure):
        return Err(failure);
    }

    if (remote == null) {
      // The server has never seen this account: the local version becomes the
      // server's version, and it is now the base.
      final pushed = await _gateway.saveProfile(local);
      if (pushed.isErr) return Err(pushed.failureOrNull!);
      await _writeBase(local);
      return Ok(
        ProfileReconciliation(
          outcome: ReconciliationOutcome.localPushed,
          winner: local,
        ),
      );
    }

    final reconciliation = _resolver.reconcile(
      local: local,
      remote: remote,
      base: await _readBase(account.id),
    );

    if (reconciliation.remoteChanged) {
      final applied = await _wallet.applyRemoteProfile(reconciliation.winner);
      if (applied.isErr) return Err(applied.failureOrNull!);
    }
    if (reconciliation.needsPush) {
      final pushed = await _gateway.saveProfile(reconciliation.winner);
      if (pushed.isErr) return Err(pushed.failureOrNull!);
    }
    if (reconciliation.isConflict) {
      await _conflicts.record(
        ProfileConflict(
          id: _uuid.v4(),
          accountId: account.id,
          winner: reconciliation.winner,
          loser: reconciliation.loser!,
          resolvedAt: _clock(),
        ),
      );
    }
    await _writeBase(reconciliation.winner);
    return Ok(reconciliation);
  }

  Future<AccountProfile?> _readBase(String accountId) async {
    final raw = await _metadata.read(baseKey(accountId));
    if (raw == null) return null;
    return AccountProfile.fromJson(jsonDecode(raw) as Map<String, Object?>);
  }

  Future<void> _writeBase(AccountProfile profile) {
    return _metadata.write(
      baseKey(profile.accountId),
      jsonEncode(profile.toJson()),
    );
  }
}
