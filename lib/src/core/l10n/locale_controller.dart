import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// User-chosen locale override. `null` means "follow the system locale".
///
/// Kept in memory on purpose: language choice is per-session until the
/// settings screen owns persistence (see the M9 settings milestone).
class LocaleController extends Notifier<Locale?> {
  @override
  Locale? build() => null;

  void setLocale(Locale? locale) => state = locale;
}

final localeControllerProvider = NotifierProvider<LocaleController, Locale?>(
  LocaleController.new,
);
