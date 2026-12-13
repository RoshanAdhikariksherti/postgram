import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/authentication/services/email_otp_service.dart';
import 'package:postgram/features/authentication/widgets/auth_ui.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Six-digit email verification screen.
class VerifyEmailScreen extends ConsumerStatefulWidget {
  const VerifyEmailScreen({super.key, required this.email, this.displayName});

  final String email;
  final String? displayName;

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen> {
  static const int _codeLength = 6;
  static const int _resendSeconds = 102;

  final List<TextEditingController> _controllers = List.generate(
    _codeLength,
    (_) => TextEditingController(),
  );
  final List<FocusNode> _focusNodes = List.generate(
    _codeLength,
    (_) => FocusNode(),
  );

  Timer? _timer;
  int _remainingSeconds = _resendSeconds;
  bool _isResending = false;
  bool _isVerifying = false;
  String _errorMessage = '';

  final EmailOtpService _otpService = EmailOtpService();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _focusNodes[0].requestFocus();
      _sendCode();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final controller in _controllers) {
      controller.dispose();
    }
    for (final node in _focusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  void _startCountdown() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() {
        if (_remainingSeconds > 0) {
          _remainingSeconds--;
        } else {
          timer.cancel();
        }
      });
    });
  }

  String get _countdownText {
    final minutes = (_remainingSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (_remainingSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  String _maskEmail(String email) {
    if (email.isEmpty) return '';
    final parts = email.split('@');
    if (parts.length != 2) return email;
    final local = parts[0];
    final domain = parts[1];
    final maskedLocal = local.length <= 1
        ? local
        : local.length <= 5
        ? '${local[0]}${'*' * (local.length - 1)}'
        : '${local[0]}****${local[local.length - 1]}';
    final maskedDomain = domain.length <= 5
        ? domain
        : '${domain.substring(0, 2)}***${domain.substring(domain.length - 3)}';
    return '$maskedLocal@$maskedDomain';
  }

  void _onCodeChanged(int index, String value) {
    if (_errorMessage.isNotEmpty) setState(() => _errorMessage = '');
    if (value.isNotEmpty && index < _codeLength - 1) {
      _focusNodes[index + 1].requestFocus();
    } else if (value.isEmpty && index > 0) {
      _focusNodes[index - 1].requestFocus();
    }
  }

  String get _code => _controllers.map((c) => c.text).join();

  void _clearCode() {
    for (final controller in _controllers) {
      controller.clear();
    }
    _focusNodes[0].requestFocus();
  }

  String _errorText(Object error) {
    if (error is FirebaseFunctionsException && error.message != null) {
      return error.message!;
    }
    return 'Something went wrong. Please try again.';
  }

  /// Emails a fresh code and restarts the resend countdown.
  Future<void> _sendCode() async {
    if (_isResending) return;
    setState(() {
      _isResending = true;
      _errorMessage = '';
    });
    try {
      final alreadyVerified = await _otpService.sendCode();
      if (!mounted) return;
      if (alreadyVerified) {
        context.go(
          '/account-setup',
          extra: {'displayName': widget.displayName},
        );
        return;
      }
      setState(() => _remainingSeconds = _resendSeconds);
      _startCountdown();
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = _errorText(e);
          _remainingSeconds = 0;
        });
      }
    } finally {
      if (mounted) setState(() => _isResending = false);
    }
  }

  Future<void> _verifyEmail() async {
    if (_code.length != _codeLength) {
      setState(() => _errorMessage = 'Please enter all 6 digits');
      return;
    }
    setState(() => _isVerifying = true);
    try {
      final verified = await _otpService.verifyCode(_code);
      if (!mounted) return;
      if (verified) {
        context.go(
          '/account-setup',
          extra: {'displayName': widget.displayName},
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _errorMessage = _errorText(e));
        _clearCode();
      }
    } finally {
      if (mounted) setState(() => _isVerifying = false);
    }
  }

  Future<void> _resendCode() async {
    if (_remainingSeconds > 0 || _isResending) return;
    await _sendCode();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Scaffold(
      backgroundColor: p.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                DesignTokens.space5,
                DesignTokens.space2,
                DesignTokens.space5,
                DesignTokens.space6,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight:
                      constraints.maxHeight -
                      DesignTokens.space2 -
                      DesignTokens.space6,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            AuthBackButton(onTap: () => context.pop()),
                          ],
                        ),
                        const SizedBox(height: DesignTokens.space4),
                        Center(child: _MailArt(palette: p)),
                        const SizedBox(height: DesignTokens.space6),
                        const AuthTitle('Verify Your Email'),
                        const SizedBox(height: DesignTokens.space3),
                        const AuthSubtitle(
                          'A 6-digit verification code has been sent to your '
                          'registered email address. Please enter it below to '
                          'continue.',
                        ),
                        const SizedBox(height: DesignTokens.space4),
                        Text(
                          widget.email.isNotEmpty
                              ? _maskEmail(widget.email)
                              : 'your email address',
                          textAlign: TextAlign.center,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: DesignTokens.fontBodySm + 0.5,
                            fontWeight: FontWeight.w600,
                            color: p.textPrimary,
                          ),
                        ),
                        const SizedBox(height: DesignTokens.space5),
                        _OtpRow(
                          controllers: _controllers,
                          focusNodes: _focusNodes,
                          onChanged: _onCodeChanged,
                        ),
                        if (_errorMessage.isNotEmpty) ...[
                          const SizedBox(height: DesignTokens.space3),
                          Text(
                            _errorMessage,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: DesignTokens.fontCaption + 0.5,
                              color: p.negative,
                            ),
                          ),
                        ],
                        const SizedBox(height: DesignTokens.space4),
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              'Resend code in $_countdownText',
                              style: TextStyle(
                                fontSize: DesignTokens.fontBodySm,
                                color: p.textSecondary,
                              ),
                            ),
                            TextButton(
                              onPressed: _remainingSeconds == 0 && !_isResending
                                  ? _resendCode
                                  : null,
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: Text(
                                'Resend Code',
                                style: TextStyle(
                                  fontSize: DesignTokens.fontBodySm,
                                  fontWeight: FontWeight.w700,
                                  color: _remainingSeconds == 0
                                      ? p.brand
                                      : p.textMuted,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: DesignTokens.space8),
                        AuthPrimaryButton(
                          label: 'Verify Email',
                          loading: _isVerifying,
                          onPressed: _verifyEmail,
                        ),
                        const SizedBox(height: DesignTokens.space2),
                        AuthTextLink(
                          label: 'Change Email',
                          color: p.textSecondary,
                          onTap: () => context.pop(),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Six OTP boxes that share the available width, so they never overflow
/// on narrow phones (~320px) and stay capped on tablets.
class _OtpRow extends StatelessWidget {
  const _OtpRow({
    required this.controllers,
    required this.focusNodes,
    required this.onChanged,
  });

  final List<TextEditingController> controllers;
  final List<FocusNode> focusNodes;
  final void Function(int index, String value) onChanged;

  static const double _gap = 8;
  static const double _maxBoxWidth = 52;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    for (var i = 0; i < controllers.length; i++) {
      if (i > 0) children.add(const SizedBox(width: _gap));
      children.add(
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _maxBoxWidth),
              child: AspectRatio(
                aspectRatio: 48 / 58,
                child: _OtpBox(
                  controller: controllers[i],
                  focusNode: focusNodes[i],
                  onChanged: (v) => onChanged(i, v),
                ),
              ),
            ),
          ),
        ),
      );
    }
    return Row(children: children);
  }
}

class _MailArt extends StatelessWidget {
  const _MailArt({required this.palette});

  final Palette palette;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final size = (width * 0.48).clamp(140.0, 190.0);
    final scale = size / 190;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Soft circular ambient glow
          Container(
            width: 170 * scale,
            height: 170 * scale,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  palette.brandSoft.withValues(alpha: 0.6),
                  palette.brandSoft.withValues(alpha: 0.1),
                ],
              ),
            ),
          ),
          // Sparkle dots
          Positioned(
            top: 35 * scale,
            right: 40 * scale,
            child: _Dot(
              size: 8 * scale,
              color: palette.brand.withValues(alpha: 0.4),
            ),
          ),
          Positioned(
            top: 45 * scale,
            right: 28 * scale,
            child: Container(
              width: 12 * scale,
              height: 4 * scale,
              decoration: BoxDecoration(
                color: palette.brand.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Positioned(
            bottom: 45 * scale,
            left: 32 * scale,
            child: _Dot(
              size: 10 * scale,
              color: palette.brand.withValues(alpha: 0.3),
            ),
          ),
          Positioned(
            bottom: 30 * scale,
            left: 45 * scale,
            child: _Dot(
              size: 6 * scale,
              color: palette.brand.withValues(alpha: 0.7),
            ),
          ),
          // Envelope
          Container(
            width: 115 * scale,
            height: 88 * scale,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [palette.brand, palette.brand.withValues(alpha: 0.8)],
              ),
              borderRadius: BorderRadius.circular(18 * scale),
              boxShadow: [
                BoxShadow(
                  color: palette.brand.withValues(alpha: 0.35),
                  blurRadius: 28 * scale,
                  offset: Offset(0, 14 * scale),
                ),
              ],
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: ClipRRect(
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(18 * scale),
                      topRight: Radius.circular(18 * scale),
                    ),
                    child: Container(
                      height: 44 * scale,
                      color: palette.brandSoft,
                      child: CustomPaint(
                        painter: _EnvelopeFlapPainter(palette.brand),
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: CustomPaint(
                    painter: _EnvelopeFrontPainter(palette.onBrand),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

class _EnvelopeFlapPainter extends CustomPainter {
  _EnvelopeFlapPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width / 2, size.height * 0.85)
      ..lineTo(size.width, 0)
      ..close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _EnvelopeFlapPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _EnvelopeFrontPainter extends CustomPainter {
  _EnvelopeFrontPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final strokePaint = Paint()
      ..color = color.withValues(alpha: 0.35)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;

    final path = Path()
      ..moveTo(0, size.height)
      ..lineTo(size.width / 2, size.height * 0.45)
      ..lineTo(size.width, size.height);

    canvas.drawPath(path, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _EnvelopeFrontPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _OtpBox extends StatelessWidget {
  const _OtpBox({
    required this.controller,
    required this.focusNode,
    required this.onChanged,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final radius = BorderRadius.circular(DesignTokens.radiusMd);

    return TextField(
      controller: controller,
      focusNode: focusNode,
      onChanged: onChanged,
      textAlign: TextAlign.center,
      keyboardType: TextInputType.number,
      maxLength: 1,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      style: TextStyle(
        fontSize: DesignTokens.fontHeading,
        fontWeight: FontWeight.w700,
        color: p.textPrimary,
      ),
      cursorColor: p.brand,
      decoration: InputDecoration(
        counterText: '',
        filled: true,
        fillColor: p.surface,
        contentPadding: EdgeInsets.zero,
        border: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: p.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: p.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: p.brand, width: 1.8),
        ),
      ),
    );
  }
}
