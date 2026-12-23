import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/utils/constants.dart';
import 'package:postgram/core/widgets/code_input_field.dart';
import 'package:postgram/features/two_factor_auth/models/two_factor_auth_model.dart';
import 'package:postgram/features/two_factor_auth/repositories/two_factor_auth_repository.dart';
import 'package:postgram/features/two_factor_auth/services/two_factor_auth_service.dart';

/// Enforces 2FA challenge immediately after primary authentication when the
/// signed-in account has 2FA enabled.
class TwoFactorLoginScreen extends StatefulWidget {
  const TwoFactorLoginScreen({super.key});

  @override
  State<TwoFactorLoginScreen> createState() => _TwoFactorLoginScreenState();
}

class _TwoFactorLoginScreenState extends State<TwoFactorLoginScreen> {
  final TwoFactorAuthRepository _repo = TwoFactorAuthRepository();
  final TwoFactorAuthService _service = TwoFactorAuthService();
  final TextEditingController _codeController = TextEditingController();
  final TextEditingController _backupController = TextEditingController();

  bool _loading = true;
  bool _verifying = false;
  bool _useBackupCode = false;
  String? _error;
  TwoFactorMethod _method = TwoFactorMethod.totp;

  @override
  void initState() {
    super.initState();
    _loadStatus();
  }

  @override
  void dispose() {
    _codeController.dispose();
    _backupController.dispose();
    super.dispose();
  }

  Future<void> _loadStatus() async {
    try {
      final model = await _repo.getTwoFactorAuth();
      if (!mounted) return;
      if (model == null || model.status != TwoFactorStatus.enabled) {
        context.go('/home');
        return;
      }
      setState(() {
        _method = model.method;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Could not load 2FA status: $e';
        });
      }
    }
  }

  Future<void> _verify() async {
    if (_verifying) return;
    final code = _useBackupCode
        ? _backupController.text.trim()
        : _codeController.text.trim();
    if (code.isEmpty) {
      setState(() => _error = 'Please enter your verification code.');
      return;
    }

    setState(() {
      _verifying = true;
      _error = null;
    });

    try {
      final ok = await _service.verifyTwoFactorCode(
        code: code,
        method: _useBackupCode ? TwoFactorMethod.backupCodes : _method,
      );
      if (!mounted) return;
      if (ok) {
        context.go('/home');
      } else {
        setState(() => _error = 'Invalid verification code. Please try again.');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Verification failed: $e');
      }
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  Future<void> _cancelAndSignOut() async {
    await FirebaseAuth.instance.signOut();
    if (mounted) context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _cancelAndSignOut();
      },
      child: Scaffold(
        backgroundColor: p.background,
        appBar: AppBar(
          backgroundColor: p.background,
          elevation: 0,
          leading: IconButton(
            icon: Icon(Icons.arrow_back_rounded, color: p.textPrimary),
            onPressed: _cancelAndSignOut,
          ),
          title: Text(
            'Two-Factor Verification',
            style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w700),
          ),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Icon(Icons.verified_user_rounded,
                              size: 64, color: p.brand),
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            _useBackupCode
                                ? 'Enter Backup Code'
                                : 'Enter Authenticator Code',
                            textAlign: TextAlign.center,
                            style: Theme.of(context)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            _useBackupCode
                                ? 'Enter one of your one-time recovery backup codes.'
                                : 'Enter the 6-digit code from your authenticator app to complete sign-in.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: p.textSecondary),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          if (_useBackupCode)
                            TextField(
                              controller: _backupController,
                              textCapitalization: TextCapitalization.characters,
                              decoration: const InputDecoration(
                                labelText: 'Backup code',
                                hintText: 'e.g. ABCD-1234',
                                border: OutlineInputBorder(),
                              ),
                              onSubmitted: (_) => _verify(),
                            )
                          else
                            CodeInputField(
                              controller: _codeController,
                              length: 6,
                              keyboardType: TextInputType.number,
                              onChanged: (v) {
                                if (v.length == 6) _verify();
                              },
                            ),
                          if (_error != null) ...[
                            const SizedBox(height: AppSpacing.md),
                            Text(
                              _error!,
                              textAlign: TextAlign.center,
                              style: TextStyle(color: p.negative, fontSize: 13),
                            ),
                          ],
                          const SizedBox(height: AppSpacing.lg),
                          SizedBox(
                            height: 48,
                            child: ElevatedButton(
                              onPressed: _verifying ? null : _verify,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: p.brand,
                                foregroundColor: p.onBrand,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              child: _verifying
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Text('Verify & Continue',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w700)),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          TextButton(
                            onPressed: _verifying
                                ? null
                                : () => setState(() {
                                      _useBackupCode = !_useBackupCode;
                                      _error = null;
                                    }),
                            child: Text(
                              _useBackupCode
                                  ? 'Use authenticator app code instead'
                                  : 'Use a backup code instead',
                            ),
                          ),
                          TextButton(
                            onPressed: _verifying ? null : _cancelAndSignOut,
                            child: Text(
                              'Cancel and sign out',
                              style: TextStyle(color: p.textMuted),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}
