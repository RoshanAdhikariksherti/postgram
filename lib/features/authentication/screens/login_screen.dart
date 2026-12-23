import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:postgram/core/effects/aurora_background.dart';
import 'package:postgram/core/effects/staggered_reveal.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/postgram_ui_kit.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/two_factor_auth/repositories/two_factor_auth_repository.dart';
import 'package:postgram/features/authentication/repositories/google_auth_exception.dart';
import 'package:postgram/features/authentication/widgets/auth_ui.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  bool _isGoogleLoading = false;
  bool _rememberMe = true;
  bool _obscurePassword = true;

  @override
  void initState() {
    super.initState();
    // On web a Google (or other) `signInWithRedirect` returns the browser to
    // the current URL — which is /login — so nothing else consumes the pending
    // redirect result and the router never re-evaluates its auth redirect. The
    // user lands back here already authenticated but staring at the login form.
    WidgetsBinding.instance.addPostFrameCallback((_) => _resumePendingSignIn());
  }

  /// Consumes a pending web redirect result and, when a session is (or becomes)
  /// present, moves the user off the login screen.
  Future<void> _resumePendingSignIn() async {
    if (!mounted) return;
    if (kIsWeb) {
      try {
        await ref.read(authRepositoryProvider).completeWebRedirectSignIn();
      } catch (e) {
        if (kDebugMode) debugPrint('Web redirect resume failed: $e');
      }
    }
    if (!mounted) return;
    await _redirectIfSignedIn(ref.read(authRepositoryProvider).currentUser);
  }

  Future<void> _redirectIfSignedIn(User? user) async {
    if (user == null || !mounted) return;
    try {
      final has2fa = await TwoFactorAuthRepository().isTwoFactorEnabled();
      if (!mounted) return;
      context.go(has2fa ? '/two-factor-challenge' : '/home');
    } catch (e) {
      if (kDebugMode) debugPrint('Post-sign-in 2FA check failed: $e');
      if (mounted) context.go('/home');
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: context.palette.negative,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    try {
      if (kIsWeb) {
        await ref.read(authRepositoryProvider).setPersistence(
          _rememberMe ? Persistence.LOCAL : Persistence.SESSION,
        );
      }
      final email = _emailController.text.trim();
      final credential = await ref
          .read(authRepositoryProvider)
          .signInWithEmail(
            email: email,
            password: _passwordController.text.trim(),
          );
      if (!mounted) return;
      final user = credential.user;
      if (user != null && !user.emailVerified) {
        context.go(
          '/verify-email',
          extra: {
            'email': user.email ?? email,
            'displayName': user.displayName,
          },
        );
        return;
      }
      final has2fa = await TwoFactorAuthRepository().isTwoFactorEnabled();
      if (!mounted) return;
      context.go(has2fa ? '/two-factor-challenge' : '/home');
    } catch (e) {
      if (mounted) _showError('Login failed: ${_friendlyAuthError(e)}');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleGoogleLogin() async {
    final repo = ref.read(authRepositoryProvider);
    final saved = await repo.getSavedGoogleAccounts();
    if (!mounted) return;

    String? chosenHint;
    if (saved.isNotEmpty) {
      final selection = await showModalBottomSheet<_GoogleAccountChoice>(
        context: context,
        backgroundColor: context.palette.elevated,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (ctx) {
          var accounts = List<SavedGoogleAccount>.from(saved);
          return StatefulBuilder(
            builder: (ctx, setSheetState) {
              final palette = ctx.palette;
              return SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Choose a Google account',
                        style: TextStyle(
                          fontSize: DesignTokens.fontHeading,
                          fontWeight: FontWeight.w700,
                          color: palette.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Select a signed-in Google account or use another account',
                        style: TextStyle(
                          fontSize: DesignTokens.fontBodySm,
                          color: palette.textMuted,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ...accounts.map((acc) {
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            backgroundColor: palette.brandSoft,
                            backgroundImage: acc.photoUrl != null
                                ? NetworkImage(acc.photoUrl!)
                                : null,
                            child: acc.photoUrl == null
                                ? Text(
                                    acc.displayName.isNotEmpty
                                        ? acc.displayName[0].toUpperCase()
                                        : 'G',
                                    style: TextStyle(color: palette.brand),
                                  )
                                : null,
                          ),
                          title: Text(
                            acc.displayName,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: palette.textPrimary,
                            ),
                          ),
                          subtitle: Text(
                            acc.email,
                            style: TextStyle(color: palette.textMuted),
                          ),
                          trailing: IconButton(
                            tooltip: 'Remove from list',
                            icon: Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: palette.textMuted,
                            ),
                            onPressed: () async {
                              await repo.removeSavedGoogleAccount(acc.email);
                              setSheetState(() {
                                accounts = accounts
                                    .where((a) => a.email != acc.email)
                                    .toList();
                              });
                            },
                          ),
                          onTap: () => Navigator.pop(
                            ctx,
                            _GoogleAccountChoice(loginHint: acc.email),
                          ),
                        );
                      }),
                      Divider(color: palette.border),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          backgroundColor: palette.brandSoft,
                          child: Icon(
                            Icons.person_add_alt_1_rounded,
                            color: palette.brand,
                          ),
                        ),
                        title: Text(
                          'Use another Google account',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: palette.textPrimary,
                          ),
                        ),
                        onTap: () =>
                            Navigator.pop(ctx, const _GoogleAccountChoice()),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      );
      if (selection == null || !mounted) return;
      chosenHint = selection.loginHint;
    }

    setState(() => _isGoogleLoading = true);
    try {
      final credential = await repo.signInWithGoogle(loginHint: chosenHint);
      if (credential != null && mounted) {
        final has2fa = await TwoFactorAuthRepository().isTwoFactorEnabled();
        if (mounted) {
          context.go(has2fa ? '/two-factor-challenge' : '/home');
        }
      }
    } catch (e) {
      if (mounted) {
        _showError('Google sign-in failed: ${_friendlyAuthError(e)}');
      }
    } finally {
      if (mounted) setState(() => _isGoogleLoading = false);
    }
  }

  String _friendlyAuthError(Object error) {
    if (error is GoogleAuthException) return error.message;
    if (error is FirebaseAuthException) {
      if (error.message?.toLowerCase().contains(
            'requested action is invalid',
          ) ??
          false) {
        return 'Firebase rejected the Google sign-in request. Enable Google '
            'sign-in, add this domain to Firebase Auth authorized domains, '
            'and check the web OAuth client.';
      }
      return switch (error.code) {
        'user-not-found' => 'No account found with this email.',
        'wrong-password' => 'Incorrect password.',
        'invalid-credential' =>
          'Invalid credentials provided. Check your email and password.',
        'operation-not-allowed' =>
          'This sign-in method is not enabled in Firebase Console.',
        'configuration-not-found' =>
          'Firebase Authentication is not enabled yet in the Firebase Console.',
        'account-exists-with-different-credential' =>
          'An account already exists with the same email using another provider.',
        'api-key-not-valid' || 'invalid-api-key' =>
          'Firebase API key is not configured for this platform.',
        'network-request-failed' => 'No network connection. Please try again.',
        'popup-closed-by-user' ||
        'web-popup-closed-by-user' => 'Google sign-in was cancelled.',
        'popup-blocked' => 'Allow popups in your browser and try again.',
        'unauthorized-domain' =>
          'Add this website domain to Firebase Authentication authorized domains.',
        'missing-initial-state' =>
          'Google sign-in lost its browser state. Open Postgram in a normal '
              'browser tab, allow cookies and site storage, then try again.',
        'web-storage-unsupported' =>
          'This browser is blocking sign-in storage. Allow cookies and site '
              'storage, or use a supported browser.',
        'invalid-action' =>
          'Firebase rejected the Google sign-in request. Check that Google is '
              'enabled and the web OAuth client is configured correctly.',
        _ => error.message ?? error.code,
      };
    }
    if (error is GoogleSignInException) {
      if (error.code == GoogleSignInExceptionCode.canceled) {
        return 'Google sign-in was cancelled.';
      }
      return error.description ?? 'Google sign-in failed. Please try again.';
    }
    if (error is PlatformException) {
      if (error.code == 'sign_in_failed' &&
          (error.message?.contains('10') ?? false)) {
        return 'Google Sign-In configuration error (ApiException: 10). Add SHA-1 fingerprint to Firebase Console.';
      }
      return error.message ?? error.code;
    }
    return error.toString();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    // Single live auth stream as the source of truth: whenever a session
    // appears while this screen is visible, leave it. Covers the redirect
    // return and any signed-in state the form did not itself trigger.
    ref.listen<User?>(
      authStateProvider.select((s) => s.valueOrNull),
      (previous, next) => _redirectIfSignedIn(next),
    );
    return Scaffold(
      backgroundColor: palette.background,
      body: AuroraBackground(
        child: SafeArea(
          child: Pk.scrollFrame(
            padding: const EdgeInsets.fromLTRB(
              DesignTokens.space5,
              DesignTokens.space6,
              DesignTokens.space5,
              DesignTokens.space8,
            ),
            child: Column(
              children: [
                const StaggeredReveal(
                  child: AuthLogoLockup(size: 21, showTagline: false),
                ),
                const SizedBox(height: DesignTokens.space6),
                AuthCard(
                  child: Form(
                    key: _formKey,
                    child: AutofillGroup(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AuthField(
                            label: 'Email or username',
                            controller: _emailController,
                            hintText: 'you@example.com',
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.email],
                            validator: (value) {
                              final v = (value ?? '').trim();
                              if (v.isEmpty) {
                                return 'Enter your email or username';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: DesignTokens.space4),
                          AuthField(
                            label: 'Password',
                            controller: _passwordController,
                            hintText: 'Enter your password',
                            obscureText: _obscurePassword,
                            textInputAction: TextInputAction.done,
                            autofillHints: const [AutofillHints.password],
                            onFieldSubmitted: (_) => _handleLogin(),
                            validator: (value) => (value ?? '').isEmpty
                                ? 'Enter your password'
                                : null,
                            suffixIcon: IconButton(
                              tooltip: _obscurePassword
                                  ? 'Show password'
                                  : 'Hide password',
                              onPressed: () => setState(
                                () => _obscurePassword = !_obscurePassword,
                              ),
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                                size: 20,
                                color: palette.textMuted,
                              ),
                            ),
                          ),
                          const SizedBox(height: DesignTokens.space2),
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              InkWell(
                                borderRadius: BorderRadius.circular(
                                  DesignTokens.radiusSm,
                                ),
                                onTap: () =>
                                    setState(() => _rememberMe = !_rememberMe),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: DesignTokens.space2,
                                    horizontal: DesignTokens.space1,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      SizedBox(
                                        width: 22,
                                        height: 22,
                                        child: Checkbox(
                                          value: _rememberMe,
                                          onChanged: (v) => setState(
                                            () => _rememberMe = v ?? false,
                                          ),
                                          activeColor: palette.brand,
                                          materialTapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              5,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(
                                        width: DesignTokens.space2,
                                      ),
                                      Flexible(
                                        child: Text(
                                          'Remember me',
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: DesignTokens.fontBodySm,
                                            fontWeight: FontWeight.w500,
                                            color: palette.textPrimary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: () =>
                                    context.push('/forgot-password'),
                                style: TextButton.styleFrom(
                                  foregroundColor: palette.brand,
                                  padding: EdgeInsets.zero,
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                child: Text(
                                  'Forgot password?',
                                  style: TextStyle(
                                    fontSize: DesignTokens.fontBodySm,
                                    fontWeight: FontWeight.w600,
                                    color: palette.brand,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: DesignTokens.space5),
                          AuthPrimaryButton(
                            label: 'Sign in',
                            loading: _isLoading,
                            onPressed: _handleLogin,
                          ),
                          const SizedBox(height: DesignTokens.space5),
                          const AuthOrDivider(),
                          const SizedBox(height: DesignTokens.space4),
                          AuthSocialButton(
                            label: 'Continue with Google',
                            icon: const _GoogleIcon(size: 20),
                            onPressed: _isGoogleLoading
                                ? null
                                : _handleGoogleLogin,
                          ),
                          const SizedBox(height: DesignTokens.space3),
                          AuthSocialButton(
                            label: 'Continue with Phone Number',
                            icon: Icon(
                              Icons.phone_rounded,
                              size: 20,
                              color: palette.textPrimary,
                            ),
                            onPressed: () => context.push('/phone-auth'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: DesignTokens.space5),
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      "Don't have an account?",
                      style: TextStyle(
                        fontSize: 14,
                        color: palette.textSecondary,
                      ),
                    ),
                    const SizedBox(width: DesignTokens.space1),
                    AuthTextLink(
                      label: 'Sign up',
                      onTap: () => context.push('/register'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GoogleAccountChoice {
  const _GoogleAccountChoice({this.loginHint});
  final String? loginHint;
}

/// Google "G" mark using Google's official brand colors.
class _GoogleIcon extends StatelessWidget {
  final double size;
  const _GoogleIcon({this.size = 20});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(size: Size(size, size), painter: _GoogleIconPainter());
  }
}

class _GoogleIconPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final strokeWidth = size.width * 0.22;
    final radius = (size.width - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;

    paint.color = const Color(0xFFEA4335);
    canvas.drawArc(rect, -2.35, 1.55, false, paint);

    paint.color = const Color(0xFFFBBC05);
    canvas.drawArc(rect, -3.92, 1.57, false, paint);

    paint.color = const Color(0xFF34A853);
    canvas.drawArc(rect, 0.78, 1.57, false, paint);

    paint.color = const Color(0xFF4285F4);
    canvas.drawArc(rect, -0.8, 1.58, false, paint);

    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;
    canvas.drawLine(
      Offset(center.dx - 1, center.dy),
      Offset(size.width, center.dy),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
