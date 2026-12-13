import 'package:flutter/material.dart';
import 'package:postgram/core/design_system/borders.dart';
import 'package:postgram/core/design_system/colors.dart';
import 'package:postgram/core/design_system/icons.dart';
import 'package:postgram/core/design_system/typography.dart';

/// ============================================================================
/// POSTGRAM INPUT COMPONENTS
/// ============================================================================
///
/// Form input components for Postgram social networking app.
/// Inspired by: Telegram, WhatsApp, Instagram, Material Design 3
///
/// ============================================================================

/// Text input field variants
enum PostgramInputVariant {
  filled,
  outlined,
  underlined,
  ghost,
}

/// Input size variants
enum PostgramInputSize {
  small,
  medium,
  large,
}

/// Base text field widget
class PostgramTextField extends StatelessWidget {
  final TextEditingController? controller;
  final String? labelText;
  final String? hintText;
  final String? helperText;
  final String? errorText;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final IconData? prefixIconData;
  final IconData? suffixIconData;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onTap;
  final VoidCallback? onClear;
  final FormFieldValidator<String>? validator;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final bool obscureText;
  final bool readOnly;
  final bool enabled;
  final bool autofocus;
  final int? maxLines;
  final int? maxLength;
  final TextStyle? style;
  final TextStyle? labelStyle;
  final TextStyle? hintStyle;
  final TextStyle? errorStyle;
  final EdgeInsetsGeometry? contentPadding;
  final PostgramInputVariant variant;
  final PostgramInputSize size;
  final Color? backgroundColor;
  final Color? borderColor;
  final Color? focusedBorderColor;
  final Color? errorBorderColor;
  final double? borderRadius;
  final bool showClearButton;
  final bool showCharacterCounter;

  const PostgramTextField({
    super.key,
    this.controller,
    this.labelText,
    this.hintText,
    this.helperText,
    this.errorText,
    this.prefixIcon,
    this.suffixIcon,
    this.prefixIconData,
    this.suffixIconData,
    this.onChanged,
    this.onSubmitted,
    this.onTap,
    this.onClear,
    this.validator,
    this.keyboardType,
    this.textInputAction,
    this.obscureText = false,
    this.readOnly = false,
    this.enabled = true,
    this.autofocus = false,
    this.maxLines = 1,
    this.maxLength,
    this.style,
    this.labelStyle,
    this.hintStyle,
    this.errorStyle,
    this.contentPadding,
    this.variant = PostgramInputVariant.filled,
    this.size = PostgramInputSize.medium,
    this.backgroundColor,
    this.borderColor,
    this.focusedBorderColor,
    this.errorBorderColor,
    this.borderRadius,
    this.showClearButton = false,
    this.showCharacterCounter = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Determine colors
    final effectiveBackground = backgroundColor ??
        (variant == PostgramInputVariant.filled
            ? (isDark
                ? PostgramColors.darkSurface
                : PostgramColors.lightSurface)
            : Colors.transparent);

    final effectiveBorderColor = borderColor ??
        (isDark ? PostgramColors.borderDark : PostgramColors.borderLight);

    final effectiveFocusedBorder =
        focusedBorderColor ?? PostgramColors.primaryViolet;

    final effectiveErrorBorder = errorBorderColor ?? PostgramColors.error;

    // Determine text styles
    final effectiveStyle = style ?? PostgramTypography.inputStyle(context);
    final effectiveLabelStyle =
        labelStyle ?? PostgramTypography.inputLabelStyle(context);
    final effectiveHintStyle = hintStyle ??
        PostgramTypography.inputHintStyle(context).copyWith(
          color: isDark
              ? PostgramColors.textMutedDark
              : PostgramColors.textMutedLight,
        );
    final effectiveErrorStyle = errorStyle ??
        PostgramTypography.captionSmallStyle(context).copyWith(
          color: PostgramColors.error,
        );

    // Determine padding
    final effectivePadding = contentPadding ?? _getPadding(size);

    // Determine border radius
    final effectiveBorderRadius = borderRadius != null
        ? BorderRadius.circular(borderRadius!)
        : _getBorderRadius(variant);

    // Check if we should show clear button
    final shouldShowClear = showClearButton &&
        controller != null &&
        controller!.text.isNotEmpty &&
        !readOnly;

    // Build the text field
    Widget textField = TextField(
      controller: controller,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      onTap: onTap,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      obscureText: obscureText,
      readOnly: readOnly,
      enabled: enabled,
      autofocus: autofocus,
      maxLines: maxLines,
      maxLength: maxLength,
      style: effectiveStyle,
      cursorColor: PostgramColors.primaryViolet,
      decoration: InputDecoration(
        labelText: labelText,
        labelStyle: effectiveLabelStyle,
        hintText: hintText,
        hintStyle: effectiveHintStyle,
        helperText: helperText,
        helperStyle: effectiveHintStyle,
        errorText: errorText,
        errorStyle: effectiveErrorStyle,
        prefixIcon: prefixIcon ??
            (prefixIconData != null
                ? _buildIcon(prefixIconData!, isDark)
                : null),
        suffixIcon: suffixIcon ??
            (shouldShowClear
                ? _buildClearButton(context)
                : (suffixIconData != null
                    ? _buildIcon(suffixIconData!, isDark)
                    : null)),
        isDense: true,
        contentPadding: effectivePadding,
        filled: variant == PostgramInputVariant.filled,
        fillColor: effectiveBackground,
        border:
            _buildBorder(variant, effectiveBorderRadius, effectiveBorderColor),
        enabledBorder:
            _buildBorder(variant, effectiveBorderRadius, effectiveBorderColor),
        focusedBorder: _buildBorder(
            variant, effectiveBorderRadius, effectiveFocusedBorder),
        errorBorder:
            _buildBorder(variant, effectiveBorderRadius, effectiveErrorBorder),
        focusedErrorBorder:
            _buildBorder(variant, effectiveBorderRadius, effectiveErrorBorder),
        disabledBorder: _buildBorder(variant, effectiveBorderRadius,
            effectiveBorderColor.withValues(alpha: 0.5)),
        counterText: showCharacterCounter && maxLength != null ? '' : null,
        counterStyle: PostgramTypography.captionSmallStyle(context),
      ),
    );

    // Wrap with character counter if needed
    if (showCharacterCounter && maxLength != null) {
      textField = Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          textField,
          const SizedBox(height: PostgramSpacing.space1),
          Text(
            '${controller?.text.length ?? 0}/$maxLength',
            style: PostgramTypography.captionSmallStyle(context).copyWith(
              color: isDark
                  ? PostgramColors.textMutedDark
                  : PostgramColors.textMutedLight,
            ),
          ),
        ],
      );
    }

    return textField;
  }

  Widget _buildIcon(IconData icon, bool isDark) {
    return Icon(
      icon,
      size: PostgramIcons.sm,
      color:
          isDark ? PostgramColors.textMutedDark : PostgramColors.textMutedLight,
    );
  }

  Widget _buildClearButton(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return IconButton(
      icon: Icon(
        PostgramIcons.close,
        size: PostgramIcons.xs,
        color: isDark
            ? PostgramColors.textMutedDark
            : PostgramColors.textMutedLight,
      ),
      onPressed: () {
        controller?.clear();
        onClear?.call();
      },
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(
        minWidth: PostgramSpacing.space4,
        minHeight: PostgramSpacing.space4,
      ),
      splashRadius: PostgramSpacing.space3,
    );
  }

  InputBorder _buildBorder(
      PostgramInputVariant variant, BorderRadius? radius, Color color) {
    switch (variant) {
      case PostgramInputVariant.outlined:
        return OutlineInputBorder(
          borderRadius: radius ?? PostgramBorders.standardRadius,
          borderSide: BorderSide(color: color, width: PostgramBorders.thin),
        );
      case PostgramInputVariant.underlined:
        return UnderlineInputBorder(
          borderSide: BorderSide(color: color, width: PostgramBorders.hairline),
        );
      case PostgramInputVariant.ghost:
        return InputBorder.none;
      case PostgramInputVariant.filled:
        return OutlineInputBorder(
          borderRadius: radius ?? PostgramBorders.standardRadius,
          borderSide: BorderSide.none,
        );
    }
  }

  EdgeInsetsGeometry _getPadding(PostgramInputSize size) {
    switch (size) {
      case PostgramInputSize.small:
        return const EdgeInsets.symmetric(
          horizontal: PostgramSpacing.space3,
          vertical: PostgramSpacing.space2,
        );
      case PostgramInputSize.medium:
        return const EdgeInsets.symmetric(
          horizontal: PostgramSpacing.space4,
          vertical: PostgramSpacing.space3,
        );
      case PostgramInputSize.large:
        return const EdgeInsets.symmetric(
          horizontal: PostgramSpacing.space5,
          vertical: PostgramSpacing.space4,
        );
    }
  }

  BorderRadius? _getBorderRadius(PostgramInputVariant variant) {
    switch (variant) {
      case PostgramInputVariant.filled:
      case PostgramInputVariant.outlined:
        return PostgramBorders.pillRadius;
      case PostgramInputVariant.underlined:
      case PostgramInputVariant.ghost:
        return null;
    }
  }
}

/// URL input field with link icon
class PostgramUrlField extends StatelessWidget {
  final TextEditingController? controller;
  final String? labelText;
  final String? hintText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onClear;
  final bool autofocus;

  const PostgramUrlField({
    super.key,
    this.controller,
    this.labelText,
    this.hintText,
    this.onChanged,
    this.onSubmitted,
    this.onClear,
    this.autofocus = false,
  });

  @override
  Widget build(BuildContext context) {
    return PostgramTextField(
      controller: controller,
      labelText: labelText,
      hintText: hintText ?? 'https://postgram.app',
      prefixIconData: PostgramIcons.link,
      keyboardType: TextInputType.url,
      textInputAction: TextInputAction.done,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      onClear: onClear,
      autofocus: autofocus,
      showClearButton: true,
      variant: PostgramInputVariant.filled,
    );
  }
}

/// Search input field
class PostgramSearchField extends StatelessWidget {
  final TextEditingController? controller;
  final String? hintText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onSearchPressed;
  final VoidCallback? onClear;
  final bool autofocus;

  const PostgramSearchField({
    super.key,
    this.controller,
    this.hintText,
    this.onChanged,
    this.onSubmitted,
    this.onSearchPressed,
    this.onClear,
    this.autofocus = true,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return TextField(
      controller: controller,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      autofocus: autofocus,
      keyboardType: TextInputType.text,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: hintText ?? 'Search...',
        hintStyle: PostgramTypography.bodyStyle(context).copyWith(
          color: isDark
              ? PostgramColors.textMutedDark
              : PostgramColors.textMutedLight,
        ),
        prefixIcon: Icon(
          PostgramIcons.search,
          size: PostgramIcons.sm,
          color: isDark
              ? PostgramColors.textMutedDark
              : PostgramColors.textMutedLight,
        ),
        suffixIcon: controller != null && controller!.text.isNotEmpty
            ? IconButton(
                icon: Icon(
                  PostgramIcons.close,
                  size: PostgramIcons.xs,
                  color: isDark
                      ? PostgramColors.textMutedDark
                      : PostgramColors.textMutedLight,
                ),
                onPressed: () {
                  controller?.clear();
                  onClear?.call();
                },
                padding: EdgeInsets.zero,
                splashRadius: PostgramSpacing.space3,
              )
            : null,
        border: const OutlineInputBorder(
          borderRadius: PostgramBorders.pillRadius,
          borderSide: BorderSide.none,
        ),
        filled: true,
        fillColor:
            isDark ? PostgramColors.darkSurface : PostgramColors.lightSurface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: PostgramSpacing.space4,
          vertical: PostgramSpacing.space2,
        ),
      ),
      style: PostgramTypography.bodyStyle(context),
      cursorColor: PostgramColors.primaryViolet,
    );
  }
}

/// Message input field (for chat)
class PostgramMessageField extends StatelessWidget {
  final TextEditingController? controller;
  final String? hintText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onSendPressed;
  final VoidCallback? onCameraPressed;
  final VoidCallback? onAttachmentPressed;
  final bool showSendButton;

  const PostgramMessageField({
    super.key,
    this.controller,
    this.hintText,
    this.onChanged,
    this.onSubmitted,
    this.onSendPressed,
    this.onCameraPressed,
    this.onAttachmentPressed,
    this.showSendButton = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasText = controller != null && controller!.text.isNotEmpty;

    return Container(
      decoration: BoxDecoration(
        color:
            isDark ? PostgramColors.darkSurface : PostgramColors.lightSurface,
        borderRadius: PostgramBorders.pillRadius,
      ),
      child: Row(
        children: [
          // Camera button
          if (onCameraPressed != null)
            IconButton(
              icon: const Icon(
                PostgramIcons.camera,
                size: PostgramIcons.md,
                color: PostgramColors.primaryViolet,
              ),
              onPressed: onCameraPressed,
              padding: const EdgeInsets.symmetric(horizontal: PostgramSpacing.space2),
            ),
          // Attachment button
          if (onAttachmentPressed != null)
            IconButton(
              icon: const Icon(
                PostgramIcons.attach,
                size: PostgramIcons.md,
                color: PostgramColors.primaryViolet,
              ),
              onPressed: onAttachmentPressed,
              padding: const EdgeInsets.symmetric(horizontal: PostgramSpacing.space2),
            ),
          // Text field
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: (value) {
                onChanged?.call(value);
                // Trigger rebuild when text changes to show/hide send button
              },
              onSubmitted: onSubmitted,
              maxLines: 5,
              minLines: 1,
              keyboardType: TextInputType.multiline,
              textInputAction: TextInputAction.newline,
              decoration: InputDecoration(
                hintText: hintText ?? 'Type a message...',
                hintStyle: PostgramTypography.bodyStyle(context).copyWith(
                  color: isDark
                      ? PostgramColors.textMutedDark
                      : PostgramColors.textMutedLight,
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: PostgramSpacing.space3,
                  vertical: PostgramSpacing.space3,
                ),
              ),
              style: PostgramTypography.bodyStyle(context),
              cursorColor: PostgramColors.primaryViolet,
            ),
          ),
          // Send button
          if (showSendButton || hasText)
            IconButton(
              icon: Icon(
                PostgramIcons.send,
                size: PostgramIcons.md,
                color: hasText
                    ? PostgramColors.primaryViolet
                    : (isDark
                        ? PostgramColors.textMutedDark
                        : PostgramColors.textMutedLight),
              ),
              onPressed: hasText
                  ? (onSendPressed ??
                      () => onSubmitted?.call(controller?.text ?? ''))
                  : null,
              padding: const EdgeInsets.symmetric(horizontal: PostgramSpacing.space2),
            ),
        ],
      ),
    );
  }
}

/// Form field with validation
class PostgramFormField extends StatelessWidget {
  final String? label;
  final String? hint;
  final String? error;
  final Widget? child;
  final bool required;

  const PostgramFormField({
    super.key,
    this.label,
    this.hint,
    this.error,
    this.child,
    this.required = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null)
          Row(
            children: [
              Text(
                label!,
                style: PostgramTypography.labelStyle(context),
              ),
              if (required)
                Text(
                  ' *',
                  style: PostgramTypography.labelStyle(context).copyWith(
                    color: PostgramColors.error,
                  ),
                ),
            ],
          ),
        if (label != null) const SizedBox(height: PostgramSpacing.space2),
        if (child != null) child!,
        if (hint != null && error == null)
          Padding(
            padding: const EdgeInsets.only(top: PostgramSpacing.space2),
            child: Text(
              hint!,
              style: PostgramTypography.captionSmallStyle(context),
            ),
          ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: PostgramSpacing.space2),
            child: Text(
              error!,
              style: PostgramTypography.captionSmallStyle(context).copyWith(
                color: PostgramColors.error,
              ),
            ),
          ),
      ],
    );
  }
}

/// Legacy compatibility
abstract final class PInput {
  static Widget text({
    TextEditingController? controller,
    String? hint,
    ValueChanged<String>? onChanged,
  }) =>
      PostgramTextField(
        controller: controller,
        hintText: hint,
        onChanged: onChanged,
      );

  static Widget url({
    TextEditingController? controller,
    String? hint,
    ValueChanged<String>? onChanged,
  }) =>
      PostgramUrlField(
        controller: controller,
        hintText: hint,
        onChanged: onChanged,
      );

  static Widget search({
    TextEditingController? controller,
    String? hint,
    ValueChanged<String>? onChanged,
  }) =>
      PostgramSearchField(
        controller: controller,
        hintText: hint,
        onChanged: onChanged,
      );
}
