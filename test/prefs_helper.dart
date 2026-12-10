import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mahfaza/src/core/l10n/locale_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Builds the shared-preferences override the app expects at startup.
///
/// `main()` loads preferences before the first frame; widget tests mount the
/// app directly, so they supply the same override with a mocked store.
Future<Override> sharedPreferencesOverride([
  Map<String, Object> values = const {},
]) async {
  SharedPreferences.setMockInitialValues(values);
  final prefs = await SharedPreferences.getInstance();
  return sharedPreferencesProvider.overrideWithValue(prefs);
}
