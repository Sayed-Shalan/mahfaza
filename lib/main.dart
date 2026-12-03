import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'src/features/auth/presentation/auth_gate.dart';

void main() {
  runApp(const ProviderScope(child: MahfazaApp()));
}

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
      home: const AuthGate(),
    );
  }
}
