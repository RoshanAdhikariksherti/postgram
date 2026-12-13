import 'package:flutter/material.dart';
import 'package:postgram/core/design_system/colors.dart';

/// ============================================================================
/// POSTGRAM BORDER SYSTEM
/// ============================================================================
///
/// Consistent border styles for modern social networking UI.
/// Inspired by: Telegram, WhatsApp, Instagram, Material Design
///
/// Design Principles:
/// - Use subtle borders for separation
/// - Avoid heavy borders
/// - Use brand colors sparingly for borders
/// - Prefer rounded corners for modern look
///
/// ============================================================================

/// Border system for Postgram
abstract final class PostgramBorders {
  // ==========================================================================
  // BORDER WIDTHS
  // ==========================================================================

  /// No border
  static const double none = 0.0;

  /// Hairline border (0.5px) - Most common
  static const double hairline = 0.5;

  /// Thin border (1px)
  static const double thin = 1.0;

  /// Standard border (1.5px)
  static const double standard = 1.5;

  /// Thick border (2px)
  static const double thick = 2.0;

  /// Extra thick border (3px)
  static const double extraThick = 3.0;

  // ==========================================================================
  // BORDER COLORS
  // ==========================================================================

  /// Get border color based on theme
  static Color getBorderColor(BuildContext context,
      {BorderColorType type = BorderColorType.standard}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    switch (type) {
      case BorderColorType.standard:
        return isDark ? PostgramColors.borderDark : PostgramColors.borderLight;
      case BorderColorType.primary:
        return PostgramColors.primaryViolet;
      case BorderColorType.secondary:
        return PostgramColors.secondaryViolet;
      case BorderColorType.accent:
        return PostgramColors.accentPurple;
      case BorderColorType.success:
        return PostgramColors.success;
      case BorderColorType.warning:
        return PostgramColors.warning;
      case BorderColorType.error:
        return PostgramColors.error;
      case BorderColorType.info:
        return PostgramColors.info;
    }
  }

  // ==========================================================================
  // BORDER RADIUS
  // ==========================================================================

  /// No radius (sharp corners)
  static const BorderRadius noneRadius = BorderRadius.zero;

  /// Small radius - For subtle rounding
  static const BorderRadius smallRadius =
      BorderRadius.all(Radius.circular(4.0));

  /// Standard radius - Most common (8px)
  static const BorderRadius standardRadius =
      BorderRadius.all(Radius.circular(8.0));

  /// Medium radius - For cards (12px)
  static const BorderRadius mediumRadius =
      BorderRadius.all(Radius.circular(12.0));

  /// Large radius - For large cards (16px)
  static const BorderRadius largeRadius =
      BorderRadius.all(Radius.circular(16.0));

  /// Extra large radius - For rounded containers (20px)
  static const BorderRadius xlargeRadius =
      BorderRadius.all(Radius.circular(20.0));

  /// Pill radius - Fully rounded (999px)
  static const BorderRadius pillRadius =
      BorderRadius.all(Radius.circular(999.0));

  /// Circle radius - For circular elements
  static const BorderRadius circleRadius =
      BorderRadius.all(Radius.circular(999.0));

  static const BorderRadius cardRadius = mediumRadius;
  static const BorderRadius small = smallRadius;
  static const BorderRadius medium = mediumRadius;
  static const BorderRadius large = largeRadius;
  static const BorderRadius xLarge = xlargeRadius;
  static const BorderRadius pill = pillRadius;

  // ==========================================================================
  // BORDER STYLES
  // ==========================================================================

  /// Standard subtle border for cards
  static BoxBorder get cardBorder => Border.all(
        color: PostgramColors.borderLight,
        width: hairline,
      );

  /// Dark theme card border
  static BoxBorder get darkCardBorder => Border.all(
        color: PostgramColors.borderDark,
        width: hairline,
      );

  /// Input field border
  static BoxBorder get inputBorder => Border.all(
        color: PostgramColors.borderLight,
        width: thin,
      );

  /// Focused input border
  static BoxBorder get inputFocusedBorder => Border.all(
        color: PostgramColors.primaryViolet,
        width: standard,
      );

  /// Error input border
  static BoxBorder get inputErrorBorder => Border.all(
        color: PostgramColors.error,
        width: standard,
      );

  /// Divider line
  static BoxBorder get dividerBorder => Border.all(
        color: PostgramColors.borderLight,
        width: hairline,
      );

  /// Dark theme divider
  static BoxBorder get darkDividerBorder => Border.all(
        color: PostgramColors.borderDark,
        width: hairline,
      );

  /// Button border
  static BoxBorder get buttonBorder => Border.all(
        color: PostgramColors.primaryViolet,
        width: standard,
      );

  /// Outline button border
  static BoxBorder get outlineButtonBorder => Border.all(
        color: PostgramColors.primaryViolet,
        width: thin,
      );

  // ==========================================================================
  // SOCIAL MEDIA INSPIRED BORDERS
  // ==========================================================================

  /// Instagram-like story border
  static BoxBorder get instagramStoryBorder => Border.all(
        color: PostgramColors.primaryViolet,
        width: thick,
      );

  /// WhatsApp-like chat bubble border
  static BoxBorder get whatsAppBubbleBorder => Border.all(
        color: PostgramColors.borderLight,
        width: hairline,
      );

  /// Telegram-like message border
  static BoxBorder get telegramMessageBorder => Border.all(
        color: Colors.transparent,
        width: none,
      );

  /// Twitter/Threads-like card border
  static BoxBorder get twitterCardBorder => Border.all(
        color: PostgramColors.borderLight,
        width: hairline,
      );

  // ==========================================================================
  // BORDER SIDES
  // ==========================================================================

  /// Only top border
  static Border get topBorder => const Border(
        top: BorderSide(
          color: PostgramColors.borderLight,
          width: hairline,
        ),
      );

  /// Only bottom border
  static Border get bottomBorder => const Border(
        bottom: BorderSide(
          color: PostgramColors.borderLight,
          width: hairline,
        ),
      );

  /// Only left border
  static Border get leftBorder => const Border(
        left: BorderSide(
          color: PostgramColors.borderLight,
          width: hairline,
        ),
      );

  /// Only right border
  static Border get rightBorder => const Border(
        right: BorderSide(
          color: PostgramColors.borderLight,
          width: hairline,
        ),
      );

  /// Top and bottom borders
  static Border get horizontalDivider => const Border(
        top: BorderSide(
          color: PostgramColors.borderLight,
          width: hairline,
        ),
        bottom: BorderSide(
          color: PostgramColors.borderLight,
          width: hairline,
        ),
      );

  /// Left and right borders
  static Border get verticalDivider => const Border(
        left: BorderSide(
          color: PostgramColors.borderLight,
          width: hairline,
        ),
        right: BorderSide(
          color: PostgramColors.borderLight,
          width: hairline,
        ),
      );

  // ==========================================================================
  // CUSTOM BORDERS
  // ==========================================================================

  /// Create a custom border with specific parameters
  static BoxBorder customBorder({
    Color? color,
    double width = hairline,
    BorderStyle style = BorderStyle.solid,
  }) {
    return Border.all(
      color: color ?? PostgramColors.borderLight,
      width: width,
      style: style,
    );
  }

  /// Create a border for a specific side
  static BorderSide customBorderSide({
    Color? color,
    double width = hairline,
    BorderStyle style = BorderStyle.solid,
  }) {
    return BorderSide(
      color: color ?? PostgramColors.borderLight,
      width: width,
      style: style,
    );
  }

  // ==========================================================================
  /// SOCIAL MEDIA BORDER PRESSETS
  // ==========================================================================

  /// Get border style for a specific social media app
  static BoxBorder fromSocialMedia(SocialMediaStyle style) {
    switch (style) {
      case SocialMediaStyle.instagram:
        return instagramStoryBorder;
      case SocialMediaStyle.whatsApp:
        return whatsAppBubbleBorder;
      case SocialMediaStyle.telegram:
        return telegramMessageBorder;
      case SocialMediaStyle.twitter:
        return twitterCardBorder;
      case SocialMediaStyle.messenger:
        return Border.all(
          color: PostgramColors.borderLight,
          width: hairline,
        );
    }
  }
}

/// Border color type enum
enum BorderColorType {
  standard,
  primary,
  secondary,
  accent,
  success,
  warning,
  error,
  info,
}

/// Social media style enum
enum SocialMediaStyle {
  instagram,
  whatsApp,
  telegram,
  twitter,
  messenger,
}

/// Legacy compatibility
abstract final class PB {
  static BorderRadius get none => PostgramBorders.noneRadius;
  static BorderRadius get small => PostgramBorders.smallRadius;
  static BorderRadius get standard => PostgramBorders.standardRadius;
  static BorderRadius get medium => PostgramBorders.mediumRadius;
  static BorderRadius get large => PostgramBorders.largeRadius;
  static BorderRadius get pill => PostgramBorders.pillRadius;
  static BorderRadius get circle => PostgramBorders.circleRadius;
}
