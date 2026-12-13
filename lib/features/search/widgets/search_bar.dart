import 'package:flutter/material.dart';
import 'package:postgram/core/theme/design_tokens.dart';
class PostgramSearchBar extends StatelessWidget {
  final String hintText;
  final String? initialValue;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onClear;
  final TextEditingController? controller;

  const PostgramSearchBar({
    super.key,
    this.hintText = 'Search',
    this.initialValue,
    this.onChanged,
    this.onSubmitted,
    this.onClear,
    this.controller,
  });

  @override
  Widget build(BuildContext context) {
    final hasQuery =
        initialValue?.isNotEmpty ?? controller?.text.isNotEmpty ?? false;

    return Container(
      height: 44,
      decoration: BoxDecoration(
        color:
            context.palette.surface,
        borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
      ),
      child: Row(
        children: [
          const SizedBox(width: DesignTokens.space3),
          Icon(
            Icons.search,
            color: context.palette.textMuted,
            size: 20,
          ),
          const SizedBox(width: DesignTokens.space2),
          Expanded(
            child: TextField(
              controller: controller,
              decoration: InputDecoration(
                hintText: hintText,
                hintStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: context.palette.textMuted,
                    ),
                border: InputBorder.none,
                isDense: true,
              ),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: context.palette.textPrimary,
                  ),
              onChanged: onChanged,
              onSubmitted: onSubmitted,
              textInputAction: TextInputAction.search,
            ),
          ),
          if (hasQuery) ...[
            IconButton(
              icon: Icon(
                Icons.close,
                color: context.palette.textMuted,
                size: 18,
              ),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              onPressed: onClear,
            ),
          ],
          const SizedBox(width: DesignTokens.space2),
        ],
      ),
    );
  }
}
