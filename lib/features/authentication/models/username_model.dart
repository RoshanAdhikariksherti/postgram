/// ============================================================================
/// USERNAME MODEL
/// ============================================================================
///
/// Model for username validation and suggestions.
/// Used in the Choose Username screen during onboarding.
///
/// ============================================================================

/// Username validation result
class UsernameValidationResult {
  final bool isValid;
  final bool isAvailable;
  final String? errorMessage;
  final bool isChecking;

  const UsernameValidationResult({
    this.isValid = false,
    this.isAvailable = false,
    this.errorMessage,
    this.isChecking = false,
  });

  /// Check if username is valid and available
  bool get canContinue => isValid && isAvailable && !isChecking;

  /// Copy with method
  UsernameValidationResult copyWith({
    bool? isValid,
    bool? isAvailable,
    String? errorMessage,
    bool? isChecking,
  }) {
    return UsernameValidationResult(
      isValid: isValid ?? this.isValid,
      isAvailable: isAvailable ?? this.isAvailable,
      errorMessage: errorMessage ?? this.errorMessage,
      isChecking: isChecking ?? this.isChecking,
    );
  }
}

/// Username validator
class UsernameValidator {
  /// Minimum username length
  static const int minLength = 3;

  /// Maximum username length
  static const int maxLength = 30;

  /// Allowed characters pattern
  static const String allowedChars = r'^[a-zA-Z0-9_.]+$';

  /// Username requirements description
  static const String requirementsText =
      'Usernames must be 3-30 characters, include letters, numbers, '
      'underscores, or periods. No spaces.';

  /// Validate username format
  static UsernameValidationResult validateFormat(String username) {
    // Remove @ prefix if present
    final cleanUsername =
        username.startsWith('@') ? username.substring(1) : username;

    // Check empty
    if (cleanUsername.isEmpty) {
      return const UsernameValidationResult(
        isValid: false,
        errorMessage: null,
      );
    }

    // Check length
    if (cleanUsername.length < minLength) {
      return const UsernameValidationResult(
        isValid: false,
        errorMessage: 'Username must be at least $minLength characters',
      );
    }

    if (cleanUsername.length > maxLength) {
      return const UsernameValidationResult(
        isValid: false,
        errorMessage: 'Username must be at most $maxLength characters',
      );
    }

    // Check allowed characters
    if (!RegExp(allowedChars).hasMatch(cleanUsername)) {
      return const UsernameValidationResult(
        isValid: false,
        errorMessage:
            'Username can only contain letters, numbers, underscores, or periods',
      );
    }

    // Check for spaces
    if (cleanUsername.contains(' ')) {
      return const UsernameValidationResult(
        isValid: false,
        errorMessage: 'Username cannot contain spaces',
      );
    }

    // Username is valid
    return const UsernameValidationResult(
      isValid: true,
      errorMessage: null,
    );
  }

  /// Generate suggested usernames based on a name
  static List<String> generateSuggestions(String name, {int count = 3}) {
    final cleanName =
        name.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '').toLowerCase();

    if (cleanName.isEmpty) {
      return [];
    }

    final suggestions = <String>[];
    final base = cleanName;

    // Generate variations
    suggestions.add('${base}_official');
    suggestions.add('${base}_${_randomNumber(10, 99)}');
    suggestions.add('${base}_art');
    suggestions.add('$base.doe');
    suggestions.add('${base}_${_randomNumber(100, 999)}');
    suggestions.add('${base}_the_${_randomAdjective()}');

    // Remove duplicates and limit count
    return suggestions.toSet().take(count).toList();
  }

  /// Generate random number string
  static String _randomNumber(int min, int max) {
    return (min + (DateTime.now().millisecondsSinceEpoch % (max - min + 1)))
        .toString();
  }

  /// Random adjectives for suggestions
  static List<String> _randomAdjective() {
    return ['creative', 'cool', 'pro', 'real', 'official', 'unique', 'best'];
  }
}

/// Username with display formatting
class DisplayUsername {
  final String username;

  const DisplayUsername(this.username);

  /// Get username with @ prefix
  String get withAt => '@$username';

  /// Get username without @ prefix
  String get withoutAt =>
      username.startsWith('@') ? username.substring(1) : username;

  @override
  String toString() => withAt;
}
