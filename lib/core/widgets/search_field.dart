import 'package:flutter/material.dart';
import 'package:postgram/core/theme/design_tokens.dart';

class SearchField extends StatelessWidget {
  final TextEditingController? controller;
  final String? hintText;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onSubmitted;
  final Widget? prefixIcon;
  final Widget? suffixIcon;

  const SearchField({
    super.key,
    this.controller,
    this.hintText,
    this.onChanged,
    this.onSubmitted,
    this.prefixIcon,
    this.suffixIcon,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return TextField(
      controller: controller,
      style: TextStyle(color: palette.textPrimary),
      decoration: InputDecoration(
        hintText: hintText ?? 'Search...',
        hintStyle: TextStyle(color: palette.textMuted),
        prefixIcon: prefixIcon ?? Icon(Icons.search_rounded, color: palette.textMuted),
        suffixIcon: suffixIcon,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
          borderSide: BorderSide.none,
        ),
        filled: true,
        fillColor: palette.elevated,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: DesignTokens.space4,
          vertical: DesignTokens.space2,
        ),
      ),
      onChanged: onChanged,
      onSubmitted: (_) => onSubmitted?.call(),
    );
  }
}
