import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:postgram/core/utils/constants.dart' hide AppColors;
import 'package:postgram/features/authentication/widgets/auth_ui.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Onboarding Screen 2 - Share Your World matching a (54).jpeg
class OnboardingScreen2 extends StatelessWidget {
  const OnboardingScreen2({super.key});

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
              const SizedBox(height: 12),
              // Top Progress: 3 circles connected with lines (2nd circle filled purple)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _circleStep(context, isActive: false, isCompleted: true),
                  _stepLine(context),
                  _circleStep(context, isActive: true, isCompleted: false),
                  _stepLine(context),
                  _circleStep(context, isActive: false, isCompleted: false),
                ],
              ),
              const SizedBox(height: 8),

              // Central Hero Illustration: Woman sharing world + floating polaroids
              const Flexible(
                child: Center(
                  child: _ShareYourWorldIllustration(),
                ),
              ),
              const SizedBox(height: 8),

              // Title & Subtitle
              Text(
                'Share Your World',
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
                  'Post, like and connect with people who matter.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16,
                    height: 1.45,
                    fontWeight: FontWeight.w400,
                    color: context.palette.textSecondary,
                  ),
                ),
              ),
              const SizedBox(height: 36),

              // "Next" Button
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: () => context.go('/onboarding/3'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: context.palette.brand,
                    foregroundColor: context.palette.onBrand,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(26),
                    ),
                  ),
                  child: const Text(
                    'Next',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // "Skip" Link
              TextButton(
                onPressed: () async {
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setBool(AppConstants.prefsOnboardingKey, true);
                  if (context.mounted) context.go('/login');
                },
                style: TextButton.styleFrom(
                  foregroundColor: context.palette.textSecondary,
                  padding:
                      const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                ),
                child: const Text(
                  'Skip',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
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

  Widget _circleStep(BuildContext context,
      {required bool isActive, required bool isCompleted}) {
    if (isActive) {
      return Container(
        width: 18,
        height: 18,
        decoration: BoxDecoration(
          color: context.palette.brand,
          shape: BoxShape.circle,
        ),
      );
    }
    return Container(
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        color: Colors.transparent,
        shape: BoxShape.circle,
        border: Border.all(
          color: isCompleted
              ? context.palette.brand
              : context.palette.borderStrong,
          width: 2.0,
        ),
      ),
    );
  }

  Widget _stepLine(BuildContext context) {
    return Container(
      width: 38,
      height: 2,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      color: context.palette.borderStrong,
    );
  }
}

/// Illustration matching the central woman with smartphone and circular polaroid vignettes in a (54).jpeg
class _ShareYourWorldIllustration extends StatelessWidget {
  const _ShareYourWorldIllustration();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 280,
      width: double.infinity,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Background soft circular purple halo
          Container(
            width: 240,
            height: 240,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  const Color(0xFFE9D5FF).withValues(alpha: 0.5),
                  const Color(0xFFF5F3FF).withValues(alpha: 0.1),
                ],
              ),
            ),
          ),

          // Central Woman Character
          Positioned(
            bottom: 24,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Head with long hair
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFFFFD7B5),
                    border:
                        Border.all(color: const Color(0xFF3B0764), width: 3),
                  ),
                  child: const Center(
                    child: Icon(Icons.face_3_rounded,
                        color: Color(0xFF6D28D9), size: 30),
                  ),
                ),
                const SizedBox(height: 2),
                // Torso & Phone in hand
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 56,
                      height: 52,
                      decoration: const BoxDecoration(
                        color: Color(0xFF6366F1),
                        borderRadius:
                            BorderRadius.vertical(top: Radius.circular(16)),
                      ),
                      child: const Center(
                        child:
                            Icon(Icons.favorite, color: Colors.white, size: 16),
                      ),
                    ),
                    const SizedBox(width: 4),
                    // Smartphone held in hand
                    Container(
                      width: 24,
                      height: 42,
                      decoration: BoxDecoration(
                        color: context.palette.surface,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                            color: const Color(0xFF1E1B4B), width: 1.5),
                        boxShadow: authCardShadow,
                      ),
                      child: const Center(
                        child: Icon(Icons.person,
                            color: Color(0xFF6D28D9), size: 14),
                      ),
                    ),
                  ],
                ),
                // Skirt
                Container(
                  width: 60,
                  height: 24,
                  decoration: const BoxDecoration(
                    color: Color(0xFF334155),
                    borderRadius:
                        BorderRadius.vertical(bottom: Radius.circular(10)),
                  ),
                ),
              ],
            ),
          ),

          // Surrounding Floating Polaroid Cards & Moments:
          // Top Polaroid: Coffee cup
          Positioned(
            top: 14,
            child: _polaroidCard(context,
              icon: Icons.coffee_rounded,
              color: const Color(0xFF92400E),
              label: 'Coffee',
            ),
          ),

          // Top Right: Guy holding phone
          Positioned(
            top: 30,
            right: 28,
            child: _reactionBadge(context,
                Icons.chat_bubble_rounded, const Color(0xFFA855F7)),
          ),

          // Middle Right: Friends group photo
          Positioned(
            top: 96,
            right: 18,
            child: _polaroidCard(context,
              icon: Icons.groups_rounded,
              color: const Color(0xFF3B82F6),
              label: 'Friends',
            ),
          ),

          // Bottom Right: Food plate
          Positioned(
            bottom: 30,
            right: 32,
            child: _polaroidCard(context,
              icon: Icons.restaurant_rounded,
              color: const Color(0xFF10B981),
              label: 'Food',
            ),
          ),

          // Bottom Left: Mountain Hiker
          Positioned(
            bottom: 30,
            left: 32,
            child: _polaroidCard(context,
              icon: Icons.terrain_rounded,
              color: const Color(0xFF059669),
              label: 'Hike',
            ),
          ),

          // Middle Left: Golden sunset
          Positioned(
            top: 96,
            left: 18,
            child: _polaroidCard(context,
              icon: Icons.wb_sunny_rounded,
              color: const Color(0xFFF59E0B),
              label: 'Sunset',
            ),
          ),

          // Top Left: Floating speech bubble with heart
          Positioned(
            top: 40,
            left: 28,
            child:
                _reactionBadge(context, Icons.favorite_rounded, const Color(0xFFEC4899)),
          ),
        ],
      ),
    );
  }

  Widget _polaroidCard(BuildContext context, {
    required IconData icon,
    required Color color,
    required String label,
  }) {
    return Container(
      width: 58,
      height: 64,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: authCardShadow,
      ),
      child: Column(
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Center(
                child: Icon(icon, color: color, size: 24),
              ),
            ),
          ),
          const SizedBox(height: 3),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.favorite, size: 9, color: Colors.red[400]),
              const SizedBox(width: 3),
              Icon(Icons.send_rounded, size: 9, color: Colors.blue[400]),
            ],
          ),
        ],
      ),
    );
  }

  Widget _reactionBadge(BuildContext context, IconData icon, Color color) {
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: context.palette.surface,
        shape: BoxShape.circle,
        boxShadow: authCardShadow,
      ),
      child: Center(
        child: Icon(icon, color: color, size: 16),
      ),
    );
  }
}
