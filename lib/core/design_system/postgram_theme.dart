/// Postgram Theme System
///
/// Complete theme implementation for Postgram application.
/// Implements light, dark, and OLED themes with Material 3.
///
/// Design System Documentation: POSTGRAM_DESIGN_SYSTEM.md

import 'package:flutter/material.dart';
import 'package:postgram/core/design_system/postgram_colors.dart';
import 'package:postgram/core/design_system/postgram_typography.dart';

// ===========================================================================
// THEME ENUM
// ===========================================================================

enum PostgramThemeMode {
  light,
  dark,
  oled,
  system,
}

// ===========================================================================
// THEME DATA
// ===========================================================================

/// Postgram theme data that wraps Material ThemeData
class PostgramThemeData {
  final ThemeData materialTheme;
  final PostgramThemeMode mode;

  const PostgramThemeData({
    required this.materialTheme,
    required this.mode,
  });

  ColorScheme get colorScheme => materialTheme.colorScheme;
  TextTheme get textTheme => materialTheme.textTheme;
}

// ===========================================================================
// LIGHT THEME
// ===========================================================================

ThemeData _buildLightTheme() {
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,

    // Color Scheme
    colorScheme: const ColorScheme.light(
      primary: PostgramColors.primary500,
      primaryContainer: PostgramColors.primary100,
      onPrimary: PostgramColors.onPrimary,
      onPrimaryContainer: PostgramColors.primary900,
      secondary: PostgramColors.primary600,
      secondaryContainer: PostgramColors.primary200,
      onSecondary: Colors.white,
      onSecondaryContainer: PostgramColors.primary800,
      tertiary: Color(0xFF8B5CF6),
      tertiaryContainer: Color(0xFFE9D5FF),
      onTertiary: Colors.white,
      onTertiaryContainer: Color(0xFF5B21B6),
      surface: PostgramColors.surfaceLight,
      surfaceContainerHighest: PostgramColors.surfaceContainerHighestLight,
      surfaceTint: PostgramColors.primary500,
      error: PostgramColors.error500,
      errorContainer: PostgramColors.error100,
      onError: PostgramColors.onError,
      onErrorContainer: PostgramColors.error900,
      outline: PostgramColors.borderLight,
      outlineVariant: PostgramColors.borderVariantLight,
      shadow: PostgramColors.shadowLight,
      inverseSurface: Color(0xFF1E293B),
      onInverseSurface: Colors.white,
      inversePrimary: PostgramColors.primary400,
    ),

    // Text Theme
    textTheme: const TextTheme(
      displayLarge: PostgramTypography.displayLarge,
      displayMedium: PostgramTypography.displayMedium,
      displaySmall: PostgramTypography.displaySmall,
      headlineLarge: PostgramTypography.headingXLarge,
      headlineMedium: PostgramTypography.headingLarge,
      headlineSmall: PostgramTypography.headingMedium,
      titleLarge: PostgramTypography.headingSmall,
      titleMedium: PostgramTypography.headingXSmall,
      titleSmall: PostgramTypography.labelLarge,
      bodyLarge: PostgramTypography.bodyLarge,
      bodyMedium: PostgramTypography.bodyMedium,
      bodySmall: PostgramTypography.bodySmall,
      labelLarge: PostgramTypography.labelLarge,
      labelMedium: PostgramTypography.labelMedium,
      labelSmall: PostgramTypography.labelSmall,
    ),

    fontFamily: PostgramTypography.fontFamily,
    fontFamilyFallback: PostgramTypography.fontFamilyFallback,

    // Scaffold
    scaffoldBackgroundColor: PostgramColors.backgroundPrimaryLight,

    // App Bar
    appBarTheme: const AppBarTheme(
      elevation: 0,
      centerTitle: false,
      scrolledUnderElevation: 4,
      backgroundColor: PostgramColors.surfaceLight,
      foregroundColor: PostgramColors.textPrimaryLight,
      surfaceTintColor: PostgramColors.primary500,
      iconTheme: IconThemeData(color: PostgramColors.textPrimaryLight),
      actionsIconTheme: IconThemeData(color: PostgramColors.textPrimaryLight),
      titleTextStyle: PostgramTypography.headingMedium,
    ),

    // Bottom App Bar
    bottomAppBarTheme: const BottomAppBarThemeData(
      elevation: 8,
      height: 64,
      color: PostgramColors.surfaceLight,
      shadowColor: PostgramColors.shadowLight,
      padding: EdgeInsets.zero,
    ),

    // Card
    cardTheme: const CardThemeData(
      elevation: 0,
      color: PostgramColors.surfaceLight,
      surfaceTintColor: PostgramColors.primary500,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
    ),

    // Elevated Button
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        elevation: 0,
        backgroundColor: PostgramColors.primary500,
        foregroundColor: PostgramColors.onPrimary,
        surfaceTintColor: PostgramColors.primary500,
        padding: const EdgeInsets.symmetric(
          horizontal: PostgramSpacing.space5,
          vertical: PostgramSpacing.space2_5,
        ),
        textStyle: PostgramTypography.buttonTextLarge,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
        shadowColor: PostgramColors.shadowLight,
      ),
    ),

    // Filled Button
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: PostgramColors.primary500,
        foregroundColor: PostgramColors.onPrimary,
        surfaceTintColor: PostgramColors.primary500,
        padding: const EdgeInsets.symmetric(
          horizontal: PostgramSpacing.space5,
          vertical: PostgramSpacing.space2_5,
        ),
        textStyle: PostgramTypography.buttonTextLarge,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
      ),
    ),

    // Outlined Button
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: PostgramColors.primary500,
        surfaceTintColor: PostgramColors.primary500,
        padding: const EdgeInsets.symmetric(
          horizontal: PostgramSpacing.space5,
          vertical: PostgramSpacing.space2_5,
        ),
        textStyle: PostgramTypography.buttonTextLarge,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
        side: const BorderSide(
          color: PostgramColors.borderLight,
          width: 1.5,
        ),
      ),
    ),

    // Text Button
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: PostgramColors.primary500,
        textStyle: PostgramTypography.buttonTextLarge,
      ),
    ),

    // Icon Button
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: PostgramColors.textPrimaryLight,
        padding: const EdgeInsets.all(PostgramSpacing.space3),
        highlightColor: PostgramColors.primary100,
      ),
    ),

    // Input Decoration
    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: PostgramColors.surfaceLight,
      contentPadding: EdgeInsets.symmetric(
        horizontal: PostgramSpacing.space4,
        vertical: PostgramSpacing.space3,
      ),
      border: OutlineInputBorder(
        borderSide: BorderSide.none,
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
      enabledBorder: OutlineInputBorder(
        borderSide: BorderSide(color: PostgramColors.borderLight),
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
      focusedBorder: OutlineInputBorder(
        borderSide: BorderSide(color: PostgramColors.primary500, width: 2),
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
      errorBorder: OutlineInputBorder(
        borderSide: BorderSide(color: PostgramColors.error500),
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
      hintStyle: TextStyle(
        color: PostgramColors.textTertiaryLight,
        fontSize: 14,
        fontWeight: FontWeight.w400,
      ),
      errorStyle: TextStyle(
        color: PostgramColors.error500,
        fontSize: 12,
        fontWeight: FontWeight.w400,
      ),
    ),

    // Floating Action Button
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: PostgramColors.primary500,
      foregroundColor: Colors.white,
      elevation: 4,
      shape: CircleBorder(),
    ),

    // Chip
    chipTheme: const ChipThemeData(
      padding: EdgeInsets.symmetric(
        horizontal: PostgramSpacing.space2,
        vertical: PostgramSpacing.space1,
      ),
      labelPadding:
          EdgeInsets.symmetric(horizontal: PostgramSpacing.space1),
      labelStyle: TextStyle(
        fontFamily: PostgramTypography.fontFamily,
        fontWeight: FontWeight.w500,
        fontSize: 10,
        height: 1.25,
      ),
      secondaryLabelStyle: TextStyle(
        fontFamily: PostgramTypography.fontFamily,
        fontWeight: FontWeight.w500,
        fontSize: 10,
        height: 1.25,
      ),
      brightness: Brightness.light,
      shape: StadiumBorder(),
      backgroundColor: PostgramColors.surfaceVariantLight,
      selectedColor: PostgramColors.primary100,
      checkmarkColor: PostgramColors.primary500,
    ),

    // Badge
    badgeTheme: const BadgeThemeData(
      backgroundColor: PostgramColors.error500,
      textColor: PostgramColors.onError,
      padding: EdgeInsets.symmetric(
        horizontal: PostgramSpacing.space1_5,
        vertical: PostgramSpacing.space0_5,
      ),
      textStyle: TextStyle(
        fontFamily: PostgramTypography.fontFamily,
        fontWeight: FontWeight.w500,
        fontSize: 10,
        height: 1.25,
      ),
      alignment: Alignment.center,
    ),

    // Bottom Sheet
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: PostgramColors.surfaceLight,
      surfaceTintColor: PostgramColors.primary500,
      elevation: 8,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      modalElevation: 8,
    ),

    // Dialog
    dialogTheme: const DialogThemeData(
      backgroundColor: PostgramColors.surfaceLight,
      surfaceTintColor: PostgramColors.primary500,
      elevation: 8,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(20)),
      ),
      titleTextStyle: PostgramTypography.headingSmall,
      contentTextStyle: PostgramTypography.bodyMedium,
    ),

    // Divider
    dividerTheme: const DividerThemeData(
      color: PostgramColors.borderLight,
      thickness: 1,
      space: 1,
    ),

    // List Tile
    listTileTheme: const ListTileThemeData(
      contentPadding:
          EdgeInsets.symmetric(horizontal: PostgramSpacing.space4),
      titleTextStyle: PostgramTypography.bodyLarge,
      subtitleTextStyle: PostgramTypography.bodyMedium,
      leadingAndTrailingTextStyle: PostgramTypography.bodySmall,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
      tileColor: PostgramColors.surfaceLight,
      selectedTileColor: PostgramColors.primary50,
      iconColor: PostgramColors.textSecondaryLight,
      selectedColor: PostgramColors.primary500,
    ),

    // Tab Bar
    tabBarTheme: const TabBarThemeData(
      indicator: UnderlineTabIndicator(
        borderSide: BorderSide(
          color: PostgramColors.primary500,
          width: 3,
        ),
        insets: EdgeInsets.symmetric(horizontal: PostgramSpacing.space2),
      ),
      labelColor: PostgramColors.primary500,
      unselectedLabelColor: PostgramColors.textSecondaryLight,
      labelStyle: PostgramTypography.tabLabel,
      unselectedLabelStyle: PostgramTypography.tabLabel,
    ),

    // SnackBar
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: PostgramColors.textPrimaryLight,
      contentTextStyle: TextStyle(color: PostgramColors.surfaceLight),
      elevation: 8,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
      behavior: SnackBarBehavior.floating,
      insetPadding: EdgeInsets.all(PostgramSpacing.space4),
    ),

    // Progress Indicator
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: PostgramColors.primary500,
      linearTrackColor: PostgramColors.primary100,
      circularTrackColor: PostgramColors.primary100,
      refreshBackgroundColor: PostgramColors.surfaceVariantLight,
    ),

    // Switch
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return PostgramColors.primary500;
        }
        return PostgramColors.borderLight;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return PostgramColors.primary100;
        }
        return PostgramColors.surfaceVariantLight;
      }),
      overlayColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.pressed)) {
          return PostgramColors.primary500.withValues(alpha: 0.12);
        }
        return Colors.transparent;
      }),
      splashRadius: 20,
    ),

    // Radio
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return PostgramColors.primary500;
        }
        return PostgramColors.borderLight;
      }),
    ),

    // Checkbox
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return PostgramColors.primary500;
        }
        return PostgramColors.surfaceLight;
      }),
      checkColor: WidgetStateProperty.all(PostgramColors.onPrimary),
      side: const BorderSide(color: PostgramColors.borderLight, width: 1.5),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
      ),
    ),

    // Slider
    sliderTheme: const SliderThemeData(
      activeTrackColor: PostgramColors.primary500,
      inactiveTrackColor: PostgramColors.borderLight,
      thumbColor: PostgramColors.primary500,
      overlayColor: Color(0x1F6366F1),
      valueIndicatorColor: PostgramColors.primary500,
      trackShape: RoundedRectSliderTrackShape(),
      thumbShape: RoundSliderThumbShape(enabledThumbRadius: 12),
      overlayShape: RoundSliderOverlayShape(overlayRadius: 20),
    ),

    // Time Picker
    timePickerTheme: TimePickerThemeData(
      backgroundColor: PostgramColors.surfaceLight,
      hourMinuteColor: PostgramColors.surfaceLight,
      hourMinuteTextColor: WidgetStateColor.resolveWith((states) {
        return states.contains(WidgetState.selected)
            ? PostgramColors.primary500
            : PostgramColors.textPrimaryLight;
      }),
      dialBackgroundColor: PostgramColors.surfaceLight,
      dialTextColor: WidgetStateColor.resolveWith((states) {
        return states.contains(WidgetState.selected)
            ? PostgramColors.primary500
            : PostgramColors.textPrimaryLight;
      }),
      entryModeIconColor: PostgramColors.primary500,
    ),

    // Date Picker
    datePickerTheme: DatePickerThemeData(
      backgroundColor: PostgramColors.surfaceLight,
      headerBackgroundColor: PostgramColors.surfaceLight,
      dayBackgroundColor: WidgetStateColor.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return PostgramColors.primary500;
        }
        return Colors.transparent;
      }),
      dayForegroundColor: WidgetStateColor.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return PostgramColors.onPrimary;
        }
        if (states.contains(WidgetState.disabled)) {
          return PostgramColors.textTertiaryLight;
        }
        return PostgramColors.textPrimaryLight;
      }),
      todayBackgroundColor: WidgetStateColor.resolveWith((states) {
        return PostgramColors.primary50;
      }),
      todayForegroundColor: WidgetStateColor.resolveWith((states) {
        return PostgramColors.primary700;
      }),
      yearForegroundColor: WidgetStateColor.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return PostgramColors.primary500;
        }
        return PostgramColors.textPrimaryLight;
      }),
    ),
  );
}

// ===========================================================================
// DARK THEME
// ===========================================================================

ThemeData _buildDarkTheme() {
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,

    // Color Scheme
    colorScheme: const ColorScheme.dark(
      primary: PostgramColors.primary500,
      primaryContainer: PostgramColors.primary900,
      onPrimary: PostgramColors.onPrimary,
      onPrimaryContainer: PostgramColors.primary100,
      secondary: PostgramColors.primary400,
      secondaryContainer: Color(0xFF312E81),
      onSecondary: Colors.white,
      onSecondaryContainer: PostgramColors.primary200,
      tertiary: Color(0xFFA78BFA),
      tertiaryContainer: Color(0xFF491080),
      onTertiary: Colors.white,
      onTertiaryContainer: Color(0xFFD8B4FE),
      surface: PostgramColors.surfaceDark,
      surfaceContainerHighest: PostgramColors.surfaceContainerHighestDark,
      surfaceTint: PostgramColors.primary500,
      error: PostgramColors.error500,
      errorContainer: Color(0xFF8C1D1D),
      onError: PostgramColors.onError,
      onErrorContainer: PostgramColors.error100,
      outline: PostgramColors.borderDark,
      outlineVariant: PostgramColors.borderVariantDark,
      shadow: PostgramColors.shadowDark,
      inverseSurface: Color(0xFFE2E8F0),
      onInverseSurface: PostgramColors.textPrimaryLight,
      inversePrimary: PostgramColors.primary600,
    ),

    // Text Theme
    textTheme: const TextTheme(
      displayLarge: PostgramTypography.displayLarge,
      displayMedium: PostgramTypography.displayMedium,
      displaySmall: PostgramTypography.displaySmall,
      headlineLarge: PostgramTypography.headingXLarge,
      headlineMedium: PostgramTypography.headingLarge,
      headlineSmall: PostgramTypography.headingMedium,
      titleLarge: PostgramTypography.headingSmall,
      titleMedium: PostgramTypography.headingXSmall,
      titleSmall: PostgramTypography.labelLarge,
      bodyLarge: PostgramTypography.bodyLarge,
      bodyMedium: PostgramTypography.bodyMedium,
      bodySmall: PostgramTypography.bodySmall,
      labelLarge: PostgramTypography.labelLarge,
      labelMedium: PostgramTypography.labelMedium,
      labelSmall: PostgramTypography.labelSmall,
    ),

    fontFamily: PostgramTypography.fontFamily,
    fontFamilyFallback: PostgramTypography.fontFamilyFallback,

    // Scaffold
    scaffoldBackgroundColor: PostgramColors.backgroundPrimaryDark,

    // App Bar
    appBarTheme: const AppBarTheme(
      elevation: 0,
      centerTitle: false,
      scrolledUnderElevation: 4,
      backgroundColor: PostgramColors.surfaceDark,
      foregroundColor: PostgramColors.textPrimaryDark,
      surfaceTintColor: PostgramColors.primary500,
      iconTheme: IconThemeData(color: PostgramColors.textPrimaryDark),
      actionsIconTheme: IconThemeData(color: PostgramColors.textPrimaryDark),
      titleTextStyle: PostgramTypography.headingMedium,
    ),

    // Bottom App Bar
    bottomAppBarTheme: const BottomAppBarThemeData(
      elevation: 8,
      height: 64,
      color: PostgramColors.surfaceDark,
      shadowColor: PostgramColors.shadowDark,
      padding: EdgeInsets.zero,
    ),

    // Card
    cardTheme: const CardThemeData(
      elevation: 0,
      color: PostgramColors.surfaceDark,
      surfaceTintColor: PostgramColors.primary500,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
    ),

    // Elevated Button
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        elevation: 0,
        backgroundColor: PostgramColors.primary500,
        foregroundColor: PostgramColors.onPrimary,
        surfaceTintColor: PostgramColors.primary500,
        padding: const EdgeInsets.symmetric(
          horizontal: PostgramSpacing.space5,
          vertical: PostgramSpacing.space2_5,
        ),
        textStyle: PostgramTypography.buttonTextLarge,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
      ),
    ),

    // Input Decoration
    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: PostgramColors.surfaceVariantDark,
      contentPadding: EdgeInsets.symmetric(
        horizontal: PostgramSpacing.space4,
        vertical: PostgramSpacing.space3,
      ),
      border: OutlineInputBorder(
        borderSide: BorderSide.none,
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
      enabledBorder: OutlineInputBorder(
        borderSide: BorderSide(color: PostgramColors.borderDark),
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
      focusedBorder: OutlineInputBorder(
        borderSide: BorderSide(color: PostgramColors.primary500, width: 2),
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
      errorBorder: OutlineInputBorder(
        borderSide: BorderSide(color: PostgramColors.error500),
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
      hintStyle: TextStyle(
        color: PostgramColors.textTertiaryDark,
        fontSize: 14,
        fontWeight: FontWeight.w400,
      ),
      errorStyle: TextStyle(
        color: PostgramColors.error500,
        fontSize: 12,
        fontWeight: FontWeight.w400,
      ),
    ),

    // SnackBar
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: PostgramColors.textPrimaryDark,
      contentTextStyle: TextStyle(color: PostgramColors.surfaceDark),
      elevation: 8,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
      behavior: SnackBarBehavior.floating,
      insetPadding: EdgeInsets.all(PostgramSpacing.space4),
    ),

    // Divider
    dividerTheme: const DividerThemeData(
      color: PostgramColors.borderDark,
      thickness: 1,
      space: 1,
    ),

    // Switch
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return PostgramColors.primary500;
        }
        return PostgramColors.borderDark;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return PostgramColors.primary900;
        }
        return PostgramColors.surfaceVariantDark;
      }),
      overlayColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.pressed)) {
          return PostgramColors.primary500.withValues(alpha: 0.12);
        }
        return Colors.transparent;
      }),
      splashRadius: 20,
    ),

    // Checkbox
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return PostgramColors.primary500;
        }
        return PostgramColors.surfaceDark;
      }),
      checkColor: WidgetStateProperty.all(PostgramColors.onPrimary),
      side: const BorderSide(color: PostgramColors.borderDark, width: 1.5),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
      ),
    ),

    // Dialog
    dialogTheme: const DialogThemeData(
      backgroundColor: PostgramColors.surfaceDark,
      surfaceTintColor: PostgramColors.primary500,
      elevation: 8,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(20)),
      ),
      titleTextStyle: PostgramTypography.headingSmall,
      contentTextStyle: PostgramTypography.bodyMedium,
    ),

    // Bottom Sheet
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: PostgramColors.surfaceDark,
      surfaceTintColor: PostgramColors.primary500,
      elevation: 8,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      modalElevation: 8,
    ),

    // List Tile
    listTileTheme: const ListTileThemeData(
      contentPadding:
          EdgeInsets.symmetric(horizontal: PostgramSpacing.space4),
      titleTextStyle: PostgramTypography.bodyLarge,
      subtitleTextStyle: PostgramTypography.bodyMedium,
      leadingAndTrailingTextStyle: PostgramTypography.bodySmall,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
      tileColor: PostgramColors.surfaceDark,
      selectedTileColor: PostgramColors.primary900,
      iconColor: PostgramColors.textSecondaryDark,
      selectedColor: PostgramColors.primary500,
    ),

    // Tab Bar
    tabBarTheme: const TabBarThemeData(
      indicator: UnderlineTabIndicator(
        borderSide: BorderSide(
          color: PostgramColors.primary500,
          width: 3,
        ),
        insets: EdgeInsets.symmetric(horizontal: PostgramSpacing.space2),
      ),
      labelColor: PostgramColors.primary500,
      unselectedLabelColor: PostgramColors.textSecondaryDark,
      labelStyle: PostgramTypography.tabLabel,
      unselectedLabelStyle: PostgramTypography.tabLabel,
    ),
  );
}

// ===========================================================================
// OLED THEME
// ===========================================================================

ThemeData _buildOLEDTheme() {
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,

    // Color Scheme - True black
    colorScheme: const ColorScheme.dark(
      primary: PostgramColors.primary400,
      primaryContainer: Color(0xFF1A1A2E),
      onPrimary: PostgramColors.onPrimary,
      onPrimaryContainer: PostgramColors.primary200,
      surface: Colors.black,
      surfaceContainerHighest: Color(0xFF1A1A1A),
      surfaceTint: PostgramColors.primary500,
      secondary: PostgramColors.primary500,
      secondaryContainer: Color(0xFF1A1A2E),
      onSecondary: Colors.white,
      onSecondaryContainer: PostgramColors.primary200,
      error: PostgramColors.error400,
      errorContainer: Color(0xFF2D0A0A),
      onError: PostgramColors.onError,
      onErrorContainer: PostgramColors.error100,
      outline: Color(0xFF333333),
      outlineVariant: Color(0xFF1A1A1A),
      shadow: Colors.transparent,
      inverseSurface: Color(0xFFE2E8F0),
      onInverseSurface: PostgramColors.textPrimaryLight,
      inversePrimary: PostgramColors.primary600,
    ),

    // Text Theme - Override colors for OLED
    textTheme: TextTheme(
      displayLarge:
          PostgramTypography.displayLarge.copyWith(color: Colors.white),
      displayMedium:
          PostgramTypography.displayMedium.copyWith(color: Colors.white),
      displaySmall:
          PostgramTypography.displaySmall.copyWith(color: Colors.white),
      headlineLarge:
          PostgramTypography.headingXLarge.copyWith(color: Colors.white),
      headlineMedium:
          PostgramTypography.headingLarge.copyWith(color: Colors.white),
      headlineSmall:
          PostgramTypography.headingMedium.copyWith(color: Colors.white),
      titleLarge: PostgramTypography.headingSmall.copyWith(color: Colors.white),
      titleMedium:
          PostgramTypography.headingXSmall.copyWith(color: Colors.white),
      titleSmall: PostgramTypography.labelLarge.copyWith(color: Colors.white),
      bodyLarge: PostgramTypography.bodyLarge.copyWith(color: Colors.white),
      bodyMedium: PostgramTypography.bodyMedium.copyWith(
        color: PostgramColors.textSecondaryDark,
      ),
      bodySmall: PostgramTypography.bodySmall.copyWith(
        color: PostgramColors.textTertiaryDark,
      ),
      labelLarge: PostgramTypography.labelLarge.copyWith(color: Colors.white),
      labelMedium: PostgramTypography.labelMedium.copyWith(
        color: PostgramColors.textSecondaryDark,
      ),
      labelSmall: PostgramTypography.labelSmall.copyWith(
        color: PostgramColors.textTertiaryDark,
      ),
    ),

    fontFamily: PostgramTypography.fontFamily,
    fontFamilyFallback: PostgramTypography.fontFamilyFallback,

    scaffoldBackgroundColor: Colors.black,

    appBarTheme: AppBarTheme(
      elevation: 0,
      centerTitle: false,
      scrolledUnderElevation: 4,
      backgroundColor: Colors.black,
      foregroundColor: Colors.white,
      surfaceTintColor: PostgramColors.primary500,
      iconTheme: const IconThemeData(color: Colors.white),
      actionsIconTheme: const IconThemeData(color: Colors.white),
      titleTextStyle:
          PostgramTypography.headingMedium.copyWith(color: Colors.white),
    ),

    cardTheme: const CardThemeData(
      elevation: 0,
      color: Color(0xFF1A1A1A),
      surfaceTintColor: PostgramColors.primary500,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
    ),

    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: Color(0xFF0A0A0A),
      contentPadding: EdgeInsets.symmetric(
        horizontal: PostgramSpacing.space4,
        vertical: PostgramSpacing.space3,
      ),
      border: OutlineInputBorder(
        borderSide: BorderSide.none,
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
      enabledBorder: OutlineInputBorder(
        borderSide: BorderSide(color: Color(0xFF333333)),
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
      focusedBorder: OutlineInputBorder(
        borderSide: BorderSide(color: PostgramColors.primary400, width: 2),
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
      hintStyle: TextStyle(
        color: Color(0xFF666666),
        fontSize: 14,
        fontWeight: FontWeight.w400,
      ),
    ),

    dialogTheme: const DialogThemeData(
      backgroundColor: Color(0xFF1A1A1A),
      surfaceTintColor: PostgramColors.primary500,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(20)),
      ),
    ),

    snackBarTheme: const SnackBarThemeData(
      backgroundColor: Color(0xFF333333),
      contentTextStyle: TextStyle(color: Colors.white),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
      behavior: SnackBarBehavior.floating,
    ),

    dividerTheme: const DividerThemeData(
      color: Color(0xFF333333),
      thickness: 1,
      space: 1,
    ),

    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return PostgramColors.primary500;
        }
        return const Color(0xFF444444);
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return const Color(0xFF1A1A2E);
        }
        return const Color(0xFF1A1A1A);
      }),
      overlayColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.pressed)) {
          return PostgramColors.primary500.withValues(alpha: 0.12);
        }
        return Colors.transparent;
      }),
      splashRadius: 20,
    ),

    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return PostgramColors.primary500;
        }
        return const Color(0xFF1A1A1A);
      }),
      checkColor: WidgetStateProperty.all(PostgramColors.onPrimary),
      side: const BorderSide(color: Color(0xFF444444), width: 1.5),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
      ),
    ),
  );
}

// ===========================================================================
// THEME PROVIDER
// ===========================================================================

/// Provides the current Postgram theme based on the selected mode
class PostgramTheme {
  static PostgramThemeMode _currentMode = PostgramThemeMode.light;

  /// Set the current theme mode
  static void setMode(PostgramThemeMode mode) {
    _currentMode = mode;
  }

  /// Get the current theme mode
  static PostgramThemeMode get currentMode => _currentMode;

  /// Get the ThemeData for the current mode
  static ThemeData get themeData {
    switch (_currentMode) {
      case PostgramThemeMode.light:
        return _buildLightTheme();
      case PostgramThemeMode.dark:
        return _buildDarkTheme();
      case PostgramThemeMode.oled:
        return _buildOLEDTheme();
      case PostgramThemeMode.system:
        return _buildLightTheme();
    }
  }

  /// Get theme by mode directly
  static ThemeData getTheme(PostgramThemeMode mode) {
    switch (mode) {
      case PostgramThemeMode.light:
        return _buildLightTheme();
      case PostgramThemeMode.dark:
        return _buildDarkTheme();
      case PostgramThemeMode.oled:
        return _buildOLEDTheme();
      case PostgramThemeMode.system:
        return _buildLightTheme();
    }
  }

  /// Get PostgramThemeData for the current mode
  static PostgramThemeData get currentThemeData {
    return PostgramThemeData(
      materialTheme: themeData,
      mode: _currentMode,
    );
  }

  /// Get PostgramThemeData for a specific mode
  static PostgramThemeData getThemeData(PostgramThemeMode mode) {
    return PostgramThemeData(
      materialTheme: getTheme(mode),
      mode: mode,
    );
  }

  /// Light theme getter
  static ThemeData get lightTheme => _buildLightTheme();

  /// Dark theme getter
  static ThemeData get darkTheme => _buildDarkTheme();

  /// OLED theme getter
  static ThemeData get oledTheme => _buildOLEDTheme();
}
