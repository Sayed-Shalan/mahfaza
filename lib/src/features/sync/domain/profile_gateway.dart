import '../../../core/domain/result.dart';
import '../../wallet/domain/account_profile.dart';

/// The mutable-record half of the backend.
///
/// Separate from [SyncGateway] because the two have opposite shapes: the
/// outbox is push-only and idempotent by key, while a profile is a single
/// record that has to be read before it can be written.
abstract interface class ProfileGateway {
  /// The server's copy of the profile, or null when the server has never
  /// seen this account.
  Future<Result<AccountProfile?>> fetchProfile(String accountId);

  /// Stores [profile] as the server's copy, version stamps included.
  Future<Result<void>> saveProfile(AccountProfile profile);
}
