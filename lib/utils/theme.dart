import 'package:flutter/material.dart';

class PostgramColors {
  static const primary = Color(0xFF8B5CF6);
  static const primaryLight = Color(0xFFA78BFA);
  static const primaryDark = Color(0xFF7C3AED);
  static const secondary = Color(0xFFF59E0B);
  static const success = Color(0xFF10B981);
  static const danger = Color(0xFFEF4444);
  static const warning = Color(0xFFF59E0B);
  static const info = Color(0xFF3B82F6);

  static const white = Color(0xFFFFFFFF);
  static const black = Color(0xFF000000);
  static const gray = Color(0xFF6B7280);
  static const grayLight = Color(0xFF9CA3AF);
  static const grayExtraLight = Color(0xFFF3F4F6);
  static const grayDark = Color(0xFF374151);

  static const background = Color(0xFFFFFFFF);
  static const card = Color(0xFFFFFFFF);
  static const border = Color(0xFFE5E7EB);
  static const shadow = Color(0x1A000000);
  static const text = Color(0xFF111827);
  static const textSecondary = Color(0xFF6B7280);
  static const textMuted = Color(0xFF9CA3AF);
}

class PostgramTheme {
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      colorScheme: const ColorScheme.light(
        primary: PostgramColors.primary,
        secondary: PostgramColors.secondary,
        surface: PostgramColors.white,
        error: PostgramColors.danger,
        onPrimary: PostgramColors.white,
        onSecondary: PostgramColors.white,
        onSurface: PostgramColors.text,
        onError: PostgramColors.white,
      ),
      scaffoldBackgroundColor: PostgramColors.background,
      appBarTheme: const AppBarTheme(
        backgroundColor: PostgramColors.white,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.bold,
          color: PostgramColors.primary,
        ),
      ),
      cardTheme: CardThemeData(
        color: PostgramColors.card,
        elevation: 1,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: PostgramColors.border),
        ),
      ),
      textTheme: const TextTheme(
        headlineSmall: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.bold,
          color: PostgramColors.primary,
        ),
        titleMedium: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          color: PostgramColors.text,
        ),
        bodyMedium: TextStyle(
          fontSize: 14,
          color: PostgramColors.text,
        ),
        bodySmall: TextStyle(
          fontSize: 12,
          color: PostgramColors.textSecondary,
        ),
      ),
      iconTheme: const IconThemeData(
        color: PostgramColors.gray,
        size: 24,
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: PostgramColors.white,
        selectedItemColor: PostgramColors.primary,
        unselectedItemColor: PostgramColors.gray,
        type: BottomNavigationBarType.fixed,
        elevation: 5,
      ),
    );
  }
}

const kSpacingXS = 4.0;
const kSpacingSM = 8.0;
const kSpacingMD = 16.0;
const kSpacingLG = 24.0;
const kSpacingXL = 32.0;
const kSpacingXXL = 48.0;

const kBorderRadiusSM = 4.0;
const kBorderRadiusMD = 8.0;
const kBorderRadiusLG = 12.0;
const kBorderRadiusXL = 16.0;
const kBorderRadiusFull = 9999.0;
