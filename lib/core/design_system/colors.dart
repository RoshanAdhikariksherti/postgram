import 'package:flutter/material.dart';

/// ============================================================================
/// POSTGRAM OFFICIAL BRAND COLORS
/// ============================================================================
///
/// THESE COLORS MUST NEVER BE CHANGED.
/// Use these exact hex values throughout the entire application.
///
/// Primary Violet: #6425ED - Main brand color for primary actions
/// Secondary Violet: #713BEE - Supporting brand color
/// Accent Purple: #8E54FF - Highlights and emphasis
/// Deep Dark: #151426 - Dark theme background
/// Light Background: #F5F3FC - Light theme background
/// White Surface: #FFFFFF - Cards and elevated surfaces
///
/// ============================================================================

/// Official brand color palette
abstract final class PostgramColors {
  // ==========================================================================
  // PRIMARY BRAND COLORS
  // ==========================================================================

  /// Primary brand color - Used for:
  /// - Primary buttons
  /// - Main actions
  /// - App name in splash screen
  /// - Accent elements
  /// - Active states
  static const Color primaryViolet = Color(0xFF6425ED);

  /// Secondary brand color - Used for:
  /// - Supporting elements
  /// - Hover states
  /// - Secondary actions
  static const Color secondaryViolet = Color(0xFF713BEE);

  /// Accent purple - Used for:
  /// - Gradients
  /// - Highlights
  /// - Dark mode primary actions
  /// - Emphasis elements
  static const Color accentPurple = Color(0xFF8E54FF);

  // ==========================================================================
  // SURFACE COLORS
  // ==========================================================================

  /// Deep dark background - Used for:
  /// - Dark theme background
  /// - OLED-friendly dark mode
  static const Color deepDark = Color(0xFF151426);

  /// Light lavender background - Used for:
  /// - Light theme background
  /// - Subtle off-white
  static const Color lightBackground = Color(0xFFF5F3FC);

  /// White surface - Used for:
  /// - Cards
  /// - Elevated surfaces
  /// - Dialog backgrounds
  static const Color whiteSurface = Color(0xFFFFFFFF);

  // ==========================================================================
  // SEMANTIC COLORS
  // ==========================================================================

  /// Success state - Green for positive actions
  static const Color success = Color(0xFF2FBF71);

  /// Warning state - Amber for attention
  static const Color warning = Color(0xFFF2B94B);

  /// Error/Danger state - Red for negative actions
  static const Color error = Color(0xFFE5484D);

  /// Information state - Blue for neutral info
  static const Color info = Color(0xFF3E9BFF);

  // ==========================================================================
  // TEXT COLORS
  // ==========================================================================

  // Light Theme Text Colors
  static const Color textPrimaryLight = Color(0xFF17161D);
  static const Color textSecondaryLight = Color(0xFF5D5A6B);
  static const Color textMutedLight = Color(0xFF8B8798);
  static const Color textDisabledLight = Color(0xFFA7A4B1);

  // Dark Theme Text Colors
  static const Color textPrimaryDark = Color(0xFFFFFFFF);
  static const Color textSecondaryDark = Color(0xFF9BA3B4);
  static const Color textMutedDark = Color(0xFF6B7385);
  static const Color textDisabledDark = Color(0xFF4A4E5C);

  // ==========================================================================
  // BORDER COLORS
  // ==========================================================================

  /// Subtle border for light theme
  static const Color borderLight = Color(0xFFE6E4F0);

  /// Subtle border for dark theme
  static const Color borderDark = Color(0xFF262B36);

  // ==========================================================================
  // SURFACE VARIATIONS
  // ==========================================================================

  /// Dark theme surface (slightly lighter than background)
  static const Color darkSurface = Color(0xFF1A1926);

  /// Dark theme elevated surface
  static const Color darkElevated = Color(0xFF20242F);

  /// Light theme surface
  static const Color lightSurface = Color(0xFFF3F2FA);

  // ==========================================================================
  // GRADIENTS
  // ==========================================================================

  /// Primary brand gradient (top-left to bottom-right)
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [
      primaryViolet,
      accentPurple,
    ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Reverse primary gradient
  static const LinearGradient primaryGradientReverse = LinearGradient(
    colors: [
      accentPurple,
      primaryViolet,
    ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Subtle background gradient for light theme
  static const LinearGradient lightBackgroundGradient = LinearGradient(
    colors: [
      lightBackground,
      whiteSurface,
    ],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  /// Violet to transparent gradient for overlays
  static const LinearGradient violetOverlayGradient = LinearGradient(
    colors: [
      Color.fromRGBO(99, 37, 237, 0.8),
      Color.fromRGBO(142, 84, 255, 0.4),
      Colors.transparent,
    ],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  // ==========================================================================
  // STATE COLORS
  // ==========================================================================

  /// Hover state for primary buttons
  static const Color primaryHover = Color(0xFF551BCF);

  /// Active/pressed state for primary buttons
  static const Color primaryActive = Color(0xFF4616B2);

  /// Light variant for subtle backgrounds
  static const Color primaryLight = Color(0xFFE9E6FC);

  // ==========================================================================
  // SOCIAL MEDIA INSPIRED COLORS
  // ==========================================================================

  /// Instagram-inspired gradient for stories
  static const LinearGradient instagramGradient = LinearGradient(
    colors: [
      Color(0xFF405DE6),
      Color(0xFF5851DB),
      Color(0xFF833AB4),
      Color(0xFFC13584),
      Color(0xFFE1306C),
      Color(0xFFFD1D1D),
      Color(0xFFF56040),
      Color(0xFFF77737),
      Color(0xFFFECC37),
      Color(0xFFFFDD54),
    ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// WhatsApp green
  static const Color whatsAppGreen = Color(0xFF25D366);

  /// Telegram blue
  static const Color telegramBlue = Color(0xFF0088CC);

  /// Messenger blue
  static const Color messengerBlue = Color(0xFF006AFF);

  // Canonical aliases used by legacy feature widgets.
  static const Color primary = primaryViolet;
  static const Color secondary = secondaryViolet;
  static const Color primaryDark = primaryHover;
  static const Color primary50 = Color(0xFFF1ECFF);
  static const Color primary100 = primaryLight;
  static const Color primary200 = Color(0xFFD6C7FD);
  static const Color primary300 = Color(0xFFB99BFA);
  static const Color primary400 = Color(0xFF936BF6);
  static const Color primary500 = primaryViolet;
  static const Color primary600 = primaryHover;
  static const Color primary700 = primaryActive;
  static const Color primary800 = Color(0xFF38118F);
  static const Color primary900 = Color(0xFF2B0B6B);

  static const Color success100 = Color(0xFFDDF8EA);
  static const Color success400 = Color(0xFF54D68D);
  static const Color success500 = success;
  static const Color warning500 = warning;
  static const Color error100 = Color(0xFFFDE7E8);
  static const Color error400 = Color(0xFFF07378);
  static const Color error500 = error;
  static const Color error900 = Color(0xFF7F1D24);

  static const Color backgroundPrimaryLight = whiteSurface;
  static const Color backgroundPrimaryDark = deepDark;
  static const Color surfaceLight = whiteSurface;
  static const Color surfaceDark = darkSurface;
  static const Color surfaceVariantLight = lightSurface;
  static const Color surfaceVariantDark = darkElevated;
  static const Color surfaceContainerHighestLight = Color(0xFFE6E4F0);
  static const Color surfaceContainerHighestDark = darkElevated;
  static const Color borderVariantLight = borderLight;
  static const Color borderVariantDark = borderDark;
  static const Color textTertiaryLight = textMutedLight;
  static const Color textTertiaryDark = textDisabledDark;

  static const Color white = Colors.white;
  static const Color card = whiteSurface;
  static const Color darkCard = darkElevated;
  static const Color darkBackground = deepDark;
  static const Color darkText = textPrimaryDark;
  static const Color heart = error;
  static const Color danger = error;
  static const Color onPrimary = Colors.white;
  static const Color onError = Colors.white;
  static const Color grayExtraLight = Color(0xFFF7F7FA);
  static const Color grayLight = Color(0xFFD7D5E1);
  static const Color gray = textMutedLight;
  static const Color grayDark = textSecondaryDark;
  static const Color shadowLight = Color(0x1F000000);
  static const Color shadowDark = Color(0x3D000000);
  static const LinearGradient premiumGradient = primaryGradient;

  static Color get primaryContainer => primary100;
  static Color get text => textPrimaryLight;
  static Color get textSecondary => textSecondaryLight;
  static Color get textMuted => textMutedLight;
  static Color get border => borderLight;
  static Color get background => lightBackground;
  static Color get surface => whiteSurface;
  static Color get shadow => shadowLight;

  // ==========================================================================
  // UTILITY METHODS
  // ==========================================================================

  /// Get the appropriate text primary color based on brightness
  static Color getTextPrimary(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? textPrimaryDark
        : textPrimaryLight;
  }

  /// Get the appropriate text secondary color based on brightness
  static Color getTextSecondary(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? textSecondaryDark
        : textSecondaryLight;
  }

  /// Get the appropriate text muted color based on brightness
  static Color getTextMuted(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? textMutedDark
        : textMutedLight;
  }

  /// Get the appropriate background color based on brightness
  static Color getBackground(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? deepDark
        : lightBackground;
  }

  /// Get the appropriate surface color based on brightness
  static Color getSurface(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? darkSurface
        : whiteSurface;
  }

  /// Get the appropriate border color based on brightness
  static Color getBorder(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? borderDark
        : borderLight;
  }
}

/// Legacy compatibility - Maps to PostgramColors
abstract final class PC {
  static const Color primary = PostgramColors.primaryViolet;
  static const Color secondary = PostgramColors.secondaryViolet;
  static const Color accent = PostgramColors.accentPurple;
  static const Color background = PostgramColors.lightBackground;
  static const Color surface = PostgramColors.whiteSurface;
  static const Color dark = PostgramColors.deepDark;
  static const Color success = PostgramColors.success;
  static const Color warning = PostgramColors.warning;
  static const Color error = PostgramColors.error;
  static const Color info = PostgramColors.info;
}
