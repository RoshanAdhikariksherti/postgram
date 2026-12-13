import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/features/authentication/models/username_model.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';

/// ============================================================================
/// USERNAME CONTROLLER
/// ============================================================================
///
/// Riverpod controller for managing username selection state.
/// Handles validation, availability checking, and suggestions.
///
/// ============================================================================

/// State for username selection
class UsernameState {
  final String username;
  final UsernameValidationResult validation;
  final List<String> suggestions;
  final bool isLoading;
  final String? error;

  const UsernameState({
    this.username = '',
    this.validation = const UsernameValidationResult(),
    this.suggestions = const [],
    this.isLoading = false,
    this.error,
  });

  /// Get current username with @ prefix
  String get displayUsername => username.isEmpty ? '' : '@$username';

  /// Check if can continue to next step
  bool get canContinue => validation.canContinue && !isLoading;

  /// Copy with method
  UsernameState copyWith({
    String? username,
    UsernameValidationResult? validation,
    List<String>? suggestions,
    bool? isLoading,
    String? error,
  }) {
    return UsernameState(
      username: username ?? this.username,
      validation: validation ?? this.validation,
      suggestions: suggestions ?? this.suggestions,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
    );
  }
}

/// Initial state
const UsernameState initialUsernameState = UsernameState(
  username: '',
  validation: UsernameValidationResult(),
  suggestions: [],
  isLoading: false,
  error: null,
);

/// Controller provider
final usernameControllerProvider =
    StateNotifierProvider<UsernameController, UsernameState>((ref) {
  return UsernameController(
    ref.watch(profileRepositoryProvider),
    currentUid: () => ref.read(authRepositoryProvider).currentUser?.uid,
  );
});

/// Controller class
class UsernameController extends StateNotifier<UsernameState> {
  final ProfileRepository _profileRepository;
  final String? Function() _currentUid;
  int _availabilityRequest = 0;

  UsernameController(
    this._profileRepository, {
    String? Function()? currentUid,
  })  : _currentUid = currentUid ?? (() => null),
        super(initialUsernameState);

  /// Set username
  void setUsername(String username) {
    // Remove @ prefix if present
    final cleanUsername =
        username.startsWith('@') ? username.substring(1) : username;
    final request = ++_availabilityRequest;

    // Validate
    final validation = UsernameValidator.validateFormat(cleanUsername);

    state = state.copyWith(
      username: cleanUsername,
      validation: validation.copyWith(isChecking: false, isAvailable: false),
      isLoading: false,
    );

    // If valid, check availability against the real reservation catalog.
    if (validation.isValid && cleanUsername.isNotEmpty) {
      _checkAvailability(cleanUsername, request);
    }
  }

  /// Check username availability
  Future<void> _checkAvailability(String username, int request) async {
    state = state.copyWith(
      validation: state.validation.copyWith(isChecking: true),
      isLoading: true,
    );

    try {
      final isAvailable = await _profileRepository.isUsernameAvailable(
        username,
        uid: _currentUid(),
      );
      if (!mounted || request != _availabilityRequest) return;

      state = state.copyWith(
        validation: state.validation.copyWith(
          isAvailable: isAvailable,
          isChecking: false,
          errorMessage: isAvailable ? null : 'Username is already taken',
        ),
        isLoading: false,
      );
    } catch (e) {
      if (!mounted || request != _availabilityRequest) return;
      state = state.copyWith(
        error: 'Failed to check username availability',
        validation: state.validation.copyWith(
          isChecking: false,
          errorMessage: 'Could not check availability. Please try again.',
        ),
        isLoading: false,
      );
    }
  }

  /// Generate suggestions based on a name
  void generateSuggestions(String name) {
    final suggestions = UsernameValidator.generateSuggestions(name, count: 3);
    state = state.copyWith(suggestions: suggestions);
  }

  /// Select a suggested username
  void selectSuggestion(String suggestion) {
    setUsername(suggestion);
  }

  /// Clear username
  void clear() {
    state = state.copyWith(
      username: '',
      validation: const UsernameValidationResult(),
      error: null,
    );
  }

  /// Skip username selection
  void skip() {
    state = state.copyWith(
      username: '',
      validation: const UsernameValidationResult(),
    );
  }

  /// Check if username is being checked
  bool get isChecking => state.validation.isChecking;

  /// Get validation error message
  String? get errorMessage => state.validation.errorMessage;

  /// Get suggestions
  List<String> get suggestions => state.suggestions;

  /// Get current username
  String get username => state.username;

  /// Get display username
  String get displayUsername => state.displayUsername;
}

/// Provider for simple username state (alternative to controller)
final usernameStateProvider = StateProvider<String>((ref) => '');
