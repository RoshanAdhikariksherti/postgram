import 'package:flutter/material.dart';
import 'package:postgram/core/design_system/colors.dart';

export 'package:postgram/core/design_system/spacing.dart';

/// ============================================================================
/// POSTGRAM TYPOGRAPHY SYSTEM
/// ============================================================================
///
/// Modern sans-serif typography inspired by:
/// - Inter (primary)
/// - SF Pro (iOS)
/// - Roboto (Android)
/// - DMSans
///
/// Design Principles:
/// - Clear hierarchy between headings, body, captions
/// - Consistent letter spacing
/// - Appropriate line heights
/// - Readable on all screen sizes
///
/// ============================================================================

/// Typography scale for Postgram
abstract final class PostgramTypography {
  // ==========================================================================
  // FONT FAMILIES
  // ==========================================================================

  /// Primary font family
  static const String fontFamily = 'DMSans';

  /// Fallback fonts for different platforms
  static const List<String> fontFamilyFallback = [
    fontFamily,
    'Inter',
    'SF Pro',
    'Roboto',
    '-apple-system',
    'BlinkMacSystemFont',
    'Segoe UI',
    'Helvetica',
    'Arial',
    'sans-serif',
  ];

  /// Monospace font for code blocks
  static const String monoFontFamily = 'SF Mono';
  static const List<String> monoFontFamilyFallback = [
    'SF Mono',
    'Fira Code',
    'Menlo',
    'Monaco',
    'Consolas',
    'Courier New',
    'monospace',
  ];

  // ==========================================================================
  // FONT SIZES
  // ==========================================================================

  /// Display sizes
  static const double display1 = 32.0;
  static const double display2 = 28.0;
  static const double display3 = 24.0;

  /// Heading sizes
  static const double heading1 = 24.0; // Large heading
  static const double heading2 = 20.0; // Medium heading
  static const double heading3 = 18.0; // Small heading
  static const double heading4 = 16.0; // Section heading
  static const double heading5 = 14.0; // Subsection heading

  /// Body sizes
  static const double body = 15.5;
  static const double bodySize = 15.5;
  static const double bodyLargeSize = 17.0;
  static const double bodySmallSize = 14.0;

  /// Caption sizes
  static const double caption = 13.5;
  static const double captionSize = 13.5;
  static const double captionSmall = 12.0;
  static const double captionSmallSize = 12.0;

  /// Label sizes
  static const double labelLargeSize = 16.0;
  static const double label = 14.0;
  static const double labelSize = 14.0;
  static const double labelSmallSize = 11.0;

  /// Micro text
  static const double micro = 10.0;

  // ==========================================================================
  // FONT WEIGHTS
  // ==========================================================================

  static const FontWeight weightBlack = FontWeight.w900;
  static const FontWeight weightExtraBold = FontWeight.w800;
  static const FontWeight weightBold = FontWeight.w700;
  static const FontWeight weightSemiBold = FontWeight.w600;
  static const FontWeight weightMedium = FontWeight.w500;
  static const FontWeight weightRegular = FontWeight.w400;
  static const FontWeight weightLight = FontWeight.w300;
  static const FontWeight weightThin = FontWeight.w100;

  // Aliases for compatibility
  static const FontWeight fontWeightThin = FontWeight.w100;
  static const FontWeight fontWeightExtraLight = FontWeight.w200;
  static const FontWeight fontWeightLight = FontWeight.w300;
  static const FontWeight fontWeightRegular = FontWeight.w400;
  static const FontWeight fontWeightMedium = FontWeight.w500;
  static const FontWeight fontWeightSemiBold = FontWeight.w600;
  static const FontWeight fontWeightBold = FontWeight.w700;
  static const FontWeight fontWeightExtraBold = FontWeight.w800;
  static const FontWeight fontWeightBlack = FontWeight.w900;

  // ==========================================================================
  // LINE HEIGHTS
  // ==========================================================================

  static const double lineHeightTight = 1.1;
  static const double lineHeightSnug = 1.2;
  static const double lineHeightNormal = 1.3;
  static const double lineHeightRelaxed = 1.4;
  static const double lineHeightLoose = 1.5;

  // ==========================================================================
  // LETTER SPACING
  // ==========================================================================

  static const double letterSpacingTighter = -0.05;
  static const double letterSpacingTight = -0.5;
  static const double letterSpacingNormal = 0.0;
  static const double letterSpacingWide = 0.25;
  static const double letterSpacingWider = 0.5;
  static const double letterSpacingWidest = 1.0;

  // ==========================================================================
  // STATIC CONSTANT TEXT STYLES
  // ==========================================================================

  /// Display Large - 57/64/72 px
  static const TextStyle displayLarge = TextStyle(
    fontFamily: fontFamily,
    fontWeight: fontWeightBold,
    fontSize: 57,
    height: lineHeightTight,
    letterSpacing: letterSpacingTighter,
  );

  /// Display Medium - 45/52/60 px
  static const TextStyle displayMedium = TextStyle(
    fontFamily: fontFamily,
    fontWeight: fontWeightBold,
    fontSize: 45,
    height: lineHeightTight,
    letterSpacing: letterSpacingTighter,
  );

  /// Display Small - 36/40/48 px
  static const TextStyle displaySmall = TextStyle(
    fontFamily: fontFamily,
    fontWeight: fontWeightBold,
    fontSize: 36,
    height: lineHeightTight,
    letterSpacing: letterSpacingTighter,
  );

  /// Heading XL - 30/36/40 px
  static const TextStyle headingXLarge = TextStyle(
    fontFamily: fontFamily,
    fontWeight: fontWeightExtraBold,
    fontSize: 30,
    height: lineHeightSnug,
    letterSpacing: letterSpacingTighter,
  );

  /// Heading Large - 24/28/32 px
  static const TextStyle headingLarge = TextStyle(
    fontFamily: fontFamily,
    fontWeight: fontWeightBold,
    fontSize: 24,
    height: lineHeightSnug,
    letterSpacing: letterSpacingTighter,
  );

  /// Heading Medium - 20/24/28 px
  static const TextStyle headingMedium = TextStyle(
    fontFamily: fontFamily,
    fontWeight: fontWeightSemiBold,
    fontSize: 20,
    height: lineHeightSnug,
    letterSpacing: letterSpacingTight,
  );

  /// Heading Small - 18/22/26 px
  static const TextStyle headingSmall = TextStyle(
    fontFamily: fontFamily,
    fontWeight: fontWeightSemiBold,
    fontSize: 18,
    height: lineHeightSnug,
    letterSpacing: letterSpacingTight,
  );

  /// Heading X-Small - 16/20/24 px
  static const TextStyle headingXSmall = TextStyle(
    fontFamily: fontFamily,
    fontWeight: fontWeightSemiBold,
    fontSize: 16,
    height: lineHeightSnug,
    letterSpacing: letterSpacingTight,
  );

  /// Body Large
  static const TextStyle bodyLarge = TextStyle(
    fontFamily: fontFamily,
    fontWeight: fontWeightRegular,
    fontSize: 16,
    height: lineHeightNormal,
    letterSpacing: letterSpacingNormal,
  );

  /// Body Medium
  static const TextStyle bodyMedium = TextStyle(
    fontFamily: fontFamily,
    fontWeight: fontWeightRegular,
    fontSize: 14,
    height: lineHeightNormal,
    letterSpacing: letterSpacingNormal,
  );

  /// Body Small
  static const TextStyle bodySmall = TextStyle(
    fontFamily: fontFamily,
    fontWeight: fontWeightRegular,
    fontSize: 12,
    height: lineHeightNormal,
    letterSpacing: letterSpacingNormal,
  );

  /// Label Large
  static const TextStyle labelLarge = TextStyle(
    fontFamily: fontFamily,
    fontWeight: fontWeightSemiBold,
    fontSize: 14,
    height: lineHeightSnug,
    letterSpacing: letterSpacingTight,
  );

  /// Label Medium
  static const TextStyle labelMedium = TextStyle(
    fontFamily: fontFamily,
    fontWeight: fontWeightSemiBold,
    fontSize: 12,
    height: lineHeightSnug,
    letterSpacing: letterSpacingTight,
  );

  /// Label Small
  static const TextStyle labelSmall = TextStyle(
    fontFamily: fontFamily,
    fontWeight: fontWeightSemiBold,
    fontSize: 11,
    height: lineHeightSnug,
    letterSpacing: letterSpacingTight,
  );

  /// Button Text Large
  static const TextStyle buttonTextLarge = TextStyle(
    fontFamily: fontFamily,
    fontWeight: fontWeightSemiBold,
    fontSize: 16,
    height: lineHeightSnug,
    letterSpacing: letterSpacingTight,
  );

  /// Button Text Medium
  static const TextStyle buttonTextMedium = TextStyle(
    fontFamily: fontFamily,
    fontWeight: fontWeightSemiBold,
    fontSize: 14,
    height: lineHeightSnug,
    letterSpacing: letterSpacingTight,
  );

  /// Button Text Small
  static const TextStyle buttonTextSmall = TextStyle(
    fontFamily: fontFamily,
    fontWeight: fontWeightSemiBold,
    fontSize: 12,
    height: lineHeightSnug,
    letterSpacing: letterSpacingTight,
  );

  /// Badge Text
  static const TextStyle badgeText = TextStyle(
    fontFamily: fontFamily,
    fontWeight: fontWeightMedium,
    fontSize: 10,
    height: lineHeightSnug,
    letterSpacing: letterSpacingTight,
  );

  /// Tab Label
  static const TextStyle tabLabel = TextStyle(
    fontFamily: fontFamily,
    fontWeight: fontWeightMedium,
    fontSize: 14,
    height: lineHeightSnug,
    letterSpacing: letterSpacingTight,
  );

  /// Caption TextStyle
  static const TextStyle captionTextStyle = TextStyle(
    fontFamily: fontFamily,
    fontWeight: fontWeightRegular,
    fontSize: 12,
    height: lineHeightSnug,
    letterSpacing: letterSpacingTight,
  );

  /// Overline
  static const TextStyle overline = TextStyle(
    fontFamily: fontFamily,
    fontWeight: fontWeightSemiBold,
    fontSize: 10,
    height: lineHeightSnug,
    letterSpacing: letterSpacingWide,
    textBaseline: TextBaseline.alphabetic,
  );

  /// Code
  static const TextStyle code = TextStyle(
    fontFamily: monoFontFamily,
    fontFamilyFallback: monoFontFamilyFallback,
    fontWeight: fontWeightRegular,
    fontSize: 14,
    height: lineHeightNormal,
    letterSpacing: letterSpacingNormal,
  );

  /// Code Small
  static const TextStyle codeSmall = TextStyle(
    fontFamily: monoFontFamily,
    fontFamilyFallback: monoFontFamilyFallback,
    fontWeight: fontWeightRegular,
    fontSize: 12,
    height: lineHeightNormal,
    letterSpacing: letterSpacingNormal,
  );

  /// Placeholder
  static const TextStyle placeholder = TextStyle(
    fontFamily: fontFamily,
    fontWeight: fontWeightRegular,
    fontSize: 14,
    height: lineHeightNormal,
    letterSpacing: letterSpacingNormal,
    fontStyle: FontStyle.italic,
    color: Color(0xFF9CA3AF),
  );

  /// Placeholder Small
  static const TextStyle placeholderSmall = TextStyle(
    fontFamily: fontFamily,
    fontWeight: fontWeightRegular,
    fontSize: 12,
    height: lineHeightNormal,
    letterSpacing: letterSpacingNormal,
    fontStyle: FontStyle.italic,
    color: Color(0xFF9CA3AF),
  );

  // ==========================================================================
  // CONTEXT-AWARE TEXT STYLE METHODS
  // ==========================================================================

  // Display styles
  static TextStyle display1Style(BuildContext context, {Color? color}) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: display1,
      fontWeight: weightBold,
      height: lineHeightSnug,
      letterSpacing: letterSpacingTight,
      color: color ?? PostgramColors.getTextPrimary(context),
    );
  }

  static TextStyle display2Style(BuildContext context, {Color? color}) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: display2,
      fontWeight: weightBold,
      height: lineHeightSnug,
      letterSpacing: letterSpacingTight,
      color: color ?? PostgramColors.getTextPrimary(context),
    );
  }

  // Heading styles
  static TextStyle heading1Style(BuildContext context, {Color? color}) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: heading1,
      fontWeight: weightBold,
      height: lineHeightNormal,
      letterSpacing: letterSpacingTight,
      color: color ?? PostgramColors.getTextPrimary(context),
    );
  }

  static TextStyle heading2Style(BuildContext context, {Color? color}) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: heading2,
      fontWeight: weightSemiBold,
      height: lineHeightNormal,
      letterSpacing: letterSpacingTight,
      color: color ?? PostgramColors.getTextPrimary(context),
    );
  }

  static TextStyle heading3Style(BuildContext context, {Color? color}) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: heading3,
      fontWeight: weightSemiBold,
      height: lineHeightNormal,
      color: color ?? PostgramColors.getTextPrimary(context),
    );
  }

  static TextStyle heading4Style(BuildContext context, {Color? color}) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: heading4,
      fontWeight: weightSemiBold,
      height: lineHeightRelaxed,
      color: color ?? PostgramColors.getTextPrimary(context),
    );
  }

  // Body styles
  static TextStyle bodyLargeStyle(BuildContext context, {Color? color}) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: bodyLargeSize,
      fontWeight: weightRegular,
      height: lineHeightRelaxed,
      letterSpacing: letterSpacingWide,
      color: color ?? PostgramColors.getTextPrimary(context),
    );
  }

  static TextStyle bodyStyle(BuildContext context, {Color? color}) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: bodySize,
      fontWeight: weightRegular,
      height: lineHeightLoose,
      letterSpacing: letterSpacingWide,
      color: color ?? PostgramColors.getTextPrimary(context),
    );
  }

  static TextStyle bodySmallStyle(BuildContext context, {Color? color}) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: bodySmallSize,
      fontWeight: weightRegular,
      height: lineHeightRelaxed,
      letterSpacing: letterSpacingWide,
      color: color ?? PostgramColors.getTextSecondary(context),
    );
  }

  // Caption styles
  static TextStyle captionStyle(BuildContext context, {Color? color}) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: captionSize,
      fontWeight: weightRegular,
      height: lineHeightRelaxed,
      letterSpacing: letterSpacingWide,
      color: color ?? PostgramColors.getTextSecondary(context),
    );
  }

  static TextStyle captionSmallStyle(BuildContext context, {Color? color}) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: captionSmallSize,
      fontWeight: weightRegular,
      height: lineHeightRelaxed,
      letterSpacing: letterSpacingWide,
      color: color ?? PostgramColors.getTextMuted(context),
    );
  }

  // Label styles
  static TextStyle labelLargeStyle(BuildContext context, {Color? color}) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: labelLargeSize,
      fontWeight: weightSemiBold,
      height: lineHeightRelaxed,
      letterSpacing: letterSpacingWider,
      color: color ?? PostgramColors.getTextPrimary(context),
    );
  }

  static TextStyle labelStyle(BuildContext context, {Color? color}) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: labelSize,
      fontWeight: weightMedium,
      height: lineHeightRelaxed,
      letterSpacing: letterSpacingWider,
      color: color ?? PostgramColors.getTextPrimary(context),
    );
  }

  static TextStyle labelSmallStyle(BuildContext context, {Color? color}) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: labelSmallSize,
      fontWeight: weightMedium,
      height: lineHeightNormal,
      letterSpacing: letterSpacingWider,
      color: color ?? PostgramColors.getTextSecondary(context),
    );
  }

  // Button styles
  static TextStyle buttonLargeStyle(BuildContext context, {Color? color}) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: labelLargeSize,
      fontWeight: weightSemiBold,
      height: lineHeightRelaxed,
      letterSpacing: letterSpacingWider,
      color: color ?? Colors.white,
    );
  }

  static TextStyle buttonStyle(BuildContext context, {Color? color}) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: labelSize,
      fontWeight: weightSemiBold,
      height: lineHeightRelaxed,
      letterSpacing: letterSpacingWider,
      color: color ?? Colors.white,
    );
  }

  static TextStyle buttonSmallStyle(BuildContext context, {Color? color}) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: labelSmallSize,
      fontWeight: weightSemiBold,
      height: lineHeightNormal,
      letterSpacing: letterSpacingWider,
      color: color ?? Colors.white,
    );
  }

  // Input styles
  static TextStyle inputStyle(BuildContext context, {Color? color}) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: bodySize,
      fontWeight: weightRegular,
      height: lineHeightRelaxed,
      letterSpacing: letterSpacingWide,
      color: color ?? PostgramColors.getTextPrimary(context),
    );
  }

  static TextStyle inputLabelStyle(BuildContext context, {Color? color}) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: labelSmallSize,
      fontWeight: weightMedium,
      height: lineHeightNormal,
      letterSpacing: letterSpacingWider,
      color: color ?? PostgramColors.getTextSecondary(context),
    );
  }

  static TextStyle inputHintStyle(BuildContext context, {Color? color}) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: bodySize,
      fontWeight: weightRegular,
      height: lineHeightRelaxed,
      letterSpacing: letterSpacingWide,
      color: color ?? PostgramColors.getTextMuted(context),
    );
  }

  // Social media inspired styles
  static TextStyle socialHandleStyle(BuildContext context, {Color? color}) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: bodySize,
      fontWeight: weightMedium,
      height: lineHeightNormal,
      letterSpacing: letterSpacingWide,
      color: color ?? PostgramColors.primaryViolet,
    );
  }

  static TextStyle timestampStyle(BuildContext context, {Color? color}) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: captionSmallSize,
      fontWeight: weightRegular,
      height: lineHeightNormal,
      letterSpacing: letterSpacingWide,
      color: color ?? PostgramColors.getTextMuted(context),
    );
  }

  static TextStyle usernameStyle(BuildContext context, {Color? color}) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: bodySize,
      fontWeight: weightSemiBold,
      height: lineHeightNormal,
      color: color ?? PostgramColors.getTextPrimary(context),
    );
  }

  static TextStyle messageTextStyle(BuildContext context, {Color? color}) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: bodySize,
      fontWeight: weightRegular,
      height: lineHeightLoose,
      letterSpacing: letterSpacingWide,
      color: color ?? PostgramColors.getTextPrimary(context),
    );
  }

  static TextStyle chatBubbleStyle(BuildContext context, {Color? color}) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: bodySize,
      fontWeight: weightRegular,
      height: lineHeightRelaxed,
      color: color ?? PostgramColors.getTextPrimary(context),
    );
  }

  // Utility styles
  static TextStyle ellipsisStyle(BuildContext context,
      {Color? color, int maxLines = 1}) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: bodySize,
      fontWeight: weightRegular,
      height: lineHeightRelaxed,
      letterSpacing: letterSpacingWide,
      color: color ?? PostgramColors.getTextPrimary(context),
      overflow: TextOverflow.ellipsis,
    );
  }

  static TextStyle titleCaseStyle(BuildContext context, {Color? color}) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: bodySize,
      fontWeight: weightMedium,
      height: lineHeightNormal,
      letterSpacing: letterSpacingWide,
      color: color ?? PostgramColors.getTextPrimary(context),
    );
  }

  static TextStyle uppercaseLabelStyle(BuildContext context, {Color? color}) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: captionSmallSize,
      fontWeight: weightSemiBold,
      height: lineHeightNormal,
      letterSpacing: letterSpacingWidest,
      color: color ?? PostgramColors.getTextMuted(context),
    );
  }

  /// Get text style from theme role
  static TextStyle fromTextThemeRole(BuildContext context, TextThemeRole role) {
    final theme = Theme.of(context).textTheme;

    switch (role) {
      case TextThemeRole.displayLarge:
        return theme.displayLarge ?? displayLarge;
      case TextThemeRole.displayMedium:
        return theme.displayMedium ?? displayMedium;
      case TextThemeRole.displaySmall:
        return theme.displaySmall ?? displaySmall;
      case TextThemeRole.headlineLarge:
        return theme.headlineLarge ?? headingXLarge;
      case TextThemeRole.headlineMedium:
        return theme.headlineMedium ?? headingLarge;
      case TextThemeRole.headlineSmall:
        return theme.headlineSmall ?? headingMedium;
      case TextThemeRole.titleLarge:
        return theme.titleLarge ?? headingSmall;
      case TextThemeRole.titleMedium:
        return theme.titleMedium ?? headingXSmall;
      case TextThemeRole.titleSmall:
        return theme.titleSmall ?? labelLarge;
      case TextThemeRole.bodyLarge:
        return theme.bodyLarge ?? bodyLarge;
      case TextThemeRole.bodyMedium:
        return theme.bodyMedium ?? bodyMedium;
      case TextThemeRole.bodySmall:
        return theme.bodySmall ?? bodySmall;
      case TextThemeRole.labelLarge:
        return theme.labelLarge ?? labelLarge;
      case TextThemeRole.labelMedium:
        return theme.labelMedium ?? labelMedium;
      case TextThemeRole.labelSmall:
        return theme.labelSmall ?? labelSmall;
    }
  }
}

// ===========================================================================
// TEXT THEME ROLE ENUM
// ===========================================================================

enum TextThemeRole {
  displayLarge,
  displayMedium,
  displaySmall,
  headlineLarge,
  headlineMedium,
  headlineSmall,
  titleLarge,
  titleMedium,
  titleSmall,
  bodyLarge,
  bodyMedium,
  bodySmall,
  labelLarge,
  labelMedium,
  labelSmall,
}

// ===========================================================================
// TEXT STYLE EXTENSIONS
// ===========================================================================

extension PostgramTextStyleExtensions on TextStyle {
  TextStyle get primary => copyWith(color: const Color(0xFF6366F1));
  TextStyle get secondary => copyWith(color: const Color(0xFF8B5CF6));
  TextStyle get success => copyWith(color: const Color(0xFF10B981));
  TextStyle get warning => copyWith(color: const Color(0xFFF59E0B));
  TextStyle get error => copyWith(color: const Color(0xFFEF4444));
  TextStyle get muted => copyWith(color: const Color(0xFF9CA3AF));
  TextStyle get bold => copyWith(fontWeight: FontWeight.bold);
  TextStyle get semiBold => copyWith(fontWeight: FontWeight.w600);
  TextStyle get medium => copyWith(fontWeight: FontWeight.w500);
  TextStyle get italic => copyWith(fontStyle: FontStyle.italic);
  TextStyle get underline => copyWith(decoration: TextDecoration.underline);
  TextStyle get strikethrough => copyWith(
        decoration: TextDecoration.lineThrough,
      );

  TextStyle withSize(double size) => copyWith(fontSize: size);
  TextStyle withColor(Color color) => copyWith(color: color);
  TextStyle withWeight(FontWeight weight) => copyWith(fontWeight: weight);
  TextStyle withHeight(double height) => copyWith(height: height);
  TextStyle withLetterSpacing(double spacing) => copyWith(
        letterSpacing: spacing,
      );

  TextStyle mergeWith(TextStyle other) => copyWith(
        fontFamily: other.fontFamily,
        fontSize: other.fontSize,
        fontWeight: other.fontWeight,
        fontStyle: other.fontStyle,
        letterSpacing: other.letterSpacing,
        wordSpacing: other.wordSpacing,
        textBaseline: other.textBaseline,
        height: other.height,
        locale: other.locale,
        backgroundColor: other.backgroundColor,
        color: other.color,
        decoration: other.decoration,
        decorationColor: other.decorationColor,
        decorationStyle: other.decorationStyle,
        decorationThickness: other.decorationThickness,
        shadows: other.shadows,
        fontFeatures: other.fontFeatures,
        fontVariations: other.fontVariations,
      );
}

/// Legacy compatibility
abstract final class PT {
  static TextStyle h1(BuildContext context) =>
      PostgramTypography.heading1Style(context);
  static TextStyle h2(BuildContext context) =>
      PostgramTypography.heading2Style(context);
  static TextStyle h3(BuildContext context) =>
      PostgramTypography.heading3Style(context);
  static TextStyle body(BuildContext context) =>
      PostgramTypography.bodyStyle(context);
  static TextStyle caption(BuildContext context) =>
      PostgramTypography.captionStyle(context);
  static TextStyle label(BuildContext context) =>
      PostgramTypography.labelStyle(context);
  static TextStyle button(BuildContext context) =>
      PostgramTypography.buttonStyle(context);
}
