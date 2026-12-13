import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:postgram/core/widgets/postgram_ui_kit.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/authentication/models/username_model.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/authentication/widgets/auth_ui.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';
import 'package:postgram/core/effects/aurora_background.dart';
import 'package:postgram/core/theme/design_tokens.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _displayNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _isLoading = false;
  bool _acceptedTerms = false;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  final bool _usernameAvailable = false;

  @override
  void dispose() {
    _usernameController.dispose();
    _displayNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  int get _passwordStrength {
    final v = _passwordController.text;
    var score = 0;
    if (v.length >= 8) score++;
    if (RegExp(r'[A-Z]').hasMatch(v)) score++;
    if (RegExp(r'[0-9]').hasMatch(v)) score++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(v)) score++;
    return score;
  }

  Future<void> _handleRegister() async {
    if (_isLoading || !(_formKey.currentState?.validate() ?? false)) return;
    if (!_acceptedTerms) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please accept the Terms of Service to continue.'),
        ),
      );
      return;
    }
    setState(() => _isLoading = true);

    final authRepository = ref.read(authRepositoryProvider);
    final profileRepository = ref.read(profileRepositoryProvider);
    final rawUsername = _usernameController.text.trim();
    final username =
        rawUsername.startsWith('@') ? rawUsername.substring(1) : rawUsername;
    final displayName = _displayNameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text; // never trim passwords

    try {
      final usernameValidation = UsernameValidator.validateFormat(username);
      if (!usernameValidation.isValid) {
        throw Exception(
          usernameValidation.errorMessage ?? 'Please enter a valid username',
        );
      }

      final isAvailable = await profileRepository.isUsernameAvailable(username);
      if (!isAvailable) throw UsernameUnavailableException(username);

      final currentUser = authRepository.currentUser;
      final isGuest = currentUser?.isAnonymous ?? false;
      var user = currentUser;
      if (isGuest) {
        final credential = await authRepository.upgradeGuestAccount(
          email: email,
          password: password,
        );
        user = credential.user;
      } else if (currentUser == null ||
          currentUser.email?.toLowerCase() != email.toLowerCase()) {
        final credential = await authRepository.signUpWithEmail(
          email: email,
          password: password,
        );
        user = credential.user;
      }

      if (user == null) {
        throw Exception('Account creation failed. Please try again.');
      }

      await profileRepository.saveOnboardingProfile(
        uid: user.uid,
        email: user.email ?? email,
        displayName: displayName,
        username: username,
      );
      if (!mounted) return;

      context.pushReplacement(
        '/verify-email',
        extra: {
          'email': user.email ?? email,
          'displayName': displayName,
        },
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_friendlyError(e)),
            backgroundColor: context.palette.negative,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// Maps raw exceptions to clean, user-friendly messages.
  String _friendlyError(Object e) {
    if (e is FirebaseAuthException) {
      return switch (e.code) {
        'email-already-in-use' =>
          'An account already exists for this email. Try signing in instead.',
        'invalid-email' => 'That email address doesn’t look valid.',
        'weak-password' =>
          'That password is too weak. Use at least 6 characters.',
        'operation-not-allowed' =>
          'Email sign-up is currently disabled. Please try another method.',
        'network-request-failed' =>
          'Network error. Check your connection and try again.',
        'too-many-requests' =>
          'Too many attempts. Please wait a moment and try again.',
        _ => e.message ?? 'Sign-up failed. Please try again.',
      };
    }
    if (e is UsernameUnavailableException) {
      return 'This username is already taken. Please choose another one.';
    }
    if (e is FirebaseException) {
      return switch (e.code) {
        'permission-denied' =>
          'You don’t have permission to do that. Please try again later.',
        'unavailable' =>
          'Service temporarily unavailable. Please try again.',
        _ => 'Something went wrong. Please try again.',
      };
    }
    final text = e.toString();
    return text.replaceFirst(RegExp(r'^(Exception|Error|StateError|Bad state):\s*'), '');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.palette.background,
      body: AuroraBackground(
        child: SafeArea(
          child: Pk.scrollFrame(
           padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          child: Column(
            children: [
              Row(
                children: [
                  AuthBackButton(onTap: () => context.go('/login')),
                  const Spacer(),
                ],
              ),
              const AuthLogoLockup(size: 21),
              const SizedBox(height: 18),
              AuthCard(
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const AuthTitle('Create Your Account', fontSize: 22),
                      const SizedBox(height: 8),
                      const AuthSubtitle(
                        'Sign up to connect with friends, share your world, and '
                        'belong to a global community.',
                        fontSize: 13.5,
                      ),
                      const SizedBox(height: 20),
                      AuthField(
                        label: 'Full Name',
                        controller: _displayNameController,
                        hintText: 'e.g., Alex Johnson',
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.name],
                        validator: (val) => val == null || val.trim().isEmpty
                            ? 'Full name is required'
                            : null,
                      ),
                      const SizedBox(height: 14),
                      AuthField(
                        label: 'Username',
                        controller: _usernameController,
                        hintText: 'e.g., alexj',
                        textInputAction: TextInputAction.next,
                        validator: (val) {
                          final value = val?.trim() ?? '';
                          if (value.isEmpty) return 'Username is required';
                          final username = value.startsWith('@')
                              ? value.substring(1)
                              : value;
                          return UsernameValidator.validateFormat(username)
                              .errorMessage;
                        },
                      ),
                      if (_usernameAvailable) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Icon(Icons.check_circle,
                                size: 14, color: context.palette.positive),
                            SizedBox(width: 5),
                            Text('Username is available',
                                style: TextStyle(
                                    fontSize: 12,
                                    color: context.palette.positive)),
                          ],
                        ),
                      ],
                      const SizedBox(height: 14),
                      AuthField(
                        label: 'Email Address',
                        controller: _emailController,
                        hintText: 'e.g., alex@email.com',
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.email],
                        validator: (val) => val == null || !val.contains('@')
                            ? 'Enter a valid email'
                            : null,
                      ),
                      const SizedBox(height: 14),
                      AuthField(
                        label: 'Password',
                        controller: _passwordController,
                        hintText: 'Create a password',
                        obscureText: _obscurePassword,
                        textInputAction: TextInputAction.next,
                        onChanged: (_) => setState(() {}),
                        validator: (val) => val == null || val.length < 6
                            ? 'Password must be at least 6 characters'
                            : null,
                        suffixIcon: IconButton(
                          onPressed: () => setState(
                              () => _obscurePassword = !_obscurePassword),
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                            size: 20,
                            color: context.palette.textMuted,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      _StrengthBar(strength: _passwordStrength),
                      const SizedBox(height: 14),
                      AuthField(
                        label: 'Confirm Password',
                        controller: _confirmController,
                        hintText: 'Re-enter your password',
                        obscureText: _obscureConfirm,
                        textInputAction: TextInputAction.done,
                        validator: (val) => val != _passwordController.text
                            ? 'Passwords do not match'
                            : null,
                        suffixIcon: IconButton(
                          onPressed: () => setState(
                              () => _obscureConfirm = !_obscureConfirm),
                          icon: Icon(
                            _obscureConfirm
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                            size: 20,
                            color: context.palette.textMuted,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 24,
                            height: 24,
                            child: Checkbox(
                              value: _acceptedTerms,
                              onChanged: (v) =>
                                  setState(() => _acceptedTerms = v ?? false),
                              activeColor: context.palette.brand,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(5),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text.rich(
                                TextSpan(
                                  style: TextStyle(
                                      fontSize: 12.5,
                                      height: 1.45,
                                      color: context.palette.textSecondary),
                                  children: [
                                    TextSpan(text: 'I agree to Postgram\'s '),
                                    TextSpan(
                                      text: 'Terms of Service',
                                      style: TextStyle(
                                          color: context.palette.brand,
                                          fontWeight: FontWeight.w600),
                                    ),
                                    TextSpan(text: ' and '),
                                    TextSpan(
                                      text: 'Privacy Policy',
                                      style: TextStyle(
                                          color: context.palette.brand,
                                          fontWeight: FontWeight.w600),
                                    ),
                                    TextSpan(text: '.'),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      AuthPrimaryButton(
                        label: 'Create Account',
                        loading: _isLoading,
                        onPressed: _handleRegister,
                      ),
                      const SizedBox(height: 10),
                      Center(
                        child: Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text('Already have an account?',
                                style: TextStyle(
                                    fontSize: 13, color: context.palette.textSecondary)),
                            AuthTextLink(
                              label: 'Sign In',
                              onTap: () => context.go('/login'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}

/// Four-segment password strength meter shown under the password field.
class _StrengthBar extends StatelessWidget {
  const _StrengthBar({required this.strength});
  final int strength;

  @override
  Widget build(BuildContext context) {
    final colors = [
      context.palette.borderStrong,
      context.palette.negative,
      context.palette.caution,
      context.palette.positive,
      context.palette.positive,
    ];
    return Row(
      children: List.generate(4, (i) {
        final filled = i < strength;
        return Expanded(
          child: Container(
            height: 4,
            margin: EdgeInsets.only(right: i == 3 ? 0 : 5),
            decoration: BoxDecoration(
              color: colors[filled ? strength : 0],
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        );
      }),
    );
  }
}
