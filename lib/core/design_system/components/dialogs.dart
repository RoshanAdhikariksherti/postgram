import 'package:flutter/material.dart';
import 'package:postgram/core/design_system/borders.dart';
import 'package:postgram/core/design_system/colors.dart';
import 'package:postgram/core/design_system/typography.dart';

/// ============================================================================
/// POSTGRAM DIALOG COMPONENTS
/// ============================================================================
///
/// Custom dialog components for Postgram social networking app.
/// Inspired by: Telegram, WhatsApp, Instagram, Material Design 3
///
/// ============================================================================

/// Base dialog widget
class PostgramDialog extends StatelessWidget {
  final String? title;
  final Widget? content;
  final List<Widget>? actions;
  final EdgeInsetsGeometry? padding;
  final double? maxWidth;

  const PostgramDialog({
    super.key,
    this.title,
    this.content,
    this.actions,
    this.padding,
    this.maxWidth,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final effectivePadding = padding ?? const EdgeInsets.all(PostgramSpacing.space4);

    return Dialog(
      backgroundColor:
          isDark ? PostgramColors.darkSurface : PostgramColors.whiteSurface,
      insetPadding: const EdgeInsets.all(PostgramSpacing.space4),
      shape: const RoundedRectangleBorder(
        borderRadius: PostgramBorders.largeRadius,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: maxWidth ?? 400,
        ),
        child: Padding(
          padding: effectivePadding,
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
              if (content != null) Flexible(child: content!),
              if (actions != null && actions!.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: PostgramSpacing.space4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: actions!
                        .map((action) => Padding(
                              padding:
                                  const EdgeInsets.only(left: PostgramSpacing.space2),
                              child: action,
                            ))
                        .toList(),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Full screen dialog
class PostgramFullScreenDialog extends StatelessWidget {
  final String title;
  final Widget child;
  final List<Widget>? actions;

  const PostgramFullScreenDialog({
    super.key,
    required this.title,
    required this.child,
    this.actions,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        backgroundColor:
            isDark ? PostgramColors.darkSurface : PostgramColors.whiteSurface,
        foregroundColor: isDark
            ? PostgramColors.whiteSurface
            : PostgramColors.textPrimaryLight,
        elevation: 0,
        title: Text(title),
        actions: actions,
      ),
      body: child,
    );
  }
}

/// Bottom sheet dialog
class PostgramBottomSheetDialog extends StatelessWidget {
  final String? title;
  final List<Widget> children;
  final double? maxHeight;

  const PostgramBottomSheetDialog({
    super.key,
    this.title,
    required this.children,
    this.maxHeight,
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
      constraints: BoxConstraints(
        maxHeight: maxHeight ?? MediaQuery.of(context).size.height * 0.8,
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
          SingleChildScrollView(
            child: Column(
              children: children,
            ),
          ),
        ],
      ),
    );
  }
}

/// Input dialog
class PostgramInputDialog extends StatefulWidget {
  final String? title;
  final String? hintText;
  final String? confirmText;
  final String? cancelText;
  final ValueChanged<String>? onConfirm;

  const PostgramInputDialog({
    super.key,
    this.title,
    this.hintText,
    this.confirmText = 'OK',
    this.cancelText = 'Cancel',
    this.onConfirm,
  });

  @override
  State<PostgramInputDialog> createState() => _PostgramInputDialogState();
}

class _PostgramInputDialogState extends State<PostgramInputDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PostgramDialog(
      title: widget.title,
      content: TextField(
        controller: _controller,
        decoration: InputDecoration(
          hintText: widget.hintText,
          border: const OutlineInputBorder(
            borderRadius: PostgramBorders.standardRadius,
          ),
        ),
        autofocus: true,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(widget.cancelText ?? 'Cancel'),
        ),
        TextButton(
          onPressed: () {
            Navigator.pop(context);
            widget.onConfirm?.call(_controller.text);
          },
          child: Text(widget.confirmText ?? 'OK'),
        ),
      ],
    );
  }
}

/// Confirmation dialog with custom buttons
class PostgramConfirmationDialog extends StatelessWidget {
  final String title;
  final String message;
  final String confirmText;
  final String cancelText;
  final VoidCallback? onConfirm;
  final VoidCallback? onCancel;
  final Color? confirmColor;
  final Color? cancelColor;

  const PostgramConfirmationDialog({
    super.key,
    required this.title,
    required this.message,
    this.confirmText = 'Confirm',
    this.cancelText = 'Cancel',
    this.onConfirm,
    this.onCancel,
    this.confirmColor,
    this.cancelColor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final effectiveConfirmColor = confirmColor ?? PostgramColors.primaryViolet;
    final effectiveCancelColor = cancelColor ??
        (isDark ? PostgramColors.textMutedDark : PostgramColors.textMutedLight);

    return PostgramDialog(
      title: title,
      content: Text(message),
      actions: [
        TextButton(
          onPressed: onCancel ?? () => Navigator.pop(context),
          style: TextButton.styleFrom(
            foregroundColor: effectiveCancelColor,
          ),
          child: Text(cancelText),
        ),
        TextButton(
          onPressed: onConfirm ?? () => Navigator.pop(context, true),
          style: TextButton.styleFrom(
            foregroundColor: effectiveConfirmColor,
          ),
          child: Text(confirmText),
        ),
      ],
    );
  }
}

/// Single action dialog
class PostgramSingleActionDialog extends StatelessWidget {
  final String title;
  final String message;
  final String actionText;
  final VoidCallback? onAction;

  const PostgramSingleActionDialog({
    super.key,
    required this.title,
    required this.message,
    this.actionText = 'OK',
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return PostgramDialog(
      title: title,
      content: Text(message),
      actions: [
        TextButton(
          onPressed: onAction ?? () => Navigator.pop(context),
          child: Text(actionText),
        ),
      ],
    );
  }
}

/// Dismissible dialog (can be dismissed by tapping outside)
class PostgramDismissibleDialog extends StatelessWidget {
  final String title;
  final Widget child;
  final bool dismissible;

  const PostgramDismissibleDialog({
    super.key,
    required this.title,
    required this.child,
    this.dismissible = true,
  });

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(title),
      content: child,
      actions: dismissible
          ? [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Dismiss'),
              ),
            ]
          : null,
    );
  }
}

/// Legacy compatibility
abstract final class PDialog {
  static Widget dialog(
          {String? title, Widget? content, List<Widget>? actions}) =>
      PostgramDialog(
        title: title,
        content: content,
        actions: actions,
      );

  static Widget alert(
          {required String title,
          required String message,
          String? actionText}) =>
      PostgramSingleActionDialog(
        title: title,
        message: message,
        actionText: actionText ?? 'OK',
      );

  static Widget confirm(
          {required String title,
          required String message,
          VoidCallback? onConfirm}) =>
      PostgramConfirmationDialog(
        title: title,
        message: message,
        onConfirm: onConfirm,
      );
}
