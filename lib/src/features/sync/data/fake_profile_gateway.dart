import '../../../core/domain/failure.dart';
import '../../../core/domain/result.dart';
import '../../wallet/domain/account_profile.dart';
import '../domain/profile_gateway.dart';

/// Simulated server-side profile storage for the demo and for tests.
class FakeProfileGateway implements ProfileGateway {
  FakeProfileGateway({
    Map<String, AccountProfile>? remote,
    this.failFetch = false,
    this.failSave = false,
  }) : _remote = remote ?? {};

  final Map<String, AccountProfile> _remote;

  /// Injects a transport failure on the next read.
  bool failFetch;

  /// Injects a transport failure on the next write.
  bool failSave;

  /// Number of accepted writes, so tests can assert a push did not happen.
  int saveCount = 0;

  AccountProfile? remoteProfile(String accountId) => _remote[accountId];

  @override
  Future<Result<AccountProfile?>> fetchProfile(String accountId) async {
    if (failFetch) {
      return const Result.err(NetworkFailure('simulated fetch failure'));
    }
    return Result.ok(_remote[accountId]);
  }

  @override
  Future<Result<void>> saveProfile(AccountProfile profile) async {
    if (failSave) {
      return const Result.err(NetworkFailure('simulated save failure'));
    }
    _remote[profile.accountId] = profile;
    saveCount++;
    return const Result.ok(null);
  }
}
