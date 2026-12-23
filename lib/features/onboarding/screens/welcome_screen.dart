import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:postgram/core/utils/constants.dart' hide AppColors;
import 'package:postgram/core/widgets/postgram_ui_kit.dart';
import 'package:postgram/features/authentication/widgets/auth_ui.dart';
import 'package:postgram/core/effects/aurora_background.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Welcome screen matching a (56).jpeg
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.palette.background,
      body: AuroraBackground(
        child: SafeArea(
          child: Pk.bodyFrame(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxHeight < 700;
                final compactWidth = constraints.maxWidth < 360;
                final heroHeight = compact
                    ? (constraints.maxHeight * 0.36).clamp(185.0, 235.0)
                    : 270.0;

                return SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: IntrinsicHeight(
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: compactWidth ? 18 : 24,
                          vertical: compact ? 12 : 16,
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        context.palette.brand,
                                        context.palette.link,
                                      ],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    ),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Center(
                                    child: Icon(
                                      Icons.favorite_rounded,
                                      color: Colors.white,
                                      size: 18,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    'Postgram',
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.5,
                                      color: context.palette.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (compact)
                              const SizedBox(height: 12)
                            else
                              const Spacer(flex: 2),
                            _WelcomeHeroIllustration(height: heroHeight),
                            if (compact)
                              const SizedBox(height: 12)
                            else
                              const Spacer(flex: 2),
                            Text(
                              'Welcome to Postgram',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: compactWidth ? 24 : 27,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.6,
                                color: context.palette.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'Your world. Your people. Your stories.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w400,
                                color: context.palette.textSecondary,
                              ),
                            ),
                            SizedBox(height: compact ? 18 : 36),
                            SizedBox(
                              width: double.infinity,
                              height: 52,
                              child: ElevatedButton(
                                onPressed: () => context.go('/onboarding'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: context.palette.brand,
                                  foregroundColor: context.palette.onBrand,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(26),
                                  ),
                                ),
                                child: const Text(
                                  'Get Started',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              height: 52,
                              child: OutlinedButton(
                                onPressed: () async {
                                  final prefs =
                                      await SharedPreferences.getInstance();
                                  await prefs.setBool(
                                      AppConstants.prefsOnboardingKey, true);
                                  if (context.mounted) context.go('/login');
                                },
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: context.palette.surface,
                                  foregroundColor: context.palette.textPrimary,
                                  side: BorderSide(
                                    color: context.palette.border,
                                  ),
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(26),
                                  ),
                                ),
                                child: const Text(
                                  'Sign In',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(height: compact ? 16 : 24),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  width: 22,
                                  height: 5,
                                  decoration: BoxDecoration(
                                    color: context.palette.brand,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  width: 5,
                                  height: 5,
                                  decoration: BoxDecoration(
                                    color: context.palette.borderStrong,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  width: 5,
                                  height: 5,
                                  decoration: BoxDecoration(
                                    color: context.palette.borderStrong,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: compact ? 8 : 12),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Rich illustration matching the 4 characters and social cards in a (56).jpeg
class _WelcomeHeroIllustration extends StatelessWidget {
  const _WelcomeHeroIllustration({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Soft lavender circular backdrop
          Container(
            width: 230,
            height: 230,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  const Color(0xFFE9D5FF).withValues(alpha: 0.45),
                  const Color(0xFFF3E8FF).withValues(alpha: 0.1),
                ],
              ),
            ),
          ),

          // Ground shadow / landscape arc
          Positioned(
            bottom: 30,
            child: Container(
              width: 240,
              height: 48,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                color: const Color(0xFFEDE9FE).withValues(alpha: 0.5),
              ),
            ),
          ),

          // 4 characters group
          Positioned(
            bottom: 35,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _characterAvatar(
                  name: 'Alex',
                  shirtColor: const Color(0xFF3B82F6),
                  hairColor: const Color(0xFF1E293B),
                  hasBeard: true,
                  height: 110,
                ),
                const SizedBox(width: 8),
                _characterAvatar(
                  name: 'Mia',
                  shirtColor: const Color(0xFFA855F7),
                  hairColor: const Color(0xFF0F172A),
                  hasBeard: false,
                  height: 105,
                ),
                const SizedBox(width: 8),
                _characterAvatar(
                  name: 'Zoe',
                  shirtColor: const Color(0xFF334155),
                  hairColor: const Color(0xFF1E1B4B),
                  hasBeard: false,
                  height: 102,
                ),
                const SizedBox(width: 8),
                _characterAvatar(
                  name: 'Sam',
                  shirtColor: const Color(0xFFEF4444),
                  hairColor: const Color(0xFF78350F),
                  hasBeard: false,
                  height: 108,
                ),
              ],
            ),
          ),

          // Floating Social Elements:
          // Top Left: Chat message bubble
          Positioned(
            top: 22,
            left: 36,
            child: _bubbleCard(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 24,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFF6D28D9),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Container(
                    width: 14,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFC4B5FD),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ],
              ),
              color: const Color(0xFFEDE9FE),
            ),
          ),

          // Top Center: Profile badge bubble
          Positioned(
            top: 14,
            right: 80,
            child: _bubbleCard(
              child: const Icon(
                Icons.person_rounded,
                size: 16,
                color: Color(0xFF6D28D9),
              ),
              color: const Color(0xFFF5F3FF),
            ),
          ),

          // Top Right: Video play card
          Positioned(
            top: 48,
            right: 28,
            child: _cardThumbnail(
              context,
              child: const Icon(
                Icons.play_arrow_rounded,
                color: Color(0xFF6D28D9),
                size: 20,
              ),
            ),
          ),

          // Heart reaction 1
          Positioned(
            top: 50,
            left: 70,
            child: _reactionBadge(
              context,
              Icons.favorite_rounded,
              const Color(0xFFEF4444),
            ),
          ),

          // Heart reaction 2 (center)
          Positioned(
            top: 68,
            child: _reactionBadge(
              context,
              Icons.favorite_rounded,
              const Color(0xFFEF4444),
            ),
          ),

          // Left Photo Card (landscape)
          Positioned(
            top: 60,
            left: 20,
            child: _cardThumbnail(
              context,
              child: const Icon(
                Icons.image_rounded,
                color: Color(0xFF3B82F6),
                size: 20,
              ),
            ),
          ),

          // Right Photo Card
          Positioned(
            bottom: 70,
            right: 22,
            child: _cardThumbnail(
              context,
              child: const Icon(
                Icons.photo_library_rounded,
                color: Color(0xFFA855F7),
                size: 18,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _characterAvatar({
    required String name,
    required Color shirtColor,
    required Color hairColor,
    required bool hasBeard,
    required double height,
  }) {
    return SizedBox(
      width: 44,
      height: height,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          // Head & hair
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFFFFD7B5),
              border: Border.all(color: hairColor, width: 2),
            ),
            child: hasBeard
                ? Align(
                    alignment: Alignment.bottomCenter,
                    child: Container(
                      width: 14,
                      height: 6,
                      decoration: BoxDecoration(
                        color: hairColor,
                        borderRadius: const BorderRadius.vertical(
                          bottom: Radius.circular(8),
                        ),
                      ),
                    ),
                  )
                : null,
          ),
          const SizedBox(height: 2),
          // Torso
          Container(
            width: 34,
            height: 38,
            decoration: BoxDecoration(
              color: shirtColor,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(10),
              ),
            ),
          ),
          // Legs
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(width: 8, height: 34, color: const Color(0xFF334155)),
              const SizedBox(width: 4),
              Container(width: 8, height: 34, color: const Color(0xFF334155)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _bubbleCard({required Widget child, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
        boxShadow: authCardShadow,
      ),
      child: child,
    );
  }

  Widget _cardThumbnail(BuildContext context, {required Widget child}) {
    return Container(
      width: 42,
      height: 36,
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: context.palette.border),
        boxShadow: authCardShadow,
      ),
      child: Center(child: child),
    );
  }

  Widget _reactionBadge(BuildContext context, IconData icon, Color color) {
    return Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        color: context.palette.surface,
        shape: BoxShape.circle,
        boxShadow: authCardShadow,
      ),
      child: Center(child: Icon(icon, color: color, size: 14)),
    );
  }
}
