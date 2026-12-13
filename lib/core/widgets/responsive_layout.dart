import 'package:flutter/material.dart';
import 'package:postgram/core/theme/design_tokens.dart';

class ResponsiveLayout extends StatelessWidget {
  static const double tabletBreakpoint = 768;
  static const double desktopBreakpoint =
      DesignTokens.sidebarWidth +
      DesignTokens.contentMaxWidth +
      DesignTokens.rightPanelWidth;

  final Widget mobile;
  final Widget? tablet;
  final Widget? desktop;

  const ResponsiveLayout({
    super.key,
    required this.mobile,
    this.tablet,
    this.desktop,
  });

  static bool isMobile(BuildContext context) =>
      MediaQuery.sizeOf(context).width < tabletBreakpoint;

  static bool isTablet(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= tabletBreakpoint &&
      MediaQuery.sizeOf(context).width < desktopBreakpoint;

  static bool isDesktop(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= desktopBreakpoint;

  @override
  Widget build(BuildContext context) {
    // Use the width available to this layout, not the physical device class:
    // foldables, split-screen windows and tablets can all change width at run
    // time, and web embeds may be narrower than the browser viewport.
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        if (width >= desktopBreakpoint) {
          return desktop ?? tablet ?? mobile;
        } else if (width >= tabletBreakpoint) {
          return tablet ?? mobile;
        } else {
          return mobile;
        }
      },
    );
  }
}
