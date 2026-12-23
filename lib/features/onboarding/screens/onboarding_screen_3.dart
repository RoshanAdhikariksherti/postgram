import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:postgram/core/utils/constants.dart' hide AppColors;
import 'package:postgram/features/authentication/widgets/auth_ui.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Onboarding Screen 3 - Find Your Community matching a (53).jpeg
class OnboardingScreen3 extends StatelessWidget {
  const OnboardingScreen3({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.palette.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Column(
            children: [
              // Top Brand Title
              Center(
                child: Text(
                  'Postgram',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                    color: context.palette.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 8),

              // Hero Illustration: Community vignettes (Tech, Audio, Gaming, Travel, Chat, Inclusion)
              const Flexible(
                child: Center(
                  child: _FindYourCommunityIllustration(),
                ),
              ),
              const SizedBox(height: 8),

              // Title & Subtitle
              Text(
                'Find Your Community',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                  color: context.palette.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  'Join conversations, meet new people and belong anywhere.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16,
                    height: 1.45,
                    fontWeight: FontWeight.w400,
                    color: context.palette.textSecondary,
                  ),
                ),
              ),
              const SizedBox(height: 28),

              // 3 Dots Indicator (3rd active purple dot)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: context.palette.borderStrong,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: context.palette.borderStrong,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: context.palette.brand,
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 28),

              // Primary Button: "Create Account"
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: () async {
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setBool(AppConstants.prefsOnboardingKey, true);
                    if (context.mounted) context.go('/account-setup');
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: context.palette.brand,
                    foregroundColor: context.palette.onBrand,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(26),
                    ),
                  ),
                  child: const Text(
                    'Create Account',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Secondary Button: "Sign In"
              SizedBox(
                width: double.infinity,
                height: 52,
                child: OutlinedButton(
                  onPressed: () async {
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setBool(AppConstants.prefsOnboardingKey, true);
                    if (context.mounted) context.go('/login');
                  },
                  style: OutlinedButton.styleFrom(
                    backgroundColor: context.palette.surface,
                    foregroundColor: context.palette.brand,
                    side: BorderSide(color: context.palette.border),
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
              const SizedBox(height: 12),
            ],
          ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Community circular vignettes matching a (53).jpeg
class _FindYourCommunityIllustration extends StatelessWidget {
  const _FindYourCommunityIllustration();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 280,
      width: double.infinity,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Background soft circle halo
          Container(
            width: 240,
            height: 240,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  const Color(0xFFE9D5FF).withValues(alpha: 0.45),
                  const Color(0xFFF5F3FF).withValues(alpha: 0.08),
                ],
              ),
            ),
          ),

          // Top Left: Tech / Coding
          Positioned(
            top: 10,
            left: 56,
            child: _communityBubble(context,
              icon: Icons.code_rounded,
              color: const Color(0xFF3B82F6),
              label: 'Code',
              size: 58,
            ),
          ),

          // Top Right: Podcast / Audio / Music
          Positioned(
            top: 8,
            right: 56,
            child: _communityBubble(context,
              icon: Icons.headphones_rounded,
              color: const Color(0xFF8B5CF6),
              label: 'Audio',
              size: 58,
            ),
          ),

          // Far Right: Gaming
          Positioned(
            top: 90,
            right: 22,
            child: _communityBubble(context,
              icon: Icons.sports_esports_rounded,
              color: const Color(0xFF6366F1),
              label: 'Gaming',
              size: 60,
            ),
          ),

          // Bottom Right: Travel & Adventure
          Positioned(
            bottom: 12,
            right: 54,
            child: _communityBubble(context,
              icon: Icons.public_rounded,
              color: const Color(0xFF10B981),
              label: 'Travel',
              size: 58,
            ),
          ),

          // Bottom Left: Accessibility & Community Support
          Positioned(
            bottom: 12,
            left: 54,
            child: _communityBubble(context,
              icon: Icons.accessibility_new_rounded,
              color: const Color(0xFF0284C7),
              label: 'Community',
              size: 58,
            ),
          ),

          // Center: Friends chatting warmly
          Positioned(
            child: _communityBubble(context,
              icon: Icons.diversity_1_rounded,
              color: const Color(0xFFEC4899),
              label: 'Friends',
              size: 68,
              isCenter: true,
            ),
          ),

          // Far Left: Coffee chat
          Positioned(
            top: 88,
            left: 20,
            child: _communityBubble(context,
              icon: Icons.local_cafe_rounded,
              color: const Color(0xFFF59E0B),
              label: 'Chat',
              size: 56,
            ),
          ),
        ],
      ),
    );
  }

  Widget _communityBubble(BuildContext context, {
    required IconData icon,
    required Color color,
    required String label,
    required double size,
    bool isCenter = false,
  }) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: context.palette.surface,
        shape: BoxShape.circle,
        border: Border.all(
          color: isCenter ? color : const Color(0xFFE2E8F0),
          width: isCenter ? 2.5 : 1.5,
        ),
        boxShadow: authCardShadow,
      ),
      child: Center(
        child: Icon(
          icon,
          color: color,
          size: size * 0.46,
        ),
      ),
    );
  }
}
