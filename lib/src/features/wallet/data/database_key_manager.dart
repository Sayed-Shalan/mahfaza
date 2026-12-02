import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Loads or creates the SQLCipher key for the local database.
///
/// The key is 32 random bytes, hex-encoded, stored in the platform secure
/// enclave (iOS Keychain / Android Keystore via flutter_secure_storage). It
/// is generated on first launch and never leaves the device. Losing the key
/// means losing the local database, which is acceptable for a cache of
/// server-held data; see the threat model.
class DatabaseKeyManager {
  DatabaseKeyManager({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const _keyName = 'mahfaza_db_encryption_key';

  final FlutterSecureStorage _storage;

  Future<String> loadOrCreate() async {
    final existing = await _storage.read(key: _keyName);
    if (existing != null && existing.length == 64) {
      return existing;
    }
    final random = Random.secure();
    final key = List<int>.generate(
      32,
      (_) => random.nextInt(256),
    ).map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
    await _storage.write(key: _keyName, value: key);
    return key;
  }
}
