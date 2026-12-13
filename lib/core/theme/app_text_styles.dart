import 'package:flutter/material.dart';
import 'package:postgram/core/theme/app_colors.dart';

/// Postgram Typography System
///
/// Uses a modern sans-serif font (Inter, SF Pro equivalent)
/// with clear hierarchy for headings, body, captions, and labels.
///
/// All styles are designed to work with both light and dark themes.
abstract final class AppTextStyles {
  // ── Display Styles ───────────────────────────────────────────────────

  /// Large display text for hero sections
  static const TextStyle display1 = TextStyle(
    fontFamily: 'DMSans',
    fontSize: 32,
    fontWeight: FontWeight.w700,
    height: 1.2,
    letterSpacing: -0.5,
  );

  /// Medium display text
  static const TextStyle display2 = TextStyle(
    fontFamily: 'DMSans',
    fontSize: 28,
    fontWeight: FontWeight.w700,
    height: 1.2,
    letterSpacing: -0.3,
  );

  // ── Heading Styles ───────────────────────────────────────────────────

  /// Primary heading - used for screen titles
  static const TextStyle heading1 = TextStyle(
    fontFamily: 'DMSans',
    fontSize: 24,
    fontWeight: FontWeight.w700,
    height: 1.3,
    letterSpacing: -0.2,
  );

  /// Secondary heading
  static const TextStyle heading2 = TextStyle(
    fontFamily: 'DMSans',
    fontSize: 20,
    fontWeight: FontWeight.w600,
    height: 1.3,
    letterSpacing: -0.1,
  );

  /// Tertiary heading
  static const TextStyle heading3 = TextStyle(
    fontFamily: 'DMSans',
    fontSize: 18,
    fontWeight: FontWeight.w600,
    height: 1.3,
  );

  /// Section heading
  static const TextStyle heading4 = TextStyle(
    fontFamily: 'DMSans',
    fontSize: 16,
    fontWeight: FontWeight.w600,
    height: 1.4,
  );

  // ── Body Styles ─────────────────────────────────────────────────────

  /// Primary body text
  static const TextStyle bodyLarge = TextStyle(
    fontFamily: 'DMSans',
    fontSize: 17,
    fontWeight: FontWeight.w400,
    height: 1.5,
    letterSpacing: 0.1,
  );

  /// Standard body text
  static const TextStyle bodyMedium = TextStyle(
    fontFamily: 'DMSans',
    fontSize: 15.5,
    fontWeight: FontWeight.w400,
    height: 1.5,
    letterSpacing: 0.2,
  );

  /// Small body text
  static const TextStyle bodySmall = TextStyle(
    fontFamily: 'DMSans',
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 1.4,
    letterSpacing: 0.2,
  );

  // ── Caption Styles ──────────────────────────────────────────────────

  /// Standard caption
  static const TextStyle caption = TextStyle(
    fontFamily: 'DMSans',
    fontSize: 13.5,
    fontWeight: FontWeight.w400,
    height: 1.4,
    letterSpacing: 0.3,
  );

  /// Small caption
  static const TextStyle captionSmall = TextStyle(
    fontFamily: 'DMSans',
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 1.4,
    letterSpacing: 0.4,
  );

  // ── Label Styles ─────────────────────────────────────────────────────

  /// Button labels
  static const TextStyle labelLarge = TextStyle(
    fontFamily: 'DMSans',
    fontSize: 16,
    fontWeight: FontWeight.w600,
    height: 1.4,
    letterSpacing: 0.5,
  );

  /// Small labels
  static const TextStyle labelMedium = TextStyle(
    fontFamily: 'DMSans',
    fontSize: 14,
    fontWeight: FontWeight.w500,
    height: 1.4,
    letterSpacing: 0.5,
  );

  /// Tiny labels
  static const TextStyle labelSmall = TextStyle(
    fontFamily: 'DMSans',
    fontSize: 11,
    fontWeight: FontWeight.w500,
    height: 1.3,
    letterSpacing: 0.5,
  );

  // ── Utility Styles ───────────────────────────────────────────────────

  /// For timestamps and meta text
  static const TextStyle metaText = TextStyle(
    fontFamily: 'DMSans',
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 1.4,
    letterSpacing: 0.2,
  );

  /// For subtitles
  static const TextStyle subtitle = TextStyle(
    fontFamily: 'DMSans',
    fontSize: 15,
    fontWeight: FontWeight.w500,
    height: 1.4,
    letterSpacing: 0.1,
  );

  // ── Helper Methods ───────────────────────────────────────────────────

  /// Returns appropriate text style for light theme
  static TextStyle getBodyMediumLight() {
    return bodyMedium.copyWith(
      color: AppColors.textPrimaryLight,
    );
  }

  /// Returns appropriate text style for dark theme
  static TextStyle getBodyMediumDark() {
    return bodyMedium.copyWith(
      color: AppColors.textPrimaryDark,
    );
  }

  /// Returns heading style with brand color
  static TextStyle getHeading1Brand() {
    return heading1.copyWith(
      color: AppColors.primaryViolet,
    );
  }
}
