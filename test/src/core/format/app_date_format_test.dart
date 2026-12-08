import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:mahfaza/src/core/format/app_date_format.dart';

void main() {
  setUpAll(() async {
    // In the app the Material localizations delegate loads date symbols; a
    // plain unit test has to ask for them.
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
  });

  test('Arabic dates keep Arabic month names and Western digits', () {
    final formatted = formatLedgerDate(DateTime(2026, 12, 8, 9, 5), 'ar');
    expect(formatted, contains('ديسمبر'));
    // Right-to-left marks pin the run order; without them the day lands at
    // the far left of the rendered line.
    expect(formatted.startsWith('\u200F'), isTrue);
    expect(formatted.endsWith('\u200F'), isTrue);
    expect(formatted, contains('2026'));
    expect(formatted, contains('09:05'));
    for (var unit = 0x0660; unit <= 0x0669; unit++) {
      expect(formatted.contains(String.fromCharCode(unit)), isFalse);
    }
  });

  test('English dates carry no right-to-left marks', () {
    final formatted = formatLedgerDate(DateTime(2026, 12, 8, 9, 5), 'en');
    expect(formatted, contains('Dec'));
    expect(formatted, contains('2026'));
    expect(formatted.contains('\u200F'), isFalse);
  });

  test('toWesternDigits maps only Arabic-Indic digits', () {
    expect(toWesternDigits('١٢٣ ٤٥٦'), '123 456');
    expect(toWesternDigits('ديسمبر 2026'), 'ديسمبر 2026');
  });
}
