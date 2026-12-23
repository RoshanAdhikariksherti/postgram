import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/authentication/widgets/password_requirements.dart';
import 'package:postgram/features/authentication/widgets/password_strength_indicator.dart';

/// ============================================================================
/// RESET PASSWORD SCREEN
/// ============================================================================
///
/// Screen for creating a new password after password reset request
/// Matches the UI design from the provided screenshot
///
/// ============================================================================

class ResetPasswordScreen extends ConsumerStatefulWidget {
  final String? token;
  final String? email;

  const ResetPasswordScreen({
    super.key,
    this.token,
    this.email,
  });

  @override
  ConsumerState<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _obscureNewPassword = true;
  bool _obscureConfirmPassword = true;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    if (_newPasswordController.text != _confirmPasswordController.text) {
      setState(() {
        _errorMessage = 'Passwords do not match';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final newPassword = _newPasswordController.text;
      final token = widget.token?.trim();
      final auth = ref.read(authRepositoryProvider);
      if (token != null && token.isNotEmpty) {
        await auth.confirmPasswordReset(code: token, newPassword: newPassword);
      } else if (auth.currentUser != null) {
        await auth.currentUser!.updatePassword(newPassword);
      } else {
        setState(() {
          _isLoading = false;
          _errorMessage =
              'Reset link token is missing or expired. Please request a new password reset email.';
        });
        return;
      }

      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password updated. Please sign in.')),
      );
      context.go('/login');
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = e.message ?? 'Could not reset password (${e.code}).';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Could not reset password: $e';
      });
    }
  }

  void _toggleObscureNewPassword() {
    setState(() {
      _obscureNewPassword = !_obscureNewPassword;
    });
  }

  void _toggleObscureConfirmPassword() {
    setState(() {
      _obscureConfirmPassword = !_obscureConfirmPassword;
    });
  }

  void _clearNewPassword() {
    _newPasswordController.clear();
  }

  void _clearConfirmPassword() {
    _confirmPasswordController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor:
          isDark ? context.palette.background : context.palette.card,
      appBar: AppBar(
        backgroundColor:
            isDark ? context.palette.background : context.palette.card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_rounded,
            color: context.palette.textPrimary,
            size: 24,
          ),
          onPressed: () => context.pop(),
        ),
        title: AppBarTitleWithLogo(child: Text(
          'Reset Password',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
            color: context.palette.textPrimary,
          ),
        )),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
          horizontal: DesignTokens.space5,
          vertical: DesignTokens.space6,
        ),
        child: Column(
          children: [
            // Lock icon with circular background
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: context.palette.brand.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Icon(
                  Icons.lock_rounded,
                  color: context.palette.brand,
                  size: 50,
                ),
              ),
            ),

            const SizedBox(height: DesignTokens.space6),

            // Title
            Text(
              'Create New Password',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: context.palette.textPrimary,
                fontSize: 28,
              ),
            ),

            const SizedBox(height: DesignTokens.space6),

            // Form
            Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // New Password field
                  Text(
                    'New Password',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: context.palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: DesignTokens.space2),
                  TextFormField(
                    controller: _newPasswordController,
                    obscureText: _obscureNewPassword,
                    decoration: InputDecoration(
                      hintText: 'Enter new password',
                      hintStyle: theme.textTheme.bodyMedium?.copyWith(
                        color: context.palette.textMuted,
                      ),
                      filled: true,
                      fillColor: context.palette.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(
                          DesignTokens.radiusLg,
                        ),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(
                          DesignTokens.radiusLg,
                        ),
                        borderSide: BorderSide(
                          color: context.palette.border,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(
                          DesignTokens.radiusLg,
                        ),
                        borderSide: BorderSide(
                          color: context.palette.brand,
                          width: 2,
                        ),
                      ),
                      errorBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(
                          DesignTokens.radiusLg,
                        ),
                        borderSide: BorderSide(
                          color: context.palette.negative,
                          width: 2,
                        ),
                      ),
                      suffixIcon: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: Icon(
                              _obscureNewPassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              color: context.palette.textMuted,
                            ),
                            onPressed: _toggleObscureNewPassword,
                          ),
                          IconButton(
                            icon: Icon(
                              Icons.close_rounded,
                              color: context.palette.textMuted,
                              size: 18,
                            ),
                            onPressed: _clearNewPassword,
                          ),
                        ],
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: DesignTokens.space4,
                        vertical: DesignTokens.space3,
                      ),
                    ),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: context.palette.textPrimary,
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter a new password';
                      }
                      if (value.length < 8) {
                        return 'Password must be at least 8 characters';
                      }
                      return null;
                    },
                    onChanged: (value) => setState(() {}),
                  ),

                  // Password strength indicator
                  PasswordStrengthIndicator(
                    strength: PasswordStrengthIndicator.calculateStrength(
                      _newPasswordController.text,
                    ),
                    label: 'Password strength',
                  ),

                  const SizedBox(height: DesignTokens.space4),

                  // Confirm New Password field
                  Text(
                    'Confirm New Password',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: context.palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: DesignTokens.space2),
                  TextFormField(
                    controller: _confirmPasswordController,
                    obscureText: _obscureConfirmPassword,
                    decoration: InputDecoration(
                      hintText: 'Re-enter new password',
                      hintStyle: theme.textTheme.bodyMedium?.copyWith(
                        color: context.palette.textMuted,
                      ),
                      filled: true,
                      fillColor: context.palette.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(
                          DesignTokens.radiusLg,
                        ),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(
                          DesignTokens.radiusLg,
                        ),
                        borderSide: BorderSide(
                          color: context.palette.border,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(
                          DesignTokens.radiusLg,
                        ),
                        borderSide: BorderSide(
                          color: context.palette.brand,
                          width: 2,
                        ),
                      ),
                      errorBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(
                          DesignTokens.radiusLg,
                        ),
                        borderSide: BorderSide(
                          color: context.palette.negative,
                          width: 2,
                        ),
                      ),
                      suffixIcon: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: Icon(
                              _obscureConfirmPassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              color: context.palette.textMuted,
                            ),
                            onPressed: _toggleObscureConfirmPassword,
                          ),
                          IconButton(
                            icon: Icon(
                              Icons.close_rounded,
                              color: context.palette.textMuted,
                              size: 18,
                            ),
                            onPressed: _clearConfirmPassword,
                          ),
                        ],
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: DesignTokens.space4,
                        vertical: DesignTokens.space3,
                      ),
                    ),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: context.palette.textPrimary,
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please confirm your new password';
                      }
                      if (value != _newPasswordController.text) {
                        return 'Passwords do not match';
                      }
                      return null;
                    },
                  ),

                  const SizedBox(height: DesignTokens.space4),

                  // Password requirements
                  PasswordRequirements(
                    password: _newPasswordController.text,
                  ),

                  // Error message
                  if (_errorMessage != null) ...[
                    const SizedBox(height: DesignTokens.space3),
                    Text(
                      _errorMessage!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: context.palette.negative,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],

                  const SizedBox(height: DesignTokens.space8),

                  // Update Password button
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _handleSubmit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: context.palette.brand,
                        foregroundColor: context.palette.onBrand,
                        padding: const EdgeInsets.symmetric(
                          vertical: DesignTokens.space4,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            DesignTokens.radiusFull,
                          ),
                        ),
                        elevation: 0,
                        minimumSize: const Size.fromHeight(56),
                      ),
                      child: _isLoading
                          ? CircularProgressIndicator(
                              color: context.palette.onBrand,
                              strokeWidth: 2,
                            )
                          : Text(
                              'Update Password',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: context.palette.onBrand,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
