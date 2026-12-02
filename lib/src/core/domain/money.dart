import 'currency.dart';

/// Thrown when arithmetic is attempted on amounts of different currencies.
///
/// This is a programmer error, not a runtime condition, which is why it is
/// an [Error] and not a `Failure`: the currency check belongs at the edge
/// of the use case, not inside the value type.
final class CurrencyMismatchError extends Error {
  CurrencyMismatchError(this.left, this.right);

  final Currency left;
  final Currency right;

  @override
  String toString() =>
      'CurrencyMismatchError: $left vs $right. Convert before combining.';
}

/// An amount of money as an integer count of minor units.
///
/// `Money(1250, Currency.egp)` is EGP 12.50. Using integers avoids every
/// binary floating point artifact (`0.1 + 0.2 != 0.3`) and makes equality,
/// comparison and ledger arithmetic exact. See ADR 0002.
final class Money implements Comparable<Money> {
  const Money(this.minorAmount, this.currency);

  /// Signed count of minor units. Negative values represent debt.
  final int minorAmount;

  final Currency currency;

  factory Money.zero(Currency currency) => Money(0, currency);

  /// Parses a decimal string in major units, e.g. `'12.50'`, into minor
  /// units.
  ///
  /// Accepts at most [Currency.minorUnits] fraction digits and rejects
  /// anything it cannot represent exactly. Rounding user-entered money is
  /// never silent: if a value does not fit, that is a bug or bad input, and
  /// both must surface.
  factory Money.parse(String input, Currency currency) {
    final trimmed = input.trim();
    final match = RegExp(r'^(-?)(\d+)(?:\.(\d+))?$').firstMatch(trimmed);
    if (match == null) {
      throw FormatException('Not a decimal amount', input);
    }
    final negative = match.group(1) == '-';
    final majorPart = match.group(2)!;
    final fractionPart = match.group(3) ?? '';
    if (fractionPart.length > currency.minorUnits) {
      throw FormatException(
        'Too many fraction digits for ${currency.code} '
        '(max ${currency.minorUnits})',
        input,
      );
    }
    final scale = _pow10(currency.minorUnits);
    final major = int.parse(majorPart) * scale;
    final fraction = fractionPart.isEmpty
        ? 0
        : int.parse(fractionPart.padRight(currency.minorUnits, '0'));
    final total = major + fraction;
    return Money(negative ? -total : total, currency);
  }

  bool get isZero => minorAmount == 0;
  bool get isNegative => minorAmount < 0;
  bool get isPositive => minorAmount > 0;

  Money operator +(Money other) {
    _requireSameCurrency(other);
    return Money(minorAmount + other.minorAmount, currency);
  }

  Money operator -(Money other) {
    _requireSameCurrency(other);
    return Money(minorAmount - other.minorAmount, currency);
  }

  Money operator -() => Money(-minorAmount, currency);

  /// Multiplies by an exact integer factor, e.g. quantity pricing.
  Money times(int factor) => Money(minorAmount * factor, currency);

  /// Splits the amount into [parts] equal shares.
  ///
  /// The remainder minor units are distributed one each to the first shares,
  /// so the returned list always sums back to the original amount. This is
  /// the standard "penny distribution" rule for splitting bills.
  List<Money> split(int parts) {
    if (parts <= 0) {
      throw ArgumentError.value(parts, 'parts', 'Must be at least 1');
    }
    final share = minorAmount ~/ parts;
    var remainder = minorAmount - share * parts;
    return List<Money>.generate(parts, (_) {
      final extra = remainder > 0 ? 1 : 0;
      if (remainder > 0) remainder--;
      return Money(share + extra, currency);
    });
  }

  @override
  int compareTo(Money other) {
    _requireSameCurrency(other);
    return minorAmount.compareTo(other.minorAmount);
  }

  bool operator <(Money other) => compareTo(other) < 0;
  bool operator <=(Money other) => compareTo(other) <= 0;
  bool operator >(Money other) => compareTo(other) > 0;
  bool operator >=(Money other) => compareTo(other) >= 0;

  void _requireSameCurrency(Money other) {
    if (currency != other.currency) {
      throw CurrencyMismatchError(currency, other.currency);
    }
  }

  @override
  bool operator ==(Object other) =>
      other is Money &&
      other.minorAmount == minorAmount &&
      other.currency == currency;

  @override
  int get hashCode => Object.hash(minorAmount, currency);

  /// Plain diagnostic form, e.g. `EGP 12.50`. User-facing formatting with
  /// locale-aware symbols and digit shaping lives in the presentation layer.
  @override
  String toString() {
    final scale = _pow10(currency.minorUnits);
    final negative = minorAmount < 0;
    final absolute = negative ? -minorAmount : minorAmount;
    final major = absolute ~/ scale;
    final fraction = (absolute % scale).toString().padLeft(
      currency.minorUnits,
      '0',
    );
    final sign = negative ? '-' : '';
    return '$sign${currency.code} $major.$fraction';
  }

  static int _pow10(int exponent) {
    var result = 1;
    for (var i = 0; i < exponent; i++) {
      result *= 10;
    }
    return result;
  }
}
