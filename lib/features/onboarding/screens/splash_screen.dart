import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:postgram/core/utils/constants.dart' hide AppColors;
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/theme/app_text_styles.dart';

/// Launch / Splash screen matching Postgram production brand identity
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _entranceController;
  late final AnimationController _pulseController;

  late final Animation<double> _logoScaleAnimation;
  late final Animation<double> _logoFadeAnimation;
  late final Animation<Offset> _titleSlideAnimation;
  late final Animation<double> _titleFadeAnimation;
  late final Animation<Offset> _taglineSlideAnimation;
  late final Animation<double> _taglineFadeAnimation;
  late final Animation<double> _spinnerFadeAnimation;
  late final Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();

    // 1. Entrance animation sequence
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );

    // Staggered animations
    _logoScaleAnimation = Tween<double>(begin: 0.75, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.0, 0.6, curve: Curves.easeOutBack),
      ),
    );

    _logoFadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.0, 0.45, curve: Curves.easeIn),
      ),
    );

    _titleSlideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.35), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _entranceController,
            curve: const Interval(0.25, 0.75, curve: Curves.easeOutCubic),
          ),
        );

    _titleFadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.25, 0.65, curve: Curves.easeOut),
      ),
    );

    _taglineSlideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.35), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _entranceController,
            curve: const Interval(0.4, 0.85, curve: Curves.easeOutCubic),
          ),
        );

    _taglineFadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.4, 0.8, curve: Curves.easeOut),
      ),
    );

    _spinnerFadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.6, 1.0, curve: Curves.easeIn),
      ),
    );

    // 2. Continuous ambient pulse for concentric background rings
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );

    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.05).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _entranceController.forward().then((_) {
      if (mounted) {
        _pulseController.repeat(reverse: true);
      }
    });

    _checkAuthAndNavigate();
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _checkAuthAndNavigate() async {
    try {
      await ref.read(authRepositoryProvider).completeWebRedirectSignIn();
    } catch (_) {}

    try {
      // On web Firebase restores the persisted session from IndexedDB
      // asynchronously. A single synchronous currentUser read can race ahead
      // of that restore and wrongly bounce a signed-in user to /login on every
      // browser run. Wait (bounded) for the first settled auth event before
      // deciding — onAuthStateChanged fires once with the definitive restored
      // state, so this returns fast when signed out and returns the user when
      // a session was persisted.
      User? user = ref.read(authRepositoryProvider).currentUser;
      if (kIsWeb && user == null) {
        user = await ref
            .read(authRepositoryProvider)
            .authStateChanges
            .first
            .timeout(const Duration(seconds: 5), onTimeout: () => null);
        user ??= ref.read(authRepositoryProvider).currentUser;
      }
      if (user != null) {
        // Warm restore: the OS killed the app while it was in use. Skip the
        // splash wait and reopen the exact screen the user was on.
        String? lastRoute;
        try {
          final prefs = await SharedPreferences.getInstance();
          lastRoute = prefs.getString('postgram_last_route');
        } catch (_) {}
        final restorable = lastRoute != null &&
            lastRoute.isNotEmpty &&
            lastRoute != '/' &&
            !lastRoute.startsWith('/login') &&
            !lastRoute.startsWith('/welcome');
        if (!mounted) return;
        if (restorable) {
          context.go(lastRoute);
          return;
        }
        context.go('/home');
        return;
      }
    } catch (_) {}

    await Future<void>.delayed(AppConstants.splashDuration);
    if (!mounted) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;

      final onboardingCompleted =
          prefs.getBool(AppConstants.prefsOnboardingKey) ?? false;
      context.go(onboardingCompleted ? '/login' : '/welcome');
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = context.palette.background;

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              physics: const NeverScrollableScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Spacer(),

                      // Concentric circles with flying bird logo
                      Center(
                        child: FadeTransition(
                          opacity: _logoFadeAnimation,
                          child: ScaleTransition(
                            scale: _logoScaleAnimation,
                            child: AnimatedBuilder(
                              animation: _pulseAnimation,
                              builder: (context, child) {
                                return Transform.scale(
                                  scale: _pulseAnimation.value,
                                  child: child,
                                );
                              },
                              child: _SplashBirdLogo(isDark: isDark),
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 36),

                      // Brand Name
                      SlideTransition(
                        position: _titleSlideAnimation,
                        child: FadeTransition(
                          opacity: _titleFadeAnimation,
                          child: Text(
                            'Postgram',
                            textAlign: TextAlign.center,
                            style: AppTextStyles.heading1.copyWith(
                              fontSize: 38,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.8,
                              color: isDark
                                  ? context.palette.textPrimary
                                  : context.palette.brand,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 10),

                      // Tagline
                      SlideTransition(
                        position: _taglineSlideAnimation,
                        child: FadeTransition(
                          opacity: _taglineFadeAnimation,
                          child: Text(
                            'Connect \u2022 Share \u2022 Belong',
                            textAlign: TextAlign.center,
                            style: AppTextStyles.bodyMedium.copyWith(
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                              color: isDark
                                  ? context.palette.textPrimary.withValues(
                                      alpha: 0.6,
                                    )
                                  : context.palette.textSecondary,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ),

                      const Spacer(),

                      // Bottom Progress Spinner & Footer
                      FadeTransition(
                        opacity: _spinnerFadeAnimation,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            SizedBox(
                              width: 30,
                              height: 30,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.8,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  isDark
                                      ? context.palette.link
                                      : context.palette.brand,
                                ),
                                backgroundColor:
                                    (isDark
                                            ? context.palette.link
                                            : context.palette.brand)
                                        .withValues(alpha: 0.12),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'v1.0.0',
                              textAlign: TextAlign.center,
                              style: AppTextStyles.captionSmall.copyWith(
                                color: context.palette.textMuted,
                                fontSize: 11,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 36),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// App logo inside soft concentric rings
class _SplashBirdLogo extends StatelessWidget {
  final bool isDark;

  const _SplashBirdLogo({required this.isDark});

  @override
  Widget build(BuildContext context) {
    final ringColor = isDark ? context.palette.link : context.palette.brand;

    return SizedBox(
      width: 240,
      height: 240,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Soft ambient radial glow
          Container(
            width: 200,
            height: 200,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  ringColor.withValues(alpha: isDark ? 0.25 : 0.15),
                  Colors.transparent,
                ],
                stops: const [0.3, 1.0],
              ),
            ),
          ),
          // 4 soft concentric circular ripple rings
          _ring(
            240,
            ringColor.withValues(alpha: 0.04),
            ringColor.withValues(alpha: 0.10),
          ),
          _ring(
            196,
            ringColor.withValues(alpha: 0.08),
            ringColor.withValues(alpha: 0.14),
          ),
          _ring(
            152,
            ringColor.withValues(alpha: 0.12),
            ringColor.withValues(alpha: 0.18),
          ),
          _ring(
            108,
            ringColor.withValues(alpha: 0.18),
            ringColor.withValues(alpha: 0.24),
          ),
          // App logo on a soft white badge
          Container(
            width: 124,
            height: 124,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: ringColor.withValues(alpha: isDark ? 0.45 : 0.30),
                  blurRadius: 28,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: ClipOval(
              child: Image.asset(
                'assets/app_icon.png',
                fit: BoxFit.contain,
                filterQuality: FilterQuality.high,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _ring(double size, Color fillColor, Color borderColor) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: fillColor,
      border: Border.all(color: borderColor, width: 1.0),
    ),
  );
}
