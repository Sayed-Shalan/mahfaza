import 'package:flutter_test/flutter_test.dart';
import 'package:mahfaza/src/core/domain/currency.dart';
import 'package:mahfaza/src/core/domain/money.dart';
import 'package:mahfaza/src/features/wallet/presentation/money_format.dart';

void main() {
  group('formatMoney', () {
    test('formats with grouping and the currency code', () {
      expect(formatMoney(Money(123456, Currency.egp)), 'EGP 1,234.56');
    });

    test('formats zero', () {
      expect(formatMoney(Money.zero(Currency.egp)), 'EGP 0.00');
    });

    test('formats negatives with a leading sign', () {
      expect(formatMoney(Money(-5050, Currency.sar)), '-SAR 50.50');
    });

    test('honors three-digit minor units', () {
      expect(formatMoney(Money(12345, Currency.kwd)), 'KWD 12.345');
    });

    test('pads short fractions to the currency precision', () {
      expect(formatMoney(Money(5, Currency.egp)), 'EGP 0.05');
    });
  });

  group('formatSignedAmount', () {
    test('prefixes positive amounts with a plus', () {
      expect(formatSignedAmount(Money(5000, Currency.egp)), '+EGP 50.00');
    });

    test('keeps the minus on negative amounts', () {
      expect(formatSignedAmount(Money(-5000, Currency.egp)), '-EGP 50.00');
    });

    test('shows zero without a sign', () {
      expect(formatSignedAmount(Money.zero(Currency.egp)), 'EGP 0.00');
    });
  });
}
