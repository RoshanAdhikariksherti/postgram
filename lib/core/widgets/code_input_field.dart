import 'package:flutter/material.dart';
import 'package:postgram/core/theme/design_tokens.dart';

class CodeInputField extends StatelessWidget {
  final TextEditingController? controller;
  final String? hintText;
  final ValueChanged<String>? onChanged;
  final int? length;
  final TextInputType? keyboardType;

  const CodeInputField({
    super.key,
    this.controller,
    this.hintText,
    this.onChanged,
    this.length,
    this.keyboardType,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      decoration: InputDecoration(
        hintText: hintText ?? 'Enter code',
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: DesignTokens.space4,
          vertical: DesignTokens.space2,
        ),
      ),
      onChanged: onChanged,
      keyboardType: keyboardType ?? TextInputType.number,
      maxLength: length,
    );
  }
}
