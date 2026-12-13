import 'package:flutter/material.dart';

/// Postgram Official Brand Color Palette
///
/// These are the EXACT brand colors as specified in the design requirements.
/// DO NOT modify these values.
///
/// Primary Violet: #6425ED
/// Secondary Violet: #713BEE
/// Accent Purple: #8E54FF
/// Deep Dark: #151426
/// Light Background: #F5F3FC
/// White Surface: #FFFFFF
abstract final class AppColors {
  // ── Official Brand Colors ────────────────────────────────────────────

  /// Primary brand color - used for main actions, buttons, and accents
  static const Color primaryViolet = Color(0xFF6425ED);

  /// Secondary brand color - used for supporting elements
  static const Color secondaryViolet = Color(0xFF713BEE);

  /// Accent purple - used for highlights and emphasis
  static const Color accentPurple = Color(0xFF8E54FF);

  /// Deep dark background for dark theme
  static const Color deepDark = Color(0xFF151426);

  /// Light lavender background for light theme
  static const Color lightBackground = Color(0xFFF5F3FC);

  /// White surface color for cards and elevated surfaces
  static const Color whiteSurface = Color(0xFFFFFFFF);

  // ── Semantic Colors ─────────────────────────────────────────────────

  /// Success state (green)
  static const Color success = Color(0xFF2FBF71);

  /// Warning state (amber)
  static const Color warning = Color(0xFFF2B94B);

  /// Error/Danger state (red)
  static const Color error = Color(0xFFE5484D);

  /// Information state (blue)
  static const Color info = Color(0xFF3E9BFF);

  // ── Text Colors ─────────────────────────────────────────────────────

  /// Primary text - near black for light theme
  static const Color textPrimaryLight = Color(0xFF17161D);

  /// Secondary text - muted charcoal for light theme
  static const Color textSecondaryLight = Color(0xFF5D5A6B);

  /// Muted text for light theme
  static const Color textMutedLight = Color(0xFF8B8798);

  /// Primary text - white for dark theme
  static const Color textPrimaryDark = Color(0xFFFFFFFF);

  /// Secondary text - soft gray for dark theme
  static const Color textSecondaryDark = Color(0xFF9BA3B4);

  /// Muted text for dark theme
  static const Color textMutedDark = Color(0xFF6B7385);

  // ── Border Colors ────────────────────────────────────────────────────

  /// Subtle border for light theme
  static const Color borderLight = Color(0xFFE6E4F0);

  /// Subtle border for dark theme
  static const Color borderDark = Color(0xFF262B36);

  // ── Surface Colors for Dark Theme ───────────────────────────────────

  /// Surface color for dark theme cards
  static const Color darkSurface = Color(0xFF1A1926);

  /// Elevated surface color for dark theme
  static const Color darkElevated = Color(0xFF20242F);

  // ── Gradient Definitions ────────────────────────────────────────────

  /// Primary brand gradient from Primary Violet to Accent Purple
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [
      primaryViolet,
      accentPurple,
    ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Subtle violet gradient for backgrounds
  static const LinearGradient subtleBackgroundGradient = LinearGradient(
    colors: [
      lightBackground,
      whiteSurface,
    ],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );
}
