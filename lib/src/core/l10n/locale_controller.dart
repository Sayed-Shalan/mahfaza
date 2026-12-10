import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// App-wide preferences handle, loaded once at startup.
///
/// The language choice has to be known before the first frame and before the
/// encrypted database is unlocked, so the app loads preferences up front and
/// overrides this provider; everything downstream reads them synchronously.
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('Override sharedPreferencesProvider at startup');
});

/// User-chosen locale override. `null` means "follow the system locale".
///
/// This is a UI preference, not ledger data, so it lives in shared
/// preferences rather than the encrypted database: it must be readable before
/// the database key is unlocked, or the app would paint one frame in the
/// wrong language at every launch.
class LocaleController extends Notifier<Locale?> {
  static const storageKey = 'mahfaza_locale';

  @override
  Locale? build() {
    final code = ref.watch(sharedPreferencesProvider).getString(storageKey);
    return code == null || code.isEmpty ? null : Locale(code);
  }

  /// Applies [locale] immediately and remembers it. Passing `null` returns to
  /// the system locale and forgets the override.
  Future<void> setLocale(Locale? locale) async {
    state = locale;
    final prefs = ref.read(sharedPreferencesProvider);
    if (locale == null) {
      await prefs.remove(storageKey);
    } else {
      await prefs.setString(storageKey, locale.languageCode);
    }
  }
}

final localeControllerProvider = NotifierProvider<LocaleController, Locale?>(
  LocaleController.new,
);
