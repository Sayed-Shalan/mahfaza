import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

void main() {
  runApp(const ProviderScope(child: MahfazaApp()));
}

/// Entry point for Mahfaza, an offline-first digital wallet demo.
///
/// The app shell is intentionally minimal for now; routing, authentication
/// and localization land in later milestones. See docs/adr for the plan.
class MahfazaApp extends StatelessWidget {
  const MahfazaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Mahfaza',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0B6E4F)),
        useMaterial3: true,
      ),
      home: const Scaffold(body: Center(child: Text('Mahfaza'))),
    );
  }
}
