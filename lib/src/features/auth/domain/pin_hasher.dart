import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// Hashes and verifies the device PIN.
///
/// The PIN itself is never stored. What persists is a random 16-byte salt
/// and the SHA-256 of `salt + pin`, both hex-encoded. A verifier string has
/// the form `<saltHex>$<hashHex>` so salt and hash travel together.
///
/// This is device-local gate security, not account authentication: SHA-256
/// with a per-install salt is the right tool here because the verifier
/// lives in platform secure storage and never leaves the device. The
/// complementary control is the lockout policy, which the repository owns.
class PinHasher {
  PinHasher({Random? random}) : _random = random ?? Random.secure();

  final Random _random;

  static const pinLength = 6;
  static const _saltBytes = 16;
  static final _pinPattern = RegExp('^\\d{$pinLength}\$');

  bool isWellFormed(String pin) => _pinPattern.hasMatch(pin);

  /// Creates a verifier for [pin]. Throws [ArgumentError] for a malformed
  /// PIN; the UI validates first, so reaching this is a programmer error.
  String createVerifier(String pin) {
    if (!isWellFormed(pin)) {
      throw ArgumentError.value(pin, 'pin', 'Must be $pinLength digits');
    }
    final salt = List<int>.generate(_saltBytes, (_) => _random.nextInt(256));
    return '${_toHex(salt)}\$${_hashHex(salt, pin)}';
  }

  /// Verifies [pin] against [verifier] in constant time over the compared
  /// bytes. Returns false for a malformed verifier instead of throwing:
  /// corrupted storage must behave like a wrong PIN, not crash the lock
  /// screen.
  bool verify(String pin, String verifier) {
    final parts = verifier.split('\$');
    if (parts.length != 2) return false;
    final salt = _fromHex(parts[0]);
    if (salt == null) return false;
    final expected = parts[1];
    final actual = _hashHex(salt, pin);
    return _constantTimeEquals(actual, expected);
  }

  String _hashHex(List<int> salt, String pin) {
    final bytes = sha256.convert([...salt, ...utf8.encode(pin)]).bytes;
    return _toHex(bytes);
  }

  static String _toHex(List<int> bytes) =>
      bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

  static List<int>? _fromHex(String hex) {
    if (hex.length % 2 != 0) return null;
    final bytes = <int>[];
    for (var i = 0; i < hex.length; i += 2) {
      final byte = int.tryParse(hex.substring(i, i + 2), radix: 16);
      if (byte == null) return null;
      bytes.add(byte);
    }
    return bytes;
  }

  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var difference = 0;
    for (var i = 0; i < a.length; i++) {
      difference |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return difference == 0;
  }
}
