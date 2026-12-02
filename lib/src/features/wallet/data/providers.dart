import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/ledger_repository.dart';
import '../domain/wallet_repository.dart';
import 'app_database.dart';
import 'drift_ledger_repository.dart';
import 'drift_wallet_repository.dart';

/// The opened database. main() overrides this after loading the encryption
/// key from secure storage and opening the SQLCipher database; tests
/// override it with `AppDatabase.forTesting()`.
final appDatabaseProvider = Provider<AppDatabase>(
  (ref) => throw StateError(
    'appDatabaseProvider must be overridden in main() or in tests',
  ),
);

final walletRepositoryProvider = Provider<WalletRepository>((ref) {
  return DriftWalletRepository(ref.watch(appDatabaseProvider));
});

final ledgerRepositoryProvider = Provider<LedgerRepository>((ref) {
  return DriftLedgerRepository(ref.watch(appDatabaseProvider));
});
