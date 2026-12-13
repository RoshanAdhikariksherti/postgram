import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/design_system/borders.dart';

import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/design_system/postgram_typography.dart';
import 'package:postgram/core/design_system/icons.dart';

/// ============================================================================
/// LOGOUT CONFIRMATION DIALOG
/// ============================================================================
///
/// Dialog shown when user taps on Logout option in Settings.
/// Asks for confirmation before logging out.
///
/// Features:
/// - Logout icon (door with arrow)
/// - Title: "Log Out?"
/// - Message: "Are you sure you want to log out of your Postgram account?"
/// - Action buttons: Log Out (primary) and Cancel (secondary)
///
/// ============================================================================

/// Main logout confirmation dialog widget
class LogoutConfirmationDialog extends ConsumerWidget {
  const LogoutConfirmationDialog({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Dialog(
      backgroundColor: context.palette.card,
      elevation: 24,
      shadowColor: context.palette.brand.withValues(alpha: 0.3),
      shape: const RoundedRectangleBorder(
        borderRadius: PostgramBorders.largeRadius,
      ),
      insetPadding: const EdgeInsets.symmetric(
        horizontal: PostgramSpacing.space5,
        vertical: PostgramSpacing.space16,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: 360,
          maxHeight: 280,
        ),
        child: Padding(
          padding: const EdgeInsets.all(PostgramSpacing.space6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Logout icon
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: context.palette.brandSoft,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.logout_rounded,
                  color: context.palette.brand,
                  size: PostgramIcons.xl,
                ),
              ),
              const SizedBox(height: PostgramSpacing.space4),

              // Title
              Text(
                'Log Out?',
                style: PostgramTypography.heading2Style(
                  context,
                  color: context.palette.textPrimary,
                ).copyWith(
                  fontWeight: PostgramTypography.weightBold,
                  fontSize: PostgramTypography.heading3,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: PostgramSpacing.space2),

              // Message
              Text(
                'Are you sure you want to log out of your Postgram account?',
                style: PostgramTypography.bodyStyle(
                  context,
                  color: context.palette.textSecondary,
                ).copyWith(
                  fontWeight: PostgramTypography.weightRegular,
                  fontSize: PostgramTypography.bodySmallSize,
                  height: PostgramTypography.lineHeightRelaxed,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: PostgramSpacing.space6),

              // Action buttons
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Log Out button
                  Expanded(
                    child: SizedBox(
                      height: 44,
                      child: ElevatedButton(
                        onPressed: () async {
                          await _handleLogout(context, ref);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: context.palette.brand,
                          foregroundColor: context.palette.onBrand,
                          shape: const RoundedRectangleBorder(
                            borderRadius: PostgramBorders.pillRadius,
                          ),
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                            horizontal: PostgramSpacing.space4,
                          ),
                        ),
                        child: Text(
                          'Log Out',
                          style: PostgramTypography.buttonStyle(
                            context,
                            color: context.palette.onBrand,
                          ).copyWith(
                            fontWeight: PostgramTypography.weightSemiBold,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: PostgramSpacing.space3),

                  // Cancel button
                  Expanded(
                    child: SizedBox(
                      height: 44,
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.of(context).pop(false);
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: context.palette.brand,
                          side: BorderSide(
                            color: context.palette.brand,
                            width: PostgramBorders.standard,
                          ),
                          shape: const RoundedRectangleBorder(
                            borderRadius: PostgramBorders.pillRadius,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: PostgramSpacing.space4,
                          ),
                        ),
                        child: Text(
                          'Cancel',
                          style: PostgramTypography.buttonStyle(
                            context,
                            color: context.palette.brand,
                          ).copyWith(
                            fontWeight: PostgramTypography.weightSemiBold,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Handle logout action
  Future<void> _handleLogout(BuildContext context, WidgetRef ref) async {
    try {
      // Show loading
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => Center(
          child: CircularProgressIndicator(
            valueColor:
                AlwaysStoppedAnimation<Color>(context.palette.brand),
          ),
        ),
      );

      // Perform logout
      await ref.read(authRepositoryProvider).signOut();

      // Close loading dialog
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }

      // Close the logout dialog and return true
      Navigator.of(context).pop(true);

      // Navigate to login screen
      context.go('/login');
    } catch (e) {
      // Close loading dialog
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }

      // Show error
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Failed to log out: ${e.toString()}',
            style: TextStyle(color: context.palette.onBrand),
          ),
          backgroundColor: context.palette.negative,
        ),
      );

      // Close the logout dialog and return false
      Navigator.of(context).pop(false);
    }
  }
}

/// Show logout confirmation dialog
/// Returns Future<bool> - true if logged out, false if cancelled
Future<bool> showLogoutConfirmationDialog(BuildContext context) async {
  return await showDialog<bool>(
        context: context,
        barrierColor: Colors.black.withValues(alpha: 0.5),
        barrierDismissible: true,
        builder: (context) => const LogoutConfirmationDialog(),
      ) ??
      false;
}
