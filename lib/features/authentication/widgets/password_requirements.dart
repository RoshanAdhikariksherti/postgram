import 'package:flutter/material.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// ============================================================================
/// PASSWORD REQUIREMENTS CHECKLIST
/// ============================================================================
///
/// Displays a checklist of password requirements with validation
///
/// ============================================================================

class PasswordRequirements extends StatelessWidget {
  final String password;
  final List<PasswordRequirement> requirements;

  const PasswordRequirements({
    super.key,
    required this.password,
    this.requirements = const [
      PasswordRequirement.minLength,
      PasswordRequirement.hasNumber,
      PasswordRequirement.hasSymbol,
      PasswordRequirement.hasUppercase,
    ],
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: requirements.map((requirement) {
        final isMet = _checkRequirement(password, requirement);
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: DesignTokens.space1),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                isMet
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: isMet
                    ? context.palette.positive
                    : (context.palette.textMuted),
                size: 18,
              ),
              const SizedBox(width: DesignTokens.space2),
              Expanded(
                child: Text(
                  _getRequirementText(requirement),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: isMet
                        ? context.palette.positive
                        : (context.palette.textMuted),
                  ),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  String _getRequirementText(PasswordRequirement requirement) {
    switch (requirement) {
      case PasswordRequirement.minLength:
        return 'At least 8 characters';
      case PasswordRequirement.hasNumber:
        return 'Includes a number';
      case PasswordRequirement.hasSymbol:
        return 'Includes a symbol';
      case PasswordRequirement.hasUppercase:
        return 'Includes an uppercase letter';
      case PasswordRequirement.hasLowercase:
        return 'Includes a lowercase letter';
      case PasswordRequirement.minLength12:
        return 'At least 12 characters';
      case PasswordRequirement.hasSpecialChar:
        return 'Includes a special character';
    }
  }

  bool _checkRequirement(String password, PasswordRequirement requirement) {
    switch (requirement) {
      case PasswordRequirement.minLength:
        return password.length >= 8;
      case PasswordRequirement.hasNumber:
        return RegExp(r'[0-9]').hasMatch(password);
      case PasswordRequirement.hasSymbol:
      case PasswordRequirement.hasSpecialChar:
        return RegExp(r'[!@#$%^&*(),.?":{}|<>]').hasMatch(password);
      case PasswordRequirement.hasUppercase:
        return RegExp(r'[A-Z]').hasMatch(password);
      case PasswordRequirement.hasLowercase:
        return RegExp(r'[a-z]').hasMatch(password);
      case PasswordRequirement.minLength12:
        return password.length >= 12;
    }
  }
}

/// Password requirement types
enum PasswordRequirement {
  minLength,
  minLength12,
  hasNumber,
  hasSymbol,
  hasSpecialChar,
  hasUppercase,
  hasLowercase,
}
