import 'package:flutter/material.dart';
import 'package:postgram/core/design_system/colors.dart';

/// ============================================================================
/// POSTGRAM SHADOW SYSTEM
/// ============================================================================
///
/// Subtle, elegant shadows for modern social networking UI.
/// Inspired by: Instagram, Telegram, WhatsApp, Material Design 3
///
/// Design Principles:
/// - Use subtle shadows for depth
/// - Avoid heavy shadows that look dated
/// - Shadows should be barely visible but provide hierarchy
/// - Dark mode uses different shadow colors
///
/// ============================================================================

/// Shadow system for Postgram
abstract final class PostgramShadows {
  // ==========================================================================
  // SHADOW LEVELS
  // ==========================================================================

  /// No shadow
  static const List<BoxShadow> none = [];

  /// Subtle shadow - For flat elements that need slight depth
  static List<BoxShadow> get subtle => [
        BoxShadow(
          color: PostgramColors.primaryViolet.withValues(alpha: 0.05),
          blurRadius: 2,
          offset: const Offset(0, 1),
        ),
      ];

  /// Small shadow - For slightly elevated elements
  static List<BoxShadow> get small => [
        BoxShadow(
          color: PostgramColors.primaryViolet.withValues(alpha: 0.08),
          blurRadius: 4,
          offset: const Offset(0, 1),
        ),
      ];

  /// Medium shadow - For cards and elevated surfaces
  static List<BoxShadow> get medium => [
        BoxShadow(
          color: PostgramColors.primaryViolet.withValues(alpha: 0.1),
          blurRadius: 8,
          offset: const Offset(0, 2),
        ),
      ];

  /// Large shadow - For floating elements and dialogs
  static List<BoxShadow> get large => [
        BoxShadow(
          color: PostgramColors.primaryViolet.withValues(alpha: 0.12),
          blurRadius: 16,
          offset: const Offset(0, 4),
        ),
      ];

  /// Extra large shadow - For modal sheets and popups
  static List<BoxShadow> get xlarge => [
        BoxShadow(
          color: PostgramColors.primaryViolet.withValues(alpha: 0.15),
          blurRadius: 24,
          offset: const Offset(0, 8),
        ),
      ];

  // ==========================================================================
  // SOCIAL MEDIA INSPIRED SHADOWS
  // ==========================================================================

  /// Instagram-like subtle shadow for cards
  static List<BoxShadow> get instagramCard => [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.05),
          blurRadius: 1,
          offset: const Offset(0, 1),
        ),
      ];

  /// Telegram-like shadow for message bubbles
  static List<BoxShadow> get telegramBubble => [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.08),
          blurRadius: 2,
          offset: const Offset(0, 1),
        ),
      ];

  /// WhatsApp-like shadow for chat cards
  static List<BoxShadow> get whatsAppCard => [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.1),
          blurRadius: 2,
          offset: const Offset(0, 0.5),
        ),
      ];

  /// Twitter/Threads-like elevated shadow
  static List<BoxShadow> get twitterElevated => [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.1),
          blurRadius: 4,
          offset: const Offset(0, 2),
        ),
      ];

  /// Messenger-like floating shadow
  static List<BoxShadow> get messengerFloating => [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.15),
          blurRadius: 8,
          offset: const Offset(0, 4),
        ),
      ];

  // ==========================================================================
  // DARK MODE SHADOWS
  // ==========================================================================

  /// Dark mode subtle shadow
  static List<BoxShadow> get darkSubtle => [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.2),
          blurRadius: 2,
          offset: const Offset(0, 1),
        ),
      ];

  /// Dark mode small shadow
  static List<BoxShadow> get darkSmall => [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.3),
          blurRadius: 4,
          offset: const Offset(0, 1),
        ),
      ];

  /// Dark mode medium shadow
  static List<BoxShadow> get darkMedium => [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.4),
          blurRadius: 8,
          offset: const Offset(0, 2),
        ),
      ];

  // ==========================================================================
  // VIOLET-TINTED SHADOWS (Brand Color)
  // ==========================================================================

  /// Violet-tinted subtle shadow for brand elements
  static List<BoxShadow> get violetSubtle => [
        BoxShadow(
          color: PostgramColors.primaryViolet.withValues(alpha: 0.15),
          blurRadius: 4,
          offset: const Offset(0, 2),
        ),
      ];

  /// Violet-tinted medium shadow for brand buttons
  static List<BoxShadow> get violetMedium => [
        BoxShadow(
          color: PostgramColors.primaryViolet.withValues(alpha: 0.2),
          blurRadius: 8,
          offset: const Offset(0, 4),
        ),
      ];

  /// Violet glow effect for active states
  static List<BoxShadow> get violetGlow => [
        BoxShadow(
          color: PostgramColors.primaryViolet.withValues(alpha: 0.3),
          blurRadius: 12,
          offset: const Offset(0, 0),
          spreadRadius: 2,
        ),
      ];

  // ==========================================================================
  // SPECIAL EFFECTS
  // ==========================================================================

  /// Inner shadow for pressed buttons
  static List<BoxShadow> get innerShadow => [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.1),
          blurRadius: 2,
          offset: const Offset(0, 0),
          spreadRadius: -1,
        ),
        BoxShadow(
          color: Colors.white.withValues(alpha: 0.5),
          blurRadius: 2,
          offset: const Offset(0, 0),
          spreadRadius: 1,
        ),
      ];

  /// Glow effect for notifications
  static List<BoxShadow> get glowNotification => [
        BoxShadow(
          color: PostgramColors.primaryViolet.withValues(alpha: 0.4),
          blurRadius: 16,
          offset: const Offset(0, 0),
          spreadRadius: 4,
        ),
      ];

  /// Story ring glow
  static List<BoxShadow> get storyGlow => [
        BoxShadow(
          color: PostgramColors.primaryViolet.withValues(alpha: 0.5),
          blurRadius: 8,
          offset: const Offset(0, 0),
          spreadRadius: 2,
        ),
      ];

  // ==========================================================================
  // UTILITY METHODS
  // ==========================================================================

  /// Get shadow based on theme
  static List<BoxShadow> getShadow(BuildContext context, ShadowLevel level) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    switch (level) {
      case ShadowLevel.none:
        return none;
      case ShadowLevel.subtle:
        return isDark ? darkSubtle : subtle;
      case ShadowLevel.small:
        return isDark ? darkSmall : small;
      case ShadowLevel.medium:
        return isDark ? darkMedium : medium;
      case ShadowLevel.large:
        return isDark ? darkMedium : large; // Dark mode uses less shadow
      case ShadowLevel.xlarge:
        return isDark ? darkMedium : xlarge;
      case ShadowLevel.brand:
        return violetSubtle;
    }
  }

  /// Get shadow by elevation level (0-5)
  static List<BoxShadow> fromElevation(BuildContext context, int elevation) {
    final levels = [none, subtle, small, medium, large, xlarge];
    return levels[(elevation).clamp(0, levels.length - 1)];
  }
}

/// Shadow level enum for type safety
enum ShadowLevel {
  none,
  subtle,
  small,
  medium,
  large,
  xlarge,
  brand,
}

/// Legacy compatibility
abstract final class PShadows {
  static List<BoxShadow> get none => PostgramShadows.none;
  static List<BoxShadow> get subtle => PostgramShadows.subtle;
  static List<BoxShadow> get small => PostgramShadows.small;
  static List<BoxShadow> get medium => PostgramShadows.medium;
}
