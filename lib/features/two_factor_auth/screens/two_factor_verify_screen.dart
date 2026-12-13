import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:postgram/core/utils/constants.dart';
import 'package:postgram/core/widgets/app_scaffold.dart';
import 'package:postgram/core/widgets/loading_indicator.dart';
import 'package:postgram/core/widgets/code_input_field.dart';
import 'package:postgram/features/two_factor_auth/cubits/two_factor_auth_cubit.dart';
import 'package:postgram/features/two_factor_auth/models/two_factor_auth_model.dart';
import 'package:postgram/features/two_factor_auth/widgets/two_factor_app_bar.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Two-Factor Verify Screen - Verify 2FA code during setup
class TwoFactorVerifyScreen extends StatefulWidget {
  final TwoFactorMethod method;
  final TwoFactorSetupStep step;

  const TwoFactorVerifyScreen({
    super.key,
    required this.method,
    required this.step,
  });

  static const String routeName = '/settings/two-factor/verify';

  @override
  State<TwoFactorVerifyScreen> createState() => _TwoFactorVerifyScreenState();
}

class _TwoFactorVerifyScreenState extends State<TwoFactorVerifyScreen> {
  final _cubit = TwoFactorAuthCubit();
  final _codeController = TextEditingController();
  final _focusNode = FocusNode();
  int _resendCooldown = 0;
  Timer? _cooldownTimer;
  String? _errorMessage;
  TwoFactorAuthModel? _twoFactorModel;

  @override
  void initState() {
    super.initState();
    _cubit.initialize();
    _focusNode.requestFocus();
    _loadTwoFactorData();
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _codeController.dispose();
    _focusNode.dispose();
    _cubit.close();
    super.dispose();
  }

  Future<void> _loadTwoFactorData() async {
    try {
      _twoFactorModel = await _cubit.getTwoFactorAuth();
      setState(() {});
    } catch (e) {
      // Error will be handled by Bloc
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => _cubit,
      child: AppScaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: const TwoFactorAppBar(
            showBackButton: true,
            title: 'Verify Setup',
          ),
          body: BlocConsumer<TwoFactorAuthCubit, TwoFactorAuthState>(
            listener: (context, state) {
              if (state is TwoFactorAuthSetupComplete) {
                // Navigate to backup codes screen
                context.push(
                  '/settings/two-factor/backup-codes',
                  extra: {'backupCodes': state.backupCodes, 'step': state.step},
                );
              } else if (state is TwoFactorAuthError) {
                setState(() {
                  _errorMessage = state.message;
                });
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text(state.message)));
              } else if (state is TwoFactorAuthSetupInProgress &&
                  state.error != null) {
                setState(() {
                  _errorMessage = state.error;
                });
              }
            },
            builder: (context, state) {
              if (state is TwoFactorAuthLoading) {
                return const PostgramLoadingIndicator();
              }

              return _buildVerificationScreen();
            },
          ),
        ),
      ),
    );
  }

  Widget _buildVerificationScreen() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Method Info
            _buildMethodInfoCard(),

            const SizedBox(height: AppSpacing.lg),

            // Instructions
            _buildInstructions(),

            const SizedBox(height: AppSpacing.lg),

            // QR Code (for TOTP)
            if (widget.method == TwoFactorMethod.totp &&
                _twoFactorModel?.qrCodeUrl != null) ...[
              _buildQrCodeSection(),
              const SizedBox(height: AppSpacing.lg),
            ],

            // Setup Key (for TOTP)
            if (widget.method == TwoFactorMethod.totp &&
                _twoFactorModel?.setupKey != null) ...[
              _buildSetupKeySection(),
              const SizedBox(height: AppSpacing.lg),
            ],

            // Code Input
            _buildCodeInput(),

            const SizedBox(height: AppSpacing.sm),

            // Error Message
            if (_errorMessage != null) ...[
              Text(
                _errorMessage!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],

            // Resend Button (for SMS/Email)
            if (widget.method == TwoFactorMethod.sms ||
                widget.method == TwoFactorMethod.email) ...[
              Center(
                child: TextButton(
                  onPressed: _resendCooldown > 0 ? null : () => _resendCode(),
                  child: Text(
                    _resendCooldown > 0
                        ? 'Resend Code ($_resendCooldown)'
                        : 'Resend Code',
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],

            // Verify Button
            Center(
              child: FilledButton(
                onPressed: _verifyCode,
                style: FilledButton.styleFrom(minimumSize: const Size(200, 50)),
                child: const Text('Verify'),
              ),
            ),

            const SizedBox(height: AppSpacing.md),
          ],
        ),
      ),
    );
  }

  Widget _buildMethodInfoCard() {
    return Card(
      elevation: 0,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            Icon(
              widget.method.methodIcon,
              color: Theme.of(context).colorScheme.primary,
              size: 24,
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              widget.method.methodDisplayName,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInstructions() {
    switch (widget.method) {
      case TwoFactorMethod.totp:
        return Text(
          'Scan the QR code below with your authenticator app or enter the setup key manually. '
          'Then enter the 6-digit code displayed in the app.',
          style: Theme.of(context).textTheme.bodyMedium,
        );
      case TwoFactorMethod.sms:
        return Text(
          'A 6-digit verification code has been sent to your phone number. '
          'Enter the code below to verify.',
          style: Theme.of(context).textTheme.bodyMedium,
        );
      case TwoFactorMethod.email:
        return Text(
          'A 6-digit verification code has been sent to your email address. '
          'Enter the code below to verify.',
          style: Theme.of(context).textTheme.bodyMedium,
        );
      case TwoFactorMethod.push:
        return Text(
          'A push notification has been sent to your trusted device. '
          'Approve the notification to continue.',
          style: Theme.of(context).textTheme.bodyMedium,
        );
      case TwoFactorMethod.backupCodes:
        return Text(
          'Enter one of your backup codes to verify.',
          style: Theme.of(context).textTheme.bodyMedium,
        );
      case TwoFactorMethod.biometric:
        return Text(
          'Use your biometric authentication to verify.',
          style: Theme.of(context).textTheme.bodyMedium,
        );
      case TwoFactorMethod.securityKey:
        return Text(
          'Insert your security key and follow the prompts.',
          style: Theme.of(context).textTheme.bodyMedium,
        );
    }
  }

  Widget _buildQrCodeSection() {
    final qrCodeUrl = _twoFactorModel?.qrCodeUrl;

    if (qrCodeUrl == null) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Scan QR Code',
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: AppSpacing.sm),
        Center(
          child: Container(
            width: 200,
            height: 200,
            decoration: BoxDecoration(
              border: Border.all(
                color: Theme.of(context).colorScheme.outline,
                width: 1,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: QrImageView(
                data: qrCodeUrl,
                version: QrVersions.auto,
                size: 184,
                backgroundColor: context.palette.surface,
                errorCorrectionLevel: QrErrorCorrectLevel.M,
                semanticsLabel: 'Authenticator setup QR code',
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSetupKeySection() {
    final setupKey = _twoFactorModel?.setupKey;

    if (setupKey == null) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Setup Key',
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Expanded(
              child: Text(
                setupKey,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontFamily: 'monospace',
                  letterSpacing: 2,
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.content_copy, size: 18),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: setupKey));
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Setup key copied to clipboard'),
                  ),
                );
              },
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCodeInput() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Verification Code',
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: AppSpacing.sm),
        CodeInputField(
          controller: _codeController,
          length: 6,
          keyboardType: TextInputType.number,
          onChanged: (value) {
            if (value.length == 6) {
              _verifyCode();
            }
          },
        ),
      ],
    );
  }

  Future<void> _verifyCode() async {
    final code = _codeController.text.trim();

    if (code.isEmpty) {
      setState(() {
        _errorMessage = 'Please enter a verification code';
      });
      return;
    }

    if (code.length != 6) {
      setState(() {
        _errorMessage = 'Verification code must be 6 digits';
      });
      return;
    }

    setState(() {
      _errorMessage = null;
    });

    try {
      await _cubit.verifySetupCode(code: code, method: widget.method);
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
      });
    }
  }

  Future<void> _resendCode() async {
    if (_resendCooldown > 0) return;

    _cooldownTimer?.cancel();
    setState(() {
      _resendCooldown = 30;
    });
    // Countdown only ticks the UI; it never re-sends the code.
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        _resendCooldown--;
      });
      if (_resendCooldown <= 0) timer.cancel();
    });

    try {
      await _cubit.resendVerificationCode(widget.method);
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Verification code resent')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to resend code: $e')));
    }
  }
}
