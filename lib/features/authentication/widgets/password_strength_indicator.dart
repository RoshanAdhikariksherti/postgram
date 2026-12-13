import 'package:flutter/material.dart';
import 'package:postgram/core/design_system/postgram_colors.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// ============================================================================
/// PASSWORD STRENGTH INDICATOR
/// ============================================================================
///
/// Displays a visual strength meter for password fields
///
/// ============================================================================

/// Password strength levels
enum PasswordStrength { none, weak, fair, good, strong }

class PasswordStrengthIndicator extends StatelessWidget {
  final PasswordStrength strength;
  final String label;

  const PasswordStrengthIndicator({
    super.key,
    this.strength = PasswordStrength.none,
    this.label = 'Password strength',
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: DesignTokens.space2),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              '$label: ',
              style: theme.textTheme.bodySmall?.copyWith(
                color: isDark
                    ? PostgramColors.textMutedDark
                    : PostgramColors.textMutedLight,
              ),
            ),
            Text(
              _getStrengthText(strength),
              style: theme.textTheme.bodySmall?.copyWith(
                color: _getStrengthColor(strength),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: DesignTokens.space2),
        _buildStrengthBars(strength, isDark),
      ],
    );
  }

  Widget _buildStrengthBars(PasswordStrength strength, bool isDark) {
    return Row(
      children: List.generate(4, (index) {
        final isFilled = index < _getFilledBars(strength);
        return Expanded(
          child: Container(
            height: 4,
            margin: EdgeInsets.only(left: index == 0 ? 0 : 4),
            decoration: BoxDecoration(
              color: isFilled
                  ? _getStrengthColor(strength)
                  : (isDark
                        ? PostgramColors.borderDark
                        : PostgramColors.borderLight),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        );
      }),
    );
  }

  String _getStrengthText(PasswordStrength strength) {
    switch (strength) {
      case PasswordStrength.none:
        return 'None';
      case PasswordStrength.weak:
        return 'Weak';
      case PasswordStrength.fair:
        return 'Fair';
      case PasswordStrength.good:
        return 'Good';
      case PasswordStrength.strong:
        return 'Strong';
    }
  }

  Color _getStrengthColor(PasswordStrength strength) {
    switch (strength) {
      case PasswordStrength.none:
      case PasswordStrength.weak:
        return PostgramColors.error;
      case PasswordStrength.fair:
        return PostgramColors.warning;
      case PasswordStrength.good:
        return Colors.orange;
      case PasswordStrength.strong:
        return PostgramColors.success;
    }
  }

  int _getFilledBars(PasswordStrength strength) {
    switch (strength) {
      case PasswordStrength.none:
        return 0;
      case PasswordStrength.weak:
        return 1;
      case PasswordStrength.fair:
        return 2;
      case PasswordStrength.good:
        return 3;
      case PasswordStrength.strong:
        return 4;
    }
  }

  /// Calculate password strength from text
  static PasswordStrength calculateStrength(String password) {
    if (password.isEmpty) {
      return PasswordStrength.none;
    }

    int score = 0;

    // Length
    if (password.length >= 8) score += 1;
    if (password.length >= 12) score += 1;

    // Contains numbers
    if (RegExp(r'[0-9]').hasMatch(password)) score += 1;

    // Contains symbols
    if (RegExp(r'[!@#$%^&*(),.?":{}|<>]').hasMatch(password)) score += 1;

    // Contains uppercase
    if (RegExp(r'[A-Z]').hasMatch(password)) score += 1;

    // Contains lowercase
    if (RegExp(r'[a-z]').hasMatch(password)) score += 1;

    // Dedupe for variety
    if (score >= 5) return PasswordStrength.strong;
    if (score >= 4) return PasswordStrength.good;
    if (score >= 2) return PasswordStrength.fair;
    return PasswordStrength.weak;
  }
}
