import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mahfaza/src/features/auth/domain/pin_hasher.dart';

void main() {
  group('isWellFormed', () {
    test('accepts exactly six digits', () {
      expect(PinHasher().isWellFormed('123456'), isTrue);
    });

    test('rejects other lengths and non-digits', () {
      final hasher = PinHasher();
      expect(hasher.isWellFormed('12345'), isFalse);
      expect(hasher.isWellFormed('1234567'), isFalse);
      expect(hasher.isWellFormed('12345a'), isFalse);
      expect(hasher.isWellFormed(''), isFalse);
    });
  });

  group('createVerifier', () {
    test('produces a salt-hash pair', () {
      final verifier = PinHasher().createVerifier('123456');
      final parts = verifier.split('\$');
      expect(parts, hasLength(2));
      expect(parts[0], hasLength(32), reason: '16 bytes of salt, hex');
      expect(parts[1], hasLength(64), reason: 'SHA-256, hex');
    });

    test('salts are random per verifier', () {
      final a = PinHasher().createVerifier('123456');
      final b = PinHasher().createVerifier('123456');
      expect(a, isNot(b));
    });

    test('is deterministic for a fixed random source', () {
      // A seeded Random makes the salt reproducible, so the same PIN and
      // the same salt must yield the same verifier.
      String make() => PinHasher(random: Random(42)).createVerifier('123456');
      expect(make(), make());
    });

    test('rejects a malformed PIN', () {
      expect(() => PinHasher().createVerifier('123'), throwsArgumentError);
    });
  });

  group('verify', () {
    test('accepts the correct PIN', () {
      final verifier = PinHasher().createVerifier('847201');
      expect(PinHasher().verify('847201', verifier), isTrue);
    });

    test('rejects a wrong PIN', () {
      final verifier = PinHasher().createVerifier('847201');
      expect(PinHasher().verify('847200', verifier), isFalse);
    });

    test('returns false for a corrupted verifier instead of throwing', () {
      final hasher = PinHasher();
      expect(hasher.verify('123456', 'not-a-verifier'), isFalse);
      expect(hasher.verify('123456', 'zz\$deadbeef'), isFalse);
      expect(hasher.verify('123456', ''), isFalse);
    });
  });
}
