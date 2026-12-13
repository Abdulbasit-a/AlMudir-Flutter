import 'package:flutter/material.dart';
import '../../core/models/models.dart';

class AlMudirColors {
  static const appBg = Color(0xFFF5F7FA);
  static const surface = Color(0xFFFFFFFF);
  static const summaryBg = Color(0xFFF8FAFC);
  static const border = Color(0xFFE2E8F0);
  static const primary = Color(0xFF1D4ED8);
  static const text = Color(0xFF0F172A);
  static const textSub = Color(0xFF475569);
  static const textMuted = Color(0xFF64748B);

  static const okBg = Color(0xFFDCFCE7);
  static const okFg = Color(0xFF166534);
  static const warnBg = Color(0xFFFEF3C7);
  static const warnFg = Color(0xFF92400E);
  static const dangerBg = Color(0xFFFEE2E2);
  static const dangerFg = Color(0xFF991B1B);
  static const muteBg = Color(0xFFF1F5F9);
  static const muteFg = Color(0xFF475569);
}

const List<ThemePreset> availableThemes = [
  ThemePreset('classic', 'أزرق المُدير الكلاسيكي', 0xFF03225B),
  ThemePreset('midnight', 'كحلي ليلي داكن', 0xFF0F172A),
  ThemePreset('emerald', 'زمردي احترافي', 0xFF064E3B),
  ThemePreset('burgundy', 'عنّابي فاخر', 0xFF4C1D3D),
];

ThemeData buildAlMudirTheme(int barColorHex) {
  return ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AlMudirColors.primary,
      primary: AlMudirColors.primary,
      secondary: Color(barColorHex),
      surface: AlMudirColors.surface,
    ),
    scaffoldBackgroundColor: AlMudirColors.appBg,
    appBarTheme: AppBarTheme(
      backgroundColor: Color(barColorHex),
      foregroundColor: Colors.white,
      elevation: 0,
    ),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AlMudirColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AlMudirColors.border),
      ),
      filled: true,
      fillColor: Colors.white,
    ),
  );
}
