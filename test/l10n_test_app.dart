import 'package:flutter/material.dart';
import 'package:mahfaza/l10n/app_localizations.dart';

/// Screens under test read their strings from [AppLocalizations], so every
/// widget test wraps its subject in a MaterialApp carrying the real
/// delegates instead of a bare `MaterialApp(home: ...)`.
Widget localizedTestApp(Widget home, {Locale? locale}) {
  return MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: home,
  );
}
