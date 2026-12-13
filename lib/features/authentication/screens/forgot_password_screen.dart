import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/authentication/widgets/auth_ui.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Password reset request screen.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _isLoading = true);
    try {
      await ref
          .read(authRepositoryProvider)
          .sendPasswordResetEmail(_emailController.text.trim());
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Reset link sent. Check your inbox.'),
          backgroundColor: context.palette.positive,
        ),
      );
      context.go('/login');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not send reset link: $e'),
          backgroundColor: context.palette.negative,
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.palette.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            children: [
              Row(children: [
                AuthBackButton(onTap: () => context.go('/login'))
              ]),
              const SizedBox(height: 6),
              const AuthLogoLockup(size: 21, showTagline: false),
              const SizedBox(height: 22),
              AuthCard(
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Center(child: _ShieldArt()),
                      const SizedBox(height: 22),
                      const AuthTitle('Forgot Password?', fontSize: 22),
                      const SizedBox(height: 10),
                      const AuthSubtitle(
                        'Don\'t worry, it happens. Enter the email address '
                        'associated with your Postgram account, and we\'ll send '
                        'you a link to reset your password.',
                        fontSize: 13.5,
                      ),
                      const SizedBox(height: 22),
                      AuthField(
                        label: 'Email Address',
                        controller: _emailController,
                        hintText: 'example@email.com',
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) => _handleSubmit(),
                        validator: (val) => val == null || !val.contains('@')
                            ? 'Please enter a valid email address'
                            : null,
                      ),
                      const SizedBox(height: 18),
                      AuthPrimaryButton(
                        label: 'Send Reset Link',
                        loading: _isLoading,
                        onPressed: _handleSubmit,
                      ),
                      const SizedBox(height: 8),
                      AuthTextLink(
                        label: 'Back to Sign In',
                        onTap: () => context.go('/login'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShieldArt extends StatelessWidget {
  const _ShieldArt();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 148,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 140,
            height: 140,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: context.palette.brand.withValues(alpha: 0.12),
            ),
          ),
          Icon(Icons.shield_rounded, size: 92, color: context.palette.brand),
          Positioned(
            bottom: 26,
            child: Icon(Icons.lock_rounded, size: 34, color: context.palette.onBrand),
          ),
        ],
      ),
    );
  }
}
