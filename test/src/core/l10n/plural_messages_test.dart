import 'package:flutter_test/flutter_test.dart';
import 'package:mahfaza/l10n/app_localizations_ar.dart';
import 'package:mahfaza/l10n/app_localizations_en.dart';

/// The Arabic plural rules are the part of localization that quietly breaks:
/// an English-shaped message translated word for word gives "1 مدخلات". These
/// tests pin the forms the app actually shows.
void main() {
  final ar = AppLocalizationsAr();
  final en = AppLocalizationsEn();

  test('English says one entry in the singular', () {
    expect(
      en.uncountedEntries(1),
      '1 entry is not counted in this balance: the backend did not accept it.',
    );
    expect(en.uncountedEntries(3), contains('3 entries are not counted'));
  });

  test('Arabic uses the dual and the plural forms, not the singular', () {
    expect(ar.uncountedEntries(1), startsWith('مدخل واحد'));
    expect(ar.uncountedEntries(2), startsWith('مدخلان'));
    expect(ar.uncountedEntries(3), contains('مدخلات'));
    expect(ar.uncountedEntries(11), contains('مدخلًا'));
  });
}
