import 'package:flutter_test/flutter_test.dart';
import 'package:mahfaza/src/core/domain/currency.dart';
import 'package:mahfaza/src/core/domain/money.dart';

void main() {
  group('Money.parse', () {
    test('parses a whole amount into minor units', () {
      expect(Money.parse('12', Currency.egp), const Money(1200, Currency.egp));
    });

    test('parses a fractional amount into minor units', () {
      expect(
        Money.parse('12.50', Currency.egp),
        const Money(1250, Currency.egp),
      );
    });

    test('pads a short fraction to the currency precision', () {
      expect(Money.parse('1.5', Currency.egp), const Money(150, Currency.egp));
    });

    test('respects three-decimal currencies', () {
      expect(
        Money.parse('1.234', Currency.kwd),
        const Money(1234, Currency.kwd),
      );
    });

    test('rejects more fraction digits than the currency supports', () {
      expect(() => Money.parse('1.234', Currency.egp), throwsFormatException);
    });

    test('parses negative amounts', () {
      expect(
        Money.parse('-4.25', Currency.egp),
        const Money(-425, Currency.egp),
      );
    });

    test('rejects non-numeric input', () {
      expect(() => Money.parse('abc', Currency.egp), throwsFormatException);
    });

    test('rejects embedded whitespace and symbols', () {
      expect(
        () => Money.parse('EGP 12.00', Currency.egp),
        throwsFormatException,
      );
    });
  });

  group('Money arithmetic', () {
    const a = Money(1000, Currency.egp);
    const b = Money(250, Currency.egp);

    test('adds minor units', () {
      expect(a + b, const Money(1250, Currency.egp));
    });

    test('subtracts minor units and can go negative', () {
      expect(b - a, const Money(-750, Currency.egp));
    });

    test('negates', () {
      expect(-a, const Money(-1000, Currency.egp));
    });

    test('multiplies by an integer factor', () {
      expect(b.times(4), const Money(1000, Currency.egp));
    });

    test('refuses arithmetic across currencies', () {
      expect(
        () => a + const Money(100, Currency.sar),
        throwsA(isA<CurrencyMismatchError>()),
      );
      expect(
        () => a - const Money(100, Currency.sar),
        throwsA(isA<CurrencyMismatchError>()),
      );
    });
  });

  group('Money comparison', () {
    test('orders by minor units within one currency', () {
      expect(
        const Money(1, Currency.egp) < const Money(2, Currency.egp),
        isTrue,
      );
      expect(
        const Money(2, Currency.egp) > const Money(1, Currency.egp),
        isTrue,
      );
      expect(
        const Money(2, Currency.egp).compareTo(const Money(2, Currency.egp)),
        0,
      );
    });

    test('refuses comparison across currencies', () {
      expect(
        () => const Money(1, Currency.egp) < const Money(1, Currency.aed),
        throwsA(isA<CurrencyMismatchError>()),
      );
    });

    test('equality requires same amount and same currency', () {
      expect(const Money(100, Currency.egp), const Money(100, Currency.egp));
      expect(
        const Money(100, Currency.egp) == const Money(100, Currency.usd),
        isFalse,
      );
    });
  });

  group('Money.split', () {
    test('splits evenly when the amount divides', () {
      final shares = const Money(900, Currency.egp).split(3);
      expect(shares, [
        const Money(300, Currency.egp),
        const Money(300, Currency.egp),
        const Money(300, Currency.egp),
      ]);
    });

    test('distributes remainder minor units to the first shares', () {
      final shares = const Money(1000, Currency.egp).split(3);
      expect(shares, [
        const Money(334, Currency.egp),
        const Money(333, Currency.egp),
        const Money(333, Currency.egp),
      ]);
      expect(
        shares.fold(0, (sum, m) => sum + m.minorAmount),
        1000,
        reason: 'shares must always sum back to the original amount',
      );
    });

    test('rejects zero or negative part counts', () {
      expect(
        () => const Money(100, Currency.egp).split(0),
        throwsArgumentError,
      );
    });
  });

  group('Money.sign', () {
    test('reports zero, positive and negative', () {
      expect(Money.zero(Currency.egp).isZero, isTrue);
      expect(const Money(1, Currency.egp).isPositive, isTrue);
      expect(const Money(-1, Currency.egp).isNegative, isTrue);
    });
  });

  group('Money.toString', () {
    test('renders a two-decimal currency', () {
      expect(const Money(1250, Currency.egp).toString(), 'EGP 12.50');
    });

    test('renders a three-decimal currency', () {
      expect(const Money(1234, Currency.kwd).toString(), 'KWD 1.234');
    });

    test('renders negatives with a leading sign', () {
      expect(const Money(-50, Currency.egp).toString(), '-EGP 0.50');
    });
  });
}
