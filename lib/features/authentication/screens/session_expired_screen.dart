import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Session Expired Screen
/// Shown when the user's session has expired and they must sign in again.
class SessionExpiredScreen extends StatelessWidget {
  const SessionExpiredScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Scaffold(
      backgroundColor: p.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: DesignTokens.space6,
                vertical: DesignTokens.space4,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - DesignTokens.space8,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: IntrinsicHeight(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: DesignTokens.space10),
                          _Brand(palette: p),
                          const SizedBox(height: DesignTokens.space5),
                          Center(child: _Illustration(palette: p)),
                          const SizedBox(height: DesignTokens.space10),
                          Text(
                            'Your Session Has Expired',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: DesignTokens.fontTitle,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                              color: p.textPrimary,
                            ),
                          ),
                          const SizedBox(height: DesignTokens.space4),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: DesignTokens.space4,
                            ),
                            child: Text(
                              'For your account security, you need to sign in '
                              'again to continue using Postgram. We '
                              'automatically sign you out after a period of '
                              'inactivity.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: DesignTokens.fontBodySm + 1,
                                height: 1.6,
                                color: p.textSecondary,
                              ),
                            ),
                          ),
                          const SizedBox(height: DesignTokens.space10),
                          SizedBox(
                            height: 52,
                            child: ElevatedButton(
                              onPressed: () => context.go('/login'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: p.brand,
                                foregroundColor: p.onBrand,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    DesignTokens.radiusFull,
                                  ),
                                ),
                                elevation: 0,
                              ),
                              child: const Text(
                                'Sign In Again',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: DesignTokens.space2),
                          Center(
                            child: TextButton(
                              onPressed: () => context.go('/'),
                              child: Text(
                                'Back to Welcome',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: p.brand,
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: DesignTokens.space6),
                        ],
                      ),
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

class _Brand extends StatelessWidget {
  const _Brand({required this.palette});

  final Palette palette;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(DesignTokens.space2),
          decoration: BoxDecoration(
            color: palette.brand,
            borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
          ),
          child: Icon(Icons.lock_rounded, color: palette.onBrand, size: 24),
        ),
        const SizedBox(width: DesignTokens.space3),
        Flexible(
          child: Text(
            'Postgram',
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: DesignTokens.fontTitle,
              fontWeight: FontWeight.bold,
              color: palette.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

class _Illustration extends StatelessWidget {
  const _Illustration({required this.palette});

  final Palette palette;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final size = (width * 0.5).clamp(140.0, 220.0);
    return Container(
      width: size,
      height: size * 0.8,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(DesignTokens.radiusXl),
        color: palette.brandSoft.withValues(alpha: 0.6),
      ),
      child: Icon(
        Icons.lock_clock_rounded,
        size: size * 0.45,
        color: palette.brand.withValues(alpha: 0.7),
      ),
    );
  }
}
