import 'package:flutter/material.dart';
import 'package:postgram/core/theme/design_tokens.dart';

class EngagementBadge extends StatelessWidget {
  final String label;
  final int count;
  final IconData? icon;
  final Color? color;

  const EngagementBadge({
    super.key,
    required this.label,
    required this.count,
    this.icon,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 14, color: color ?? cs.onSurfaceVariant),
          const SizedBox(width: DesignTokens.space1),
        ],
        Text(
          count > 999 ? '${(count / 1000).toStringAsFixed(1)}K' : '$count',
          style: theme.textTheme.bodySmall?.copyWith(
            color: color ?? cs.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
