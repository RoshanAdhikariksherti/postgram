import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/authentication/services/email_otp_service.dart';
import 'package:postgram/features/authentication/widgets/auth_ui.dart';

/// Unified 6-digit verification code screen supporting both Email OTP
/// ([EmailOtpService]) and Phone SMS OTP ([FirebaseAuth.verifyPhoneNumber]).
class VerificationCodeScreen extends ConsumerStatefulWidget {
  const VerificationCodeScreen({
    super.key,
    this.destination = '',
    this.isPhone = false,
    this.verificationId,
    this.nextRoute = '/setup-complete',
  });

  final String destination;
  final bool isPhone;
  final String? verificationId;
  final String nextRoute;

  @override
  ConsumerState<VerificationCodeScreen> createState() =>
      _VerificationCodeScreenState();
}

class _VerificationCodeScreenState
    extends ConsumerState<VerificationCodeScreen> {
  static const int _codeLength = 6;
  final List<TextEditingController> _controllers =
      List.generate(_codeLength, (_) => TextEditingController());
  final List<FocusNode> _focusNodes =
      List.generate(_codeLength, (_) => FocusNode());

  String? _activeVerificationId;
  int _secondsLeft = 60;
  Timer? _timer;
  bool _verifying = false;
  bool _resending = false;
  String? _error;

  String get _code => _controllers.map((c) => c.text.trim()).join();

  @override
  void initState() {
    super.initState();
    _activeVerificationId = widget.verificationId;
    _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final c in _controllers) {
      c.dispose();
    }
    for (final f in _focusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _secondsLeft = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_secondsLeft <= 1) {
        timer.cancel();
        setState(() => _secondsLeft = 0);
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  Future<void> _resend() async {
    if (_secondsLeft > 0 || _resending) return;
    setState(() {
      _resending = true;
      _error = null;
    });
    try {
      if (widget.isPhone) {
        final phone = widget.destination.trim();
        if (phone.isEmpty) {
          throw StateError('Phone number is missing.');
        }
        await ref
            .read(authRepositoryProvider)
            .verifyPhoneNumberWithResend(
              phoneNumber: phone,
              onVerificationCompleted: (_) {},
              onVerificationFailed: (e) {
                if (mounted) {
                  setState(() => _error = e.message ?? 'Could not resend SMS.');
                }
              },
              onCodeSent: (verificationId, _) {
                if (mounted) {
                  setState(() => _activeVerificationId = verificationId);
                  _startTimer();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Verification code resent.')),
                  );
                }
              },
              onAutoRetrievalTimeout: (verificationId) {
                _activeVerificationId = verificationId;
              },
            );
      } else {
        final sent = await EmailOtpService().sendCode();
        if (!mounted) return;
        if (sent) {
          _startTimer();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Verification code resent to email.')),
          );
        } else {
          setState(() => _error = 'Could not resend verification email.');
        }
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  Future<void> _verify() async {
    final code = _code;
    if (code.length < _codeLength) {
      setState(() => _error = 'Enter all 6 digits.');
      return;
    }
    setState(() {
      _verifying = true;
      _error = null;
    });
    try {
      if (widget.isPhone) {
        final vid = _activeVerificationId;
        if (vid == null || vid.isEmpty) {
          throw StateError('Verification session expired. Request a new code.');
        }
        final credential = PhoneAuthProvider.credential(
          verificationId: vid,
          smsCode: code,
        );
        final authRepository = ref.read(authRepositoryProvider);
        final currentUser = authRepository.currentUser;
        if (currentUser != null && currentUser.phoneNumber == null) {
          await currentUser.linkWithCredential(credential);
        } else {
          await authRepository.signInWithCredential(credential);
        }
      } else {
        final ok = await EmailOtpService().verifyCode(code);
        if (!ok) {
          throw StateError('Invalid or expired verification code.');
        }
      }
      if (!mounted) return;
      context.go(widget.nextRoute);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final targetLabel = widget.destination.isNotEmpty
        ? widget.destination
        : (widget.isPhone ? 'your phone number' : 'your email address');

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.background,
        elevation: 0,
        leading: AuthBackButton(
          onTap: () =>
              context.canPop() ? context.pop() : context.go('/login'),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Enter Verification Code',
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'We sent a 6-digit verification code to $targetLabel.',
                style: TextStyle(
                  color: palette.textSecondary,
                  fontSize: 14,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 28),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(_codeLength, (index) {
                  return Expanded(
                    child: TextField(
                      controller: _controllers[index],
                      focusNode: _focusNodes[index],
                      textAlign: TextAlign.center,
                      keyboardType: TextInputType.number,
                      maxLength: 1,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                      decoration: InputDecoration(
                        counterText: '',
                        filled: true,
                        fillColor: palette.surface,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: palette.border),
                        ),
                      ),
                      onChanged: (val) {
                        if (val.isNotEmpty && index < _codeLength - 1) {
                          _focusNodes[index + 1].requestFocus();
                        } else if (val.isEmpty && index > 0) {
                          _focusNodes[index - 1].requestFocus();
                        }
                      },
                    ),
                  );
                }),
              ),
              if (_error != null) ...[
                const SizedBox(height: 14),
                Text(
                  _error!,
                  style: TextStyle(color: palette.negative, fontSize: 13),
                ),
              ],
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  onPressed: _verifying ? null : _verify,
                  child: _verifying
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Verify Code'),
                ),
              ),
              const SizedBox(height: 16),
              Center(
                child: TextButton(
                  onPressed: _secondsLeft > 0 || _resending ? null : _resend,
                  child: Text(
                    _secondsLeft > 0
                        ? 'Resend code in ${_secondsLeft}s'
                        : 'Resend code',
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
