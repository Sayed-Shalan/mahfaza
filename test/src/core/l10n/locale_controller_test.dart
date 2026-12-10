import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mahfaza/src/core/l10n/locale_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<SharedPreferences> prefsWith(Map<String, Object> values) async {
  SharedPreferences.setMockInitialValues(values);
  return SharedPreferences.getInstance();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('starts on the system locale when nothing is stored', () async {
    final prefs = await prefsWith({});
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);

    expect(container.read(localeControllerProvider), isNull);
  });

  test('a stored language is applied at startup', () async {
    final prefs = await prefsWith({LocaleController.storageKey: 'ar'});
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);

    expect(container.read(localeControllerProvider), const Locale('ar'));
  });

  test(
    'a chosen language is written and comes back on the next launch',
    () async {
      final prefs = await prefsWith({});
      final first = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      await first
          .read(localeControllerProvider.notifier)
          .setLocale(const Locale('ar'));
      expect(first.read(localeControllerProvider), const Locale('ar'));
      expect(prefs.getString(LocaleController.storageKey), 'ar');
      first.dispose();

      final second = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(second.dispose);
      expect(second.read(localeControllerProvider), const Locale('ar'));
    },
  );

  test('choosing the system locale clears the stored override', () async {
    final prefs = await prefsWith({LocaleController.storageKey: 'ar'});
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);

    await container.read(localeControllerProvider.notifier).setLocale(null);
    expect(container.read(localeControllerProvider), isNull);
    expect(prefs.getString(LocaleController.storageKey), isNull);
  });
}
