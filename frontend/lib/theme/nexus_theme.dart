import 'package:flutter/material.dart';

class NexusColors {
  static const Color bgDark = Color(0xFF060A15);
  static const Color bgSecondary = Color(0xFF0B1122);
  static const Color cardBg = Color(0xFF0D1428);
  static const Color cardBgLight = Color(0xFF121B35);
  static const Color cardBorder = Color(0xFF1E2B4D);

  static const Color cyan = Color(0xFF00E5FF);
  static const Color blue = Color(0xFF2563EB);
  static const Color purple = Color(0xFFA855F7);
  static const Color magenta = Color(0xFFD946EF);

  static const Color green = Color(0xFF10E88A);
  static const Color red = Color(0xFFFF3B6B);
  static const Color amber = Color(0xFFFFB020);

  static const Color textPrimary = Color(0xFFF8FAFC);
  static const Color textSecondary = Color(0xFF94A3B8);
  static const Color textMuted = Color(0xFF64748B);
}

ThemeData buildNexusTheme() {
  return ThemeData(
    brightness: Brightness.dark,
    scaffoldBackgroundColor: NexusColors.bgDark,
    colorScheme: const ColorScheme.dark(
      primary: NexusColors.cyan,
      secondary: NexusColors.purple,
      surface: NexusColors.cardBg,
    ),
    useMaterial3: true,
    fontFamily: 'Roboto',
  );
}
