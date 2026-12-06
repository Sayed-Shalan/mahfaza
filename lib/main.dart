import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'l10n/app_localizations.dart';
import 'src/core/l10n/locale_controller.dart';
import 'src/features/auth/presentation/auth_gate.dart';

void main() {
  runApp(const ProviderScope(child: MahfazaApp()));
}

class MahfazaApp extends ConsumerWidget {
  const MahfazaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      // The OS-level title keeps the brand name; in-app copy is localized.
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0B6E4F)),
        useMaterial3: true,
      ),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: ref.watch(localeControllerProvider),
      home: const AuthGate(),
    );
  }
}
