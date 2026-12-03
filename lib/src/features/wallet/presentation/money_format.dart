import 'package:intl/intl.dart';

import '../../../core/domain/money.dart';

/// User-facing formatting for [Money].
///
/// The domain type deliberately formats as a diagnostic string (`EGP 12.50`
/// without grouping); this is where locale-aware grouping and fraction
/// digits live. The currency code is shown explicitly rather than a symbol:
/// `£` means different pounds in Cairo and London, `EGP` is unambiguous.
String formatMoney(Money money, {String? locale}) {
  final digits = money.currency.minorUnits;
  final scale = _pow10(digits);
  final negative = money.minorAmount < 0;
  final absolute = negative ? -money.minorAmount : money.minorAmount;
  final major = absolute ~/ scale;
  final fraction = absolute % scale;
  final grouped = NumberFormat('#,##0', locale).format(major);
  final fractionText = digits == 0
      ? ''
      : '.${fraction.toString().padLeft(digits, '0')}';
  final sign = negative ? '-' : '';
  return '$sign${money.currency.code} $grouped$fractionText';
}

/// Formats a ledger effect with an explicit sign: `+EGP 50.00` for money
/// in, `-EGP 50.00` for money out. Zero is shown without a sign.
String formatSignedAmount(Money money, {String? locale}) {
  if (money.isZero) return formatMoney(money, locale: locale);
  final formatted = formatMoney(money, locale: locale);
  return money.isNegative ? formatted : '+$formatted';
}

int _pow10(int exponent) {
  var result = 1;
  for (var i = 0; i < exponent; i++) {
    result *= 10;
  }
  return result;
}
