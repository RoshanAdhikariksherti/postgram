import 'package:flutter/material.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/widgets/custom_button.dart';
import 'package:postgram/core/widgets/custom_text_field.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';

class PhoneAuthScreen extends ConsumerStatefulWidget {
  const PhoneAuthScreen({super.key});

  @override
  ConsumerState<PhoneAuthScreen> createState() => _PhoneAuthScreenState();
}

class _PhoneAuthScreenState extends ConsumerState<PhoneAuthScreen> {
  final _phoneController = TextEditingController();
  final _otpController = TextEditingController();
  String? _verificationId;
  bool _codeSent = false;
  bool _isLoading = false;

  @override
  void dispose() {
    _phoneController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  void _sendOTP() async {
    final phone = _phoneController.text.trim();
    if (phone.isEmpty || !phone.startsWith('+')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Enter valid phone number with country code (e.g. +1...)',
          ),
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    await ref.read(authRepositoryProvider).verifyPhoneNumber(
          phoneNumber: phone,
          onCodeSent: (verificationId) {
            setState(() {
              _verificationId = verificationId;
              _codeSent = true;
              _isLoading = false;
            });
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('OTP verification code sent!')),
            );
          },
          onVerificationFailed: (e) {
            setState(() => _isLoading = false);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Verification failed: ${e.message}'),
                backgroundColor: context.palette.negative,
              ),
            );
          },
          onVerificationCompleted: (credential) async {
            await ref
                .read(authRepositoryProvider)
                .currentUser
                ?.linkWithCredential(credential);
            if (mounted) context.go('/home');
          },
        );
  }

  void _verifyOTP() async {
    final smsCode = _otpController.text.trim();
    if (smsCode.length != 6 || _verificationId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid 6-digit OTP code')),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      await ref
          .read(authRepositoryProvider)
          .signInWithOTP(verificationId: _verificationId!, smsCode: smsCode);
      if (mounted) context.go('/home');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Invalid OTP code: $e'),
            backgroundColor: context.palette.negative,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: AppBarTitleWithLogo(child: const Text('Phone Number Verification'))),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(
                  Icons.phone_android_rounded,
                  size: 64,
                  color: context.palette.brand,
                ),
                const SizedBox(height: 24),
                Text(
                  _codeSent
                      ? 'Enter 6-Digit OTP Code'
                      : 'Enter Your Phone Number',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Text(
                  _codeSent
                      ? 'We have sent an SMS code to ${_phoneController.text}'
                      : 'We will send a verification code to authenticate your account',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: context.palette.textSecondary,
                      ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),
                if (!_codeSent) ...[
                  CustomTextField(
                    controller: _phoneController,
                    hintText: '+1 555 123 4567',
                    prefixIcon: Icons.phone,
                    keyboardType: TextInputType.phone,
                  ),
                  const SizedBox(height: 24),
                  CustomButton(
                    text: 'Send Verification Code',
                    isLoading: _isLoading,
                    onPressed: _sendOTP,
                  ),
                ] else ...[
                  CustomTextField(
                    controller: _otpController,
                    hintText: '123456',
                    prefixIcon: Icons.lock_clock_outlined,
                    keyboardType: TextInputType.number,
                  ),
                  const SizedBox(height: 24),
                  CustomButton(
                    text: 'Verify & Sign In',
                    isLoading: _isLoading,
                    onPressed: _verifyOTP,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
