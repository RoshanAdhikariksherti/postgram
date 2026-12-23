import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/authentication/widgets/auth_ui.dart';

/// Dedicated SMS phone verification screen wired to Firebase Auth phone OTP.
class SmsVerifyScreen extends ConsumerStatefulWidget {
  const SmsVerifyScreen({super.key, this.initialPhone});

  final String? initialPhone;

  @override
  ConsumerState<SmsVerifyScreen> createState() => _SmsVerifyScreenState();
}

class _SmsVerifyScreenState extends ConsumerState<SmsVerifyScreen> {
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _otpController = TextEditingController();

  String? _verificationId;
  int? _resendToken;
  bool _codeSent = false;
  bool _busy = false;
  int _countdown = 0;
  Timer? _timer;
  String? _error;

  @override
  void initState() {
    super.initState();
    final existing = widget.initialPhone ??
        ref.read(authRepositoryProvider).currentUser?.phoneNumber ??
        '';
    if (existing.isNotEmpty) {
      _phoneController.text = existing;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _phoneController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  void _startCountdown() {
    _timer?.cancel();
    setState(() => _countdown = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_countdown <= 1) {
        t.cancel();
        setState(() => _countdown = 0);
      } else {
        setState(() => _countdown--);
      }
    });
  }

  Future<void> _sendSms() async {
    final phone = _phoneController.text.trim();
    if (!phone.startsWith('+') || phone.length < 8) {
      setState(() =>
          _error = 'Enter a valid phone number in E.164 format (e.g. +977...).');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });

    await ref
        .read(authRepositoryProvider)
        .verifyPhoneNumberWithResend(
          phoneNumber: phone,
          forceResendingToken: _resendToken,
          onVerificationCompleted: (credential) async {
            await _applyCredential(credential);
          },
          onVerificationFailed: (e) {
            if (!mounted) return;
            setState(() {
              _busy = false;
              _error = e.message ?? 'SMS verification failed.';
            });
          },
          onCodeSent: (verificationId, resendToken) {
            if (!mounted) return;
            setState(() {
              _verificationId = verificationId;
              _resendToken = resendToken;
              _codeSent = true;
              _busy = false;
            });
            _startCountdown();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('SMS code sent to $phone')),
            );
          },
          onAutoRetrievalTimeout: (verificationId) {
            _verificationId = verificationId;
          },
        );
  }

  Future<void> _verifySmsCode() async {
    final code = _otpController.text.trim();
    final vid = _verificationId;
    if (vid == null || vid.isEmpty) {
      setState(() => _error = 'Request an SMS code first.');
      return;
    }
    if (code.length < 6) {
      setState(() => _error = 'Enter the 6-digit SMS code.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final credential = PhoneAuthProvider.credential(
      verificationId: vid,
      smsCode: code,
    );
    await _applyCredential(credential);
  }

  Future<void> _applyCredential(PhoneAuthCredential credential) async {
    try {
      final authRepository = ref.read(authRepositoryProvider);
      final user = authRepository.currentUser;
      if (user != null) {
        await user.linkWithCredential(credential);
        await user.reload();
      } else {
        await authRepository.signInWithCredential(credential);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Phone number verified!')),
      );
      if (context.canPop()) {
        context.pop(true);
      } else {
        context.go('/home');
      }
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message ?? 'Invalid SMS code.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.background,
        elevation: 0,
        leading: AuthBackButton(
          onTap: () =>
              context.canPop() ? context.pop() : context.go('/login'),
        ),
        title: const AppBarTitleWithLogo(child: Text('SMS Verification')),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _codeSent ? 'Enter SMS Code' : 'Verify Your Phone',
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _codeSent
                    ? 'Enter the 6-digit code sent to ${_phoneController.text.trim()}.'
                    : 'We will send a one-time SMS code via Firebase Auth.',
                style: TextStyle(color: palette.textSecondary, fontSize: 14),
              ),
              const SizedBox(height: 22),
              TextField(
                controller: _phoneController,
                enabled: !_codeSent && !_busy,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: 'Phone number (+country code)',
                  hintText: '+9779800000000',
                  prefixIcon: const Icon(Icons.phone_rounded),
                  filled: true,
                  fillColor: palette.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              if (_codeSent) ...[
                const SizedBox(height: 14),
                TextField(
                  controller: _otpController,
                  enabled: !_busy,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  decoration: InputDecoration(
                    labelText: '6-digit SMS code',
                    prefixIcon: const Icon(Icons.sms_outlined),
                    filled: true,
                    fillColor: palette.surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(_error!, style: TextStyle(color: palette.negative)),
              ],
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  onPressed:
                      _busy ? null : (_codeSent ? _verifySmsCode : _sendSms),
                  child: _busy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(_codeSent ? 'Verify SMS Code' : 'Send SMS Code'),
                ),
              ),
              if (_codeSent) ...[
                const SizedBox(height: 12),
                Center(
                  child: TextButton(
                    onPressed: _countdown > 0 || _busy ? null : _sendSms,
                    child: Text(
                      _countdown > 0
                          ? 'Resend SMS in ${_countdown}s'
                          : 'Resend SMS Code',
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
