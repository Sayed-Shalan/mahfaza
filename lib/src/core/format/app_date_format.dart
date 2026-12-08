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
  final formatted = toWesternDigits(format.format(value.toLocal()));
  if (language != 'ar') return formatted;
  // Western digits are weak-directional runs: inside right-to-left text the
  // bidi algorithm parks the day at the far left ("8 2026 ديسمبر"), which
  // reads in the wrong order. Wrapping the whole date in right-to-left marks
  // pins the runs so the day stays rightmost and the time leftmost, the way
  // Arabic dates are read.
  return '\u200F$formatted\u200F';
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
