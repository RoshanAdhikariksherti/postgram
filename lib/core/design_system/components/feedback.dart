import 'package:flutter/material.dart';
import 'package:postgram/core/design_system/borders.dart';
import 'package:postgram/core/design_system/colors.dart';
import 'package:postgram/core/design_system/icons.dart';
import 'package:postgram/core/design_system/typography.dart';

/// ============================================================================
/// POSTGRAM FEEDBACK COMPONENTS
/// ============================================================================
///
/// Feedback components for Postgram social networking app.
/// Inspired by: Telegram, WhatsApp, Instagram, Material Design 3
///
/// ============================================================================

/// Toast/Snackbar message
class PostgramToast extends StatelessWidget {
  final String message;
  final PostgramToastType type;
  final Duration duration;
  final Widget? action;

  const PostgramToast({
    super.key,
    required this.message,
    this.type = PostgramToastType.info,
    this.duration = const Duration(seconds: 3),
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final color = _getColor(type);
    final icon = _getIcon(type);

    return Container(
      padding: const EdgeInsets.all(PostgramSpacing.space3),
      decoration: BoxDecoration(
        color: color,
        borderRadius: PostgramBorders.standardRadius,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: PostgramIcons.sm),
          const SizedBox(width: PostgramSpacing.space2),
          Text(
            message,
            style: PostgramTypography.bodyStyle(context).copyWith(
              color: Colors.white,
            ),
          ),
          if (action != null)
            Padding(
              padding: const EdgeInsets.only(left: PostgramSpacing.space3),
              child: action!,
            ),
        ],
      ),
    );
  }

  Color _getColor(PostgramToastType type) {
    switch (type) {
      case PostgramToastType.success:
        return PostgramColors.success;
      case PostgramToastType.warning:
        return PostgramColors.warning;
      case PostgramToastType.error:
        return PostgramColors.error;
      case PostgramToastType.info:
        return PostgramColors.info;
    }
  }

  IconData _getIcon(PostgramToastType type) {
    switch (type) {
      case PostgramToastType.success:
        return Icons.check_circle_rounded;
      case PostgramToastType.warning:
        return Icons.warning_rounded;
      case PostgramToastType.error:
        return Icons.error_rounded;
      case PostgramToastType.info:
        return Icons.info_rounded;
    }
  }
}

/// Toast type enum
enum PostgramToastType {
  success,
  warning,
  error,
  info,
}

/// Alert dialog
class PostgramAlertDialog extends StatelessWidget {
  final String? title;
  final String message;
  final List<Widget>? actions;
  final PostgramAlertType type;

  const PostgramAlertDialog({
    super.key,
    this.title,
    required this.message,
    this.actions,
    this.type = PostgramAlertType.info,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = _getColor(type);
    final icon = _getIcon(type);

    return AlertDialog(
      backgroundColor:
          isDark ? PostgramColors.darkSurface : PostgramColors.whiteSurface,
      title: title != null
          ? Row(
              children: [
                Icon(icon, color: color, size: PostgramIcons.md),
                const SizedBox(width: PostgramSpacing.space2),
                Text(
                  title!,
                  style: PostgramTypography.heading3Style(context),
                ),
              ],
            )
          : null,
      content: Text(
        message,
        style: PostgramTypography.bodyStyle(context),
      ),
      actions: actions,
    );
  }

  Color _getColor(PostgramAlertType type) {
    switch (type) {
      case PostgramAlertType.success:
        return PostgramColors.success;
      case PostgramAlertType.warning:
        return PostgramColors.warning;
      case PostgramAlertType.error:
        return PostgramColors.error;
      case PostgramAlertType.info:
        return PostgramColors.info;
    }
  }

  IconData _getIcon(PostgramAlertType type) {
    switch (type) {
      case PostgramAlertType.success:
        return Icons.check_circle_rounded;
      case PostgramAlertType.warning:
        return Icons.warning_rounded;
      case PostgramAlertType.error:
        return Icons.error_rounded;
      case PostgramAlertType.info:
        return Icons.info_rounded;
    }
  }
}

/// Alert type enum
enum PostgramAlertType {
  success,
  warning,
  error,
  info,
}

/// Confirmation dialog
class PostgramConfirmDialog extends StatelessWidget {
  final String title;
  final String message;
  final String confirmText;
  final String cancelText;
  final VoidCallback? onConfirm;
  final VoidCallback? onCancel;
  final PostgramAlertType type;

  const PostgramConfirmDialog({
    super.key,
    required this.title,
    required this.message,
    this.confirmText = 'Confirm',
    this.cancelText = 'Cancel',
    this.onConfirm,
    this.onCancel,
    this.type = PostgramAlertType.info,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = _getColor(type);
    final icon = _getIcon(type);

    return AlertDialog(
      backgroundColor:
          isDark ? PostgramColors.darkSurface : PostgramColors.whiteSurface,
      title: Row(
        children: [
          Icon(icon, color: color, size: PostgramIcons.md),
          const SizedBox(width: PostgramSpacing.space2),
          Text(
            title,
            style: PostgramTypography.heading3Style(context),
          ),
        ],
      ),
      content: Text(
        message,
        style: PostgramTypography.bodyStyle(context),
      ),
      actions: [
        TextButton(
          onPressed: onCancel ?? () => Navigator.pop(context),
          child: Text(
            cancelText,
            style: PostgramTypography.buttonStyle(context).copyWith(
              color: isDark
                  ? PostgramColors.textMutedDark
                  : PostgramColors.textMutedLight,
            ),
          ),
        ),
        TextButton(
          onPressed: onConfirm ?? () => Navigator.pop(context, true),
          child: Text(
            confirmText,
            style: PostgramTypography.buttonStyle(context).copyWith(
              color: color,
            ),
          ),
        ),
      ],
    );
  }

  Color _getColor(PostgramAlertType type) {
    switch (type) {
      case PostgramAlertType.success:
        return PostgramColors.success;
      case PostgramAlertType.warning:
        return PostgramColors.warning;
      case PostgramAlertType.error:
        return PostgramColors.error;
      case PostgramAlertType.info:
        return PostgramColors.info;
    }
  }

  IconData _getIcon(PostgramAlertType type) {
    switch (type) {
      case PostgramAlertType.success:
        return Icons.check_circle_rounded;
      case PostgramAlertType.warning:
        return Icons.warning_rounded;
      case PostgramAlertType.error:
        return Icons.error_rounded;
      case PostgramAlertType.info:
        return Icons.info_rounded;
    }
  }
}

/// Bottom sheet
class PostgramBottomSheet extends StatelessWidget {
  final String? title;
  final List<Widget> children;
  final double? height;

  const PostgramBottomSheet({
    super.key,
    this.title,
    required this.children,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(PostgramSpacing.space4),
      decoration: BoxDecoration(
        color:
            isDark ? PostgramColors.darkSurface : PostgramColors.whiteSurface,
        borderRadius: BorderRadius.vertical(
          top: PostgramBorders.largeRadius.topLeft,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.only(bottom: PostgramSpacing.space3),
              child: Text(
                title!,
                style: PostgramTypography.heading3Style(context),
              ),
            ),
          ...children,
        ],
      ),
    );
  }
}

/// Success message
class PostgramSuccessMessage extends StatelessWidget {
  final String message;
  final Widget? action;

  const PostgramSuccessMessage({super.key, required this.message, this.action});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(PostgramSpacing.space3),
      decoration: BoxDecoration(
        color: PostgramColors.success.withValues(alpha: 0.1),
        border: Border.all(
            color: PostgramColors.success, width: PostgramBorders.hairline),
        borderRadius: PostgramBorders.standardRadius,
      ),
      child: Row(
        children: [
          const Icon(Icons.check_circle_rounded,
              color: PostgramColors.success, size: PostgramIcons.md),
          const SizedBox(width: PostgramSpacing.space2),
          Expanded(
            child: Text(
              message,
              style: PostgramTypography.bodySmallStyle(context).copyWith(
                color: PostgramColors.success,
              ),
            ),
          ),
          if (action != null) action!,
        ],
      ),
    );
  }
}

/// Error message
class PostgramErrorMessage extends StatelessWidget {
  final String message;
  final Widget? action;

  const PostgramErrorMessage({super.key, required this.message, this.action});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(PostgramSpacing.space3),
      decoration: BoxDecoration(
        color: PostgramColors.error.withValues(alpha: 0.1),
        border: Border.all(
            color: PostgramColors.error, width: PostgramBorders.hairline),
        borderRadius: PostgramBorders.standardRadius,
      ),
      child: Row(
        children: [
          const Icon(Icons.error_rounded,
              color: PostgramColors.error, size: PostgramIcons.md),
          const SizedBox(width: PostgramSpacing.space2),
          Expanded(
            child: Text(
              message,
              style: PostgramTypography.bodySmallStyle(context).copyWith(
                color: PostgramColors.error,
              ),
            ),
          ),
          if (action != null) action!,
        ],
      ),
    );
  }
}

/// Warning message
class PostgramWarningMessage extends StatelessWidget {
  final String message;
  final Widget? action;

  const PostgramWarningMessage({super.key, required this.message, this.action});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(PostgramSpacing.space3),
      decoration: BoxDecoration(
        color: PostgramColors.warning.withValues(alpha: 0.1),
        border: Border.all(
            color: PostgramColors.warning, width: PostgramBorders.hairline),
        borderRadius: PostgramBorders.standardRadius,
      ),
      child: Row(
        children: [
          const Icon(Icons.warning_rounded,
              color: PostgramColors.warning, size: PostgramIcons.md),
          const SizedBox(width: PostgramSpacing.space2),
          Expanded(
            child: Text(
              message,
              style: PostgramTypography.bodySmallStyle(context).copyWith(
                color: PostgramColors.warning,
              ),
            ),
          ),
          if (action != null) action!,
        ],
      ),
    );
  }
}

/// Info message
class PostgramInfoMessage extends StatelessWidget {
  final String message;
  final Widget? action;

  const PostgramInfoMessage({super.key, required this.message, this.action});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(PostgramSpacing.space3),
      decoration: BoxDecoration(
        color: PostgramColors.info.withValues(alpha: 0.1),
        border: Border.all(
            color: PostgramColors.info, width: PostgramBorders.hairline),
        borderRadius: PostgramBorders.standardRadius,
      ),
      child: Row(
        children: [
          const Icon(Icons.info_rounded,
              color: PostgramColors.info, size: PostgramIcons.md),
          const SizedBox(width: PostgramSpacing.space2),
          Expanded(
            child: Text(
              message,
              style: PostgramTypography.bodySmallStyle(context).copyWith(
                color: PostgramColors.info,
              ),
            ),
          ),
          if (action != null) action!,
        ],
      ),
    );
  }
}

/// Legacy compatibility
abstract final class PFeedback {
  static Widget toast(String message,
          {PostgramToastType type = PostgramToastType.info}) =>
      PostgramToast(
        message: message,
        type: type,
      );

  static Widget alert(String message,
          {String? title, PostgramAlertType type = PostgramAlertType.info}) =>
      PostgramAlertDialog(
        title: title,
        message: message,
        type: type,
      );

  static Widget confirm(String message,
          {required String title, VoidCallback? onConfirm}) =>
      PostgramConfirmDialog(
        title: title,
        message: message,
        onConfirm: onConfirm,
      );

  static Widget success(String message) =>
      PostgramSuccessMessage(message: message);
  static Widget error(String message) => PostgramErrorMessage(message: message);
  static Widget warning(String message) =>
      PostgramWarningMessage(message: message);
  static Widget info(String message) => PostgramInfoMessage(message: message);
}
