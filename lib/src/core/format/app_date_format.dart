import 'package:intl/intl.dart';

/// Formats a ledger timestamp for display in the given locale, with Western
/// Arabic digits.
///
/// `DateFormat` renders `ar` dates with Arabic-Indic digits, but money is
/// formatted with Western digits on purpose (`formatMoney` explains why), and
/// one row mixing `١٠ ديسمبر` with `EGP 1,099.50` reads as two systems bolted
/// together. Dates follow the money: one numeral system per screen.
String formatLedgerDate(DateTime value, String locale) {
  final language = locale.split('-').first;
  final format = DateFormat.yMMMd(language).add_Hm();
  return toWesternDigits(format.format(value.toLocal()));
}

/// Rewrites Arabic-Indic digits (U+0660-U+0669) as ASCII digits, leaving
/// every other character alone.
String toWesternDigits(String input) {
  final buffer = StringBuffer();
  for (final unit in input.codeUnits) {
    if (unit >= 0x0660 && unit <= 0x0669) {
      buffer.writeCharCode(unit - 0x0660 + 0x30);
    } else {
      buffer.writeCharCode(unit);
    }
  }
  return buffer.toString();
}
