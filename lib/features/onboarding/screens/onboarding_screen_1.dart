import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:postgram/core/utils/constants.dart' hide AppColors;
import 'package:postgram/features/authentication/widgets/auth_ui.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Onboarding Screen 1 - Connect with People matching a (55).jpeg
class OnboardingScreen1 extends StatelessWidget {
  const OnboardingScreen1({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.palette.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxHeight < 650;
            return Padding(
              padding: EdgeInsets.symmetric(
                horizontal: constraints.maxWidth < 360 ? 18 : 24,
                vertical: compact ? 8 : 16,
              ),
              child: Column(
                children: [
                  // Header: Centered "Postgram" with top-right "Skip"
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      Text(
                        'Postgram',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                          color: context.palette.textPrimary,
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () async {
                            final prefs = await SharedPreferences.getInstance();
                            await prefs.setBool(
                                AppConstants.prefsOnboardingKey, true);
                            if (context.mounted) context.go('/login');
                          },
                          style: TextButton.styleFrom(
                            foregroundColor: context.palette.textSecondary,
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(44, 32),
                          ),
                          child: const Text(
                            'Skip',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Central White Card with "Connect with People" Illustration
                  Expanded(
                    child: Center(
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          vertical: 16,
                          horizontal: 16,
                        ),
                        decoration: BoxDecoration(
                          color: context.palette.surface,
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: authCardShadow,
                          border: Border.all(color: context.palette.border),
                        ),
                        child: const _ConnectWithPeopleCardIllustration(),
                      ),
                    ),
                  ),

                  const SizedBox(height: 8),

                  // Title
                  Text(
                    'Connect with People',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 27,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.6,
                      color: context.palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Subtitle
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      'Discover friends, creators and communities that matter to you.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15.5,
                        height: 1.45,
                        fontWeight: FontWeight.w400,
                        color: context.palette.textSecondary,
                      ),
                    ),
                  ),
                  SizedBox(height: compact ? 16 : 36),

                  // "Next" Button
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: () => context.go('/onboarding/2'),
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
                  SizedBox(height: compact ? 16 : 28),

                  // 3-Bar Progress Indicator (1st active)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 34,
                        height: 4,
                        decoration: BoxDecoration(
                          color: context.palette.brand,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        width: 34,
                        height: 4,
                        decoration: BoxDecoration(
                          color: context.palette.borderStrong,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        width: 34,
                        height: 4,
                        decoration: BoxDecoration(
                          color: context.palette.borderStrong,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: compact ? 8 : 12),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Illustration representing circle of people holding hands with connected avatar nodes
class _ConnectWithPeopleCardIllustration extends StatelessWidget {
  const _ConnectWithPeopleCardIllustration();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 230,
      width: double.infinity,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Background soft radial glow
          Container(
            width: 210,
            height: 210,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  const Color(0xFFE0E7FF).withValues(alpha: 0.4),
                  const Color(0xFFF5F3FF).withValues(alpha: 0.05),
                ],
              ),
            ),
          ),

          // Central circular network lines
          CustomPaint(
            size: const Size(200, 200),
            painter: _CircleNetworkPainter(),
          ),

          // Circle of people holding hands (central icon cluster)
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _circlePerson(const Color(0xFF6D28D9), Icons.person_rounded),
                  const SizedBox(width: 4),
                  _circlePerson(const Color(0xFF3B82F6), Icons.person_rounded),
                  const SizedBox(width: 4),
                  _circlePerson(const Color(0xFFA855F7), Icons.person_rounded),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _circlePerson(const Color(0xFF6366F1), Icons.person_rounded),
                  const SizedBox(width: 14),
                  _circlePerson(const Color(0xFF7C3AED), Icons.person_rounded),
                ],
              ),
            ],
          ),

          // Outer connected node avatars:
          Positioned(
            top: 10,
            left: 20,
            child: _avatarNode(context, const Color(0xFF9333EA)),
          ),
          Positioned(
            top: 2,
            child: _avatarNode(context, const Color(0xFF6366F1)),
          ),
          Positioned(
            top: 12,
            right: 22,
            child: _avatarNode(context, const Color(0xFFEC4899)),
          ),
          Positioned(
            bottom: 12,
            left: 24,
            child: _avatarNode(context, const Color(0xFF3B82F6)),
          ),
          Positioned(
            bottom: 10,
            right: 22,
            child: _avatarNode(context, const Color(0xFF7C3AED)),
          ),
        ],
      ),
    );
  }

  Widget _circlePerson(Color color, IconData icon) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        shape: BoxShape.circle,
        border: Border.all(color: color.withValues(alpha: 0.3), width: 1.5),
      ),
      child: Center(child: Icon(icon, color: color, size: 24)),
    );
  }

  Widget _avatarNode(BuildContext context, Color color) {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: context.palette.surface,
        shape: BoxShape.circle,
        border: Border.all(color: color, width: 2),
        boxShadow: authCardShadow,
      ),
      child: Center(child: Icon(Icons.person, color: color, size: 16)),
    );
  }
}

class _CircleNetworkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final paint = Paint()
      ..color = const Color(0xFFDDD6FE)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    canvas.drawCircle(center, 70, paint);
    canvas.drawCircle(center, 95, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
