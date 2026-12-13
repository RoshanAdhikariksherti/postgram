import 'package:flutter/material.dart';

/// Centralized motion tokens for Postgram.
///
/// Every animation in the app should read its duration and curve from here
/// instead of hard-coding `Duration(milliseconds: ...)` at the call site.
/// Durations follow Material 3 motion guidance: short for micro feedback,
/// medium for element transitions, long only for page-level changes.
abstract final class Motion {
  // ── Durations ──────────────────────────────────────────────────────────
  /// Pressed/hover state changes (scale, color).
  static const Duration instant = Duration(milliseconds: 90);

  /// Micro feedback: toggles, icon swaps, press release.
  static const Duration short = Duration(milliseconds: 150);

  /// Element enter/exit and state transitions.
  static const Duration medium = Duration(milliseconds: 250);

  /// Page transitions and larger layout changes.
  static const Duration long = Duration(milliseconds: 320);

  /// Celebratory one-shot effects (reactions). Never looped.
  static const Duration emphasis = Duration(milliseconds: 700);

  /// Ambient background motion. Slow by design; always stoppable.
  static const Duration ambient = Duration(seconds: 14);

  /// Skeleton/shimmer sweep period.
  static const Duration shimmerSweep = Duration(milliseconds: 1400);

  // ── Curves ─────────────────────────────────────────────────────────────
  /// Default for things entering or moving on screen.
  static const Curve standard = Curves.easeOutCubic;

  /// Things leaving the screen.
  static const Curve exit = Curves.easeInCubic;

  /// Slight overshoot for playful feedback (likes, toggles).
  static const Curve emphasized = Curves.easeOutBack;

  /// Elastic bounce for reaction pops and floating controls.
  static const Curve elastic = Curves.elasticOut;

  // ── Blur & Elevation Tokens ────────────────────────────────────────────
  static const double blurLight = 8.0;
  static const double blurMedium = 16.0;
  static const double blurHeavy = 24.0;

  // ── Interaction values ─────────────────────────────────────────────────
  /// Scale applied to a control while it is pressed.
  static const double pressScale = 0.97;

  /// Vertical travel of page transitions, as a fraction of the route size.
  static const Offset pageSlide = Offset(0, 0.025);

  /// True when the user asked the system (or Postgram settings) for less motion.
  ///
  /// `app.dart` maps the in-app "reduce motion" setting onto
  /// [MediaQueryData.disableAnimations], so this single check covers both
  /// the OS accessibility switch and the app setting.
  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// Returns [duration] normally, or [Duration.zero] when motion is reduced.
  static Duration of(BuildContext context, Duration duration) =>
      reduced(context) ? Duration.zero : duration;
}

/// Page transition used for every route (see `AppTheme`).
///
/// A short fade combined with a small upward slide. With reduced motion the
/// child is returned untouched, so the route switches instantly.
class PostgramPageTransitionsBuilder extends PageTransitionsBuilder {
  const PostgramPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (Motion.reduced(context)) return child;

    final curved = CurvedAnimation(
      parent: animation,
      curve: Motion.standard,
      reverseCurve: Motion.exit,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: Motion.pageSlide,
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}

/// Theme-level page transitions shared by all platforms.
const PageTransitionsTheme postgramPageTransitionsTheme = PageTransitionsTheme(
  builders: <TargetPlatform, PageTransitionsBuilder>{
    TargetPlatform.android: PostgramPageTransitionsBuilder(),
    TargetPlatform.iOS: PostgramPageTransitionsBuilder(),
    TargetPlatform.fuchsia: PostgramPageTransitionsBuilder(),
    TargetPlatform.linux: PostgramPageTransitionsBuilder(),
    TargetPlatform.macOS: PostgramPageTransitionsBuilder(),
    TargetPlatform.windows: PostgramPageTransitionsBuilder(),
  },
);
