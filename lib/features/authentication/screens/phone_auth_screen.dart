import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/widgets/custom_button.dart';
import 'package:postgram/core/widgets/custom_text_field.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';

class _CountryEntry {
  final String name;
  final String code;
  final String flag;
  final bool enabled;
  const _CountryEntry(this.name, this.code, this.flag, {this.enabled = false});
}

const _countries = <_CountryEntry>[
  _CountryEntry('Nepal', '+977', '\u{1F1F3}\u{1F1F5}', enabled: true),
  _CountryEntry('India', '+91', '\u{1F1EE}\u{1F1F3}'),
  _CountryEntry('United States', '+1', '\u{1F1FA}\u{1F1F8}'),
  _CountryEntry('United Kingdom', '+44', '\u{1F1EC}\u{1F1E7}'),
  _CountryEntry('Australia', '+61', '\u{1F1E6}\u{1F1FA}'),
  _CountryEntry('Canada', '+1', '\u{1F1E8}\u{1F1E6}'),
  _CountryEntry('China', '+86', '\u{1F1E8}\u{1F1F3}'),
  _CountryEntry('Japan', '+81', '\u{1F1EF}\u{1F1F5}'),
  _CountryEntry('South Korea', '+82', '\u{1F1F0}\u{1F1F7}'),
  _CountryEntry('Germany', '+49', '\u{1F1E9}\u{1F1EA}'),
  _CountryEntry('France', '+33', '\u{1F1EB}\u{1F1F7}'),
  _CountryEntry('UAE', '+971', '\u{1F1E6}\u{1F1E6}'),
  _CountryEntry('Saudi Arabia', '+966', '\u{1F1F8}\u{1F1E6}'),
  _CountryEntry('Qatar', '+974', '\u{1F1F6}\u{1F1E6}'),
  _CountryEntry('Singapore', '+65', '\u{1F1F8}\u{1F1EC}'),
  _CountryEntry('Malaysia', '+60', '\u{1F1F2}\u{1F1FE}'),
  _CountryEntry('Thailand', '+66', '\u{1F1F9}\u{1F1FF}'),
  _CountryEntry('Bhutan', '+975', '\u{1F1E7}\u{1F1F9}'),
  _CountryEntry('Bangladesh', '+880', '\u{1F1E7}\u{1F1EC}'),
  _CountryEntry('Pakistan', '+92', '\u{1F1F5}\u{1F1F0}'),
];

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
  _CountryEntry _selectedCountry = _countries[0]; // Nepal default

  @override
  void dispose() {
    _phoneController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  void _showCountryPicker() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.palette.elevated,
      showDragHandle: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.6,
          minChildSize: 0.4,
          maxChildSize: 0.85,
          expand: false,
          builder: (_, scrollController) {
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  child: Text(
                    'Select Country Code',
                    style: TextStyle(
                      fontSize: DesignTokens.fontHeading,
                      fontWeight: FontWeight.w700,
                      color: ctx.palette.textPrimary,
                    ),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    controller: scrollController,
                    itemCount: _countries.length,
                    itemBuilder: (_, i) {
                      final c = _countries[i];
                      final isSelected = c.code == _selectedCountry.code &&
                          c.name == _selectedCountry.name;
                      return ListTile(
                        leading: Text(
                          c.flag,
                          style: const TextStyle(fontSize: 24),
                        ),
                        title: Text(
                          c.name,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: c.enabled
                                ? ctx.palette.textPrimary
                                : ctx.palette.textMuted,
                          ),
                        ),
                        subtitle: Text(
                          c.code,
                          style: TextStyle(
                            color: c.enabled
                                ? ctx.palette.textSecondary
                                : ctx.palette.textMuted,
                          ),
                        ),
                        trailing: isSelected
                            ? Icon(
                                Icons.check_circle_rounded,
                                color: ctx.palette.brand,
                              )
                            : (!c.enabled
                                ? Icon(
                                    Icons.lock_outline_rounded,
                                    size: 18,
                                    color: ctx.palette.textMuted,
                                  )
                                : null),
                        enabled: c.enabled,
                        onTap: c.enabled
                            ? () {
                                setState(() => _selectedCountry = c);
                                Navigator.pop(ctx);
                              }
                            : null,
                      );
                    },
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _sendOTP() async {
    final localNumber = _phoneController.text.trim().replaceAll(
          RegExp(r'[^0-9]'),
          '',
        );
    if (localNumber.length < 7) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a valid phone number'),
        ),
      );
      return;
    }

    final fullPhone = '${_selectedCountry.code}$localNumber';

    setState(() => _isLoading = true);

    await ref.read(authRepositoryProvider).verifyPhoneNumber(
          phoneNumber: fullPhone,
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
    final palette = context.palette;
    return Scaffold(
      appBar: AppBar(
          title: const AppBarTitleWithLogo(
              child: Text('Phone Number Verification'))),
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
                  color: palette.brand,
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
                      ? 'We have sent an SMS code to ${_selectedCountry.code}${_phoneController.text}'
                      : 'We will send a verification code to authenticate your account',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: palette.textSecondary,
                      ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),
                if (!_codeSent) ...[
                  // Country code selector + phone input row
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      // Country code chip
                      InkWell(
                        onTap: _showCountryPicker,
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 14,
                          ),
                          decoration: BoxDecoration(
                            border: Border.all(color: palette.border),
                            borderRadius: BorderRadius.circular(12),
                            color: palette.surface,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _selectedCountry.flag,
                                style: const TextStyle(fontSize: 20),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _selectedCountry.code,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                  color: palette.textPrimary,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.expand_more_rounded,
                                size: 20,
                                color: palette.textMuted,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      // Phone number input
                      Expanded(
                        child: CustomTextField(
                          controller: _phoneController,
                          hintText: '98XXXXXXXX',
                          keyboardType: TextInputType.phone,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(10),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Only Nepal (+977) is available for now',
                    style: TextStyle(
                      fontSize: 12,
                      color: palette.textMuted,
                    ),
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
