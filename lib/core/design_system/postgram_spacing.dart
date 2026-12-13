/// Postgram Spacing System
///
/// Centralized spacing definitions based on 8px base grid.
/// Ensures consistent spacing across all screens and components.
///
/// Design System Documentation: POSTGRAM_DESIGN_SYSTEM.md

import 'package:flutter/material.dart';

/// Postgram Spacing System
///
/// All spacing values are multiples of 4px for consistent alignment.
/// Use these constants instead of hardcoded values.
class PostgramSpacing {
  // ===========================================================================
  // MICRO SPACING (2px increments)
  // ===========================================================================

  /// 0px - Zero spacing
  static const double space0 = 0;

  /// 2px - Micro spacing for tight layouts
  static const double space0_5 = 2;

  // ===========================================================================
  // LAYOUT & COMPONENT SPACING CONVENIENCE ALIASES
  // ===========================================================================

  /// Standard screen horizontal padding (16px)
  static const double screenPaddingHorizontal = 16;

  /// Standard screen vertical padding (16px)
  static const double screenPaddingVertical = 16;

  /// Standard App Bar height (56px)
  static const double appBarHeight = 56;

  /// Standard Bottom Navigation Bar height (64px)
  static const double bottomNavHeight = 64;

  /// Semantic size aliases
  static const double micro = space0_5;
  static const double extraSmall = space1;
  static const double xSmall = space1;
  static const double small = space2;
  static const double medium = space4;
  static const double large = space6;
  static const double xLarge = space8;
  static const double xxLarge = space10;
  static const double screenMargin = 16.0;

  // ===========================================================================
  // SMALL SPACING (4px base grid)
  // ===========================================================================

  /// 4px - Compact spacing
  static const double space1 = 4;

  /// 6px - Small spacing
  static const double space1_5 = 6;

  /// 8px - Standard spacing unit (base grid)
  static const double space2 = 8;

  /// 10px - Medium-small spacing
  static const double space2_5 = 10;

  // ===========================================================================
  // MEDIUM SPACING (12-20px)
  // ===========================================================================

  /// 12px - Default spacing
  static const double space3 = 12;

  /// 14px - Medium-small spacing
  static const double space3_5 = 14;

  /// 16px - Standard spacing (most common)
  static const double space4 = 16;

  /// 18px - Medium spacing
  static const double space4_5 = 18;

  /// 20px - Comfortable spacing
  static const double space5 = 20;

  // ===========================================================================
  // LARGE SPACING (24-40px)
  // ===========================================================================

  /// 24px - Section spacing
  static const double space6 = 24;

  /// 28px - Large spacing
  static const double space7 = 28;

  /// 32px - Extra large spacing
  static const double space8 = 32;

  /// 36px - XL spacing
  static const double space9 = 36;

  /// 40px - XXL spacing
  static const double space10 = 40;

  // ===========================================================================
  // EXTRA LARGE SPACING (44-96px)
  // ===========================================================================

  /// 44px - Section spacing
  static const double space11 = 44;

  /// 48px - Large section spacing
  static const double space12 = 48;

  /// 52px - Extra spacing
  static const double space13 = 52;

  /// 56px - Hero spacing
  static const double space14 = 56;

  /// 60px - Large hero spacing
  static const double space15 = 60;

  /// 64px - Page margins
  static const double space16 = 64;

  /// 72px - Large margins
  static const double space18 = 72;

  /// 80px - Extra large margins
  static const double space20 = 80;

  /// 88px - Section margins
  static const double space22 = 88;

  /// 96px - Maximum spacing
  static const double space24 = 96;

  // ===========================================================================
  // EDGE INSETS (for padding/margin)
  // ===========================================================================

  /// No inset
  static const EdgeInsetsGeometry inset0 = EdgeInsets.zero;

  /// All sides: 4px
  static const EdgeInsetsGeometry inset1 = EdgeInsets.all(space1);

  /// All sides: 8px
  static const EdgeInsetsGeometry inset2 = EdgeInsets.all(space2);

  /// All sides: 12px
  static const EdgeInsetsGeometry inset3 = EdgeInsets.all(space3);

  /// All sides: 16px
  static const EdgeInsetsGeometry inset4 = EdgeInsets.all(space4);

  /// All sides: 20px
  static const EdgeInsetsGeometry inset5 = EdgeInsets.all(space5);

  /// All sides: 24px
  static const EdgeInsetsGeometry inset6 = EdgeInsets.all(space6);

  /// All sides: 32px
  static const EdgeInsetsGeometry inset8 = EdgeInsets.all(space8);

  // ===========================================================================
  // SYMMETRIC INSETS
  // ===========================================================================

  /// Horizontal: 8px, Vertical: 4px
  static const EdgeInsetsGeometry insetH2V1 = EdgeInsets.symmetric(
    horizontal: space2,
    vertical: space1,
  );

  /// Horizontal: 12px, Vertical: 8px
  static const EdgeInsetsGeometry insetH3V2 = EdgeInsets.symmetric(
    horizontal: space3,
    vertical: space2,
  );

  /// Horizontal: 16px, Vertical: 8px
  static const EdgeInsetsGeometry insetH4V2 = EdgeInsets.symmetric(
    horizontal: space4,
    vertical: space2,
  );

  /// Horizontal: 16px, Vertical: 12px
  static const EdgeInsetsGeometry insetH4V3 = EdgeInsets.symmetric(
    horizontal: space4,
    vertical: space3,
  );

  /// Horizontal: 16px, Vertical: 16px
  static const EdgeInsetsGeometry insetH4V4 = EdgeInsets.symmetric(
    horizontal: space4,
    vertical: space4,
  );

  /// Horizontal: 20px, Vertical: 12px
  static const EdgeInsetsGeometry insetH5V3 = EdgeInsets.symmetric(
    horizontal: space5,
    vertical: space3,
  );

  /// Horizontal: 20px, Vertical: 16px
  static const EdgeInsetsGeometry insetH5V4 = EdgeInsets.symmetric(
    horizontal: space5,
    vertical: space4,
  );

  /// Horizontal: 24px, Vertical: 16px
  static const EdgeInsetsGeometry insetH6V4 = EdgeInsets.symmetric(
    horizontal: space6,
    vertical: space4,
  );

  // ===========================================================================
  // ONLY INSETS (one side)
  // ===========================================================================

  /// Top: 4px
  static const EdgeInsetsGeometry insetT1 = EdgeInsets.only(top: space1);

  /// Top: 8px
  static const EdgeInsetsGeometry insetT2 = EdgeInsets.only(top: space2);

  /// Top: 12px
  static const EdgeInsetsGeometry insetT3 = EdgeInsets.only(top: space3);

  /// Top: 16px
  static const EdgeInsetsGeometry insetT4 = EdgeInsets.only(top: space4);

  /// Top: 20px
  static const EdgeInsetsGeometry insetT5 = EdgeInsets.only(top: space5);

  /// Top: 24px
  static const EdgeInsetsGeometry insetT6 = EdgeInsets.only(top: space6);

  /// Bottom: 4px
  static const EdgeInsetsGeometry insetB1 = EdgeInsets.only(bottom: space1);

  /// Bottom: 8px
  static const EdgeInsetsGeometry insetB2 = EdgeInsets.only(bottom: space2);

  /// Bottom: 12px
  static const EdgeInsetsGeometry insetB3 = EdgeInsets.only(bottom: space3);

  /// Bottom: 16px
  static const EdgeInsetsGeometry insetB4 = EdgeInsets.only(bottom: space4);

  /// Bottom: 20px
  static const EdgeInsetsGeometry insetB5 = EdgeInsets.only(bottom: space5);

  /// Bottom: 24px
  static const EdgeInsetsGeometry insetB6 = EdgeInsets.only(bottom: space6);

  /// Left: 4px
  static const EdgeInsetsGeometry insetL1 = EdgeInsets.only(left: space1);

  /// Left: 8px
  static const EdgeInsetsGeometry insetL2 = EdgeInsets.only(left: space2);

  /// Left: 12px
  static const EdgeInsetsGeometry insetL3 = EdgeInsets.only(left: space3);

  /// Left: 16px
  static const EdgeInsetsGeometry insetL4 = EdgeInsets.only(left: space4);

  /// Left: 20px
  static const EdgeInsetsGeometry insetL5 = EdgeInsets.only(left: space5);

  /// Left: 24px
  static const EdgeInsetsGeometry insetL6 = EdgeInsets.only(left: space6);

  /// Right: 4px
  static const EdgeInsetsGeometry insetR1 = EdgeInsets.only(right: space1);

  /// Right: 8px
  static const EdgeInsetsGeometry insetR2 = EdgeInsets.only(right: space2);

  /// Right: 12px
  static const EdgeInsetsGeometry insetR3 = EdgeInsets.only(right: space3);

  /// Right: 16px
  static const EdgeInsetsGeometry insetR4 = EdgeInsets.only(right: space4);

  /// Right: 20px
  static const EdgeInsetsGeometry insetR5 = EdgeInsets.only(right: space5);

  /// Right: 24px
  static const EdgeInsetsGeometry insetR6 = EdgeInsets.only(right: space6);

  // ===========================================================================
  // RESPONSIVE BREAKPOINTS
  // ===========================================================================

  /// Extra small screens (mobile portrait)
  static const double breakpointXS = 0;

  /// Small screens (mobile landscape)
  static const double breakpointSM = 640;

  /// Medium screens (tablet portrait)
  static const double breakpointMD = 768;

  /// Large screens (tablet landscape / small desktop)
  static const double breakpointLG = 1024;

  /// Extra large screens (desktop)
  static const double breakpointXL = 1280;

  /// 2XL screens (large desktop)
  static const double breakpoint2XL = 1536;

  // ===========================================================================
  // CONTENT WIDTH CONSTRAINTS
  // ===========================================================================

  /// Maximum width for mobile content
  static const double maxContentWidthMobile = 420;

  /// Maximum width for small tablets / narrow content
  static const double maxContentWidthSmall = 640;

  /// Maximum width for standard content (cards, dialogs)
  static const double maxContentWidthMedium = 800;

  /// Maximum width for wide content (feeds, lists)
  static const double maxContentWidthLarge = 1024;

  /// Maximum width for desktop feeds
  static const double maxContentWidthXLarge = 1280;

  /// Absolute maximum content width
  static const double maxContentWidth2XL = 1440;

  // ===========================================================================
  // UTILITY METHODS
  // ===========================================================================

  /// Returns spacing value from numeric index (1-24)
  static double fromIndex(int index) {
    switch (index) {
      case 1:
        return space1;
      case 2:
        return space2;
      case 3:
        return space3;
      case 4:
        return space4;
      case 5:
        return space5;
      case 6:
        return space6;
      case 7:
        return space7;
      case 8:
        return space8;
      case 9:
        return space9;
      case 10:
        return space10;
      case 11:
        return space11;
      case 12:
        return space12;
      case 13:
        return space13;
      case 14:
        return space14;
      case 15:
        return space15;
      case 16:
        return space16;
      case 18:
        return space18;
      case 20:
        return space20;
      case 22:
        return space22;
      case 24:
        return space24;
      default:
        return space4;
    }
  }

  /// Returns EdgeInsets from spacing index
  static EdgeInsetsGeometry insetFromIndex(int index) {
    final value = fromIndex(index);
    return EdgeInsets.all(value);
  }

  /// Returns symmetric EdgeInsets from horizontal and vertical indices
  static EdgeInsetsGeometry insetSymmetric({int h = 4, int v = 4}) {
    return EdgeInsets.symmetric(
      horizontal: fromIndex(h),
      vertical: fromIndex(v),
    );
  }

  /// Checks if screen width is at least [breakpoint]
  static bool isScreenWidthAtLeast(BuildContext context, double breakpoint) {
    final width = MediaQuery.of(context).size.width;
    return width >= breakpoint;
  }

  /// Returns appropriate content width for current screen
  static double getContentWidth(BuildContext context) {
    final width = MediaQuery.of(context).size.width;

    if (width >= breakpoint2XL) {
      return maxContentWidth2XL;
    } else if (width >= breakpointXL) {
      return maxContentWidthXLarge;
    } else if (width >= breakpointLG) {
      return maxContentWidthLarge;
    } else if (width >= breakpointMD) {
      return maxContentWidthMedium;
    } else {
      return width - space4 * 2; // Full width with padding on mobile
    }
  }
}
