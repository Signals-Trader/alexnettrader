import 'package:flutter/material.dart';
import 'screens/nexus_shell.dart';
import 'theme/nexus_theme.dart';

void main() {
  runApp(const MarketAnalysisApp());
}

class MarketAnalysisApp extends StatelessWidget {
  const MarketAnalysisApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'NEXUS Market Intelligence',
      debugShowCheckedModeBanner: false,
      theme: buildNexusTheme(),
      home: const NexusShell(),
    );
  }
}
