import 'package:postgram/core/theme/design_tokens.dart';
import 'package:flutter/material.dart';
import 'package:postgram/core/utils/constants.dart';
import 'package:postgram/features/sessions_management/models/session_model.dart';

/// Card for displaying a session in a list
class SessionCard extends StatelessWidget {
  final SessionModel session;
  final bool isCurrent;
  final VoidCallback? onTap;
  final VoidCallback? onRevoke;
  final VoidCallback? onRename;
  final bool showActions;

  const SessionCard({
    super.key,
    required this.session,
    this.isCurrent = false,
    this.onTap,
    this.onRevoke,
    this.onRename,
    this.showActions = true,
  });

  @override
  Widget build(BuildContext context) {
    final isExpired = session.isExpiredAt(DateTime.now());
    final isTrusted = session.isTrusted;

    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isCurrent
              ? Theme.of(context).colorScheme.primary
              : Colors.transparent,
          width: 2,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header row
              Row(
                children: [
                  Icon(
                    _getDeviceIcon(session.deviceType),
                    size: 28,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          session.deviceName,
                          style:
                              Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                        ),
                        Text(
                          session.platform,
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: Theme.of(context).disabledColor,
                                  ),
                        ),
                      ],
                    ),
                  ),
                  if (isCurrent)
                    Chip(
                      label:
                          const Text('Current', style: TextStyle(fontSize: 10)),
                      backgroundColor: context.palette.positive.withValues(alpha: 0.2),
                      labelStyle: TextStyle(color: context.palette.positive),
                      padding: EdgeInsets.zero,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                ],
              ),

              const SizedBox(height: AppSpacing.sm),

              // Status row
              Row(
                children: [
                  Icon(
                    isTrusted ? Icons.security : Icons.lock_open,
                    size: 16,
                    color: isTrusted ? context.palette.positive : context.palette.textMuted,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    session.isRevoked
                        ? 'Ended record'
                        : isExpired
                            ? 'Expired record'
                            : isTrusted
                                ? 'Trusted flag'
                                : 'No trusted flag',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: session.isRevoked || isExpired
                              ? context.palette.textMuted
                              : isTrusted
                                  ? context.palette.positive
                                  : context.palette.textMuted,
                        ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Icon(
                    isExpired ? Icons.timer_off : Icons.timer,
                    size: 16,
                    color: isExpired ? context.palette.negative : context.palette.textMuted,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _formatRelativeTime(session.lastActiveAt),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).disabledColor,
                        ),
                  ),
                ],
              ),

              if (showActions) ...[
                const SizedBox(height: AppSpacing.sm),
                const Divider(height: 0),
                const SizedBox(height: AppSpacing.sm),

                // Action buttons
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (onRename != null && !session.isRevoked)
                      TextButton.icon(
                        icon: const Icon(Icons.edit_outlined, size: 16),
                        label: Text(
                          'Rename',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        onPressed: onRename,
                      ),
                    if (onRevoke != null &&
                        !session.isCurrent &&
                        !session.isRevoked)
                      TextButton.icon(
                        icon: Icon(Icons.delete,
                            size: 16, color: context.palette.negative),
                        label: Text(
                          'Mark Ended',
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: context.palette.negative,
                                  ),
                        ),
                        onPressed: onRevoke,
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  IconData _getDeviceIcon(String deviceType) {
    switch (deviceType) {
      case 'mobile':
        return Icons.phone_iphone;
      case 'tablet':
        return Icons.tablet;
      case 'desktop':
        return Icons.desktop_windows;
      case 'web':
        return Icons.language;
      default:
        return Icons.device_unknown;
    }
  }

  String _formatRelativeTime(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inMinutes < 1) {
      return 'Just now';
    } else if (difference.inHours < 1) {
      return '${difference.inMinutes} min ago';
    } else if (difference.inDays < 1) {
      return '${difference.inHours} hours ago';
    } else if (difference.inDays < 7) {
      return '${difference.inDays} days ago';
    } else if (difference.inDays < 30) {
      final weeks = (difference.inDays / 7).floor();
      return '$weeks weeks ago';
    } else if (difference.inDays < 365) {
      final months = (difference.inDays / 30).floor();
      return '$months months ago';
    } else {
      final years = (difference.inDays / 365).floor();
      return '$years years ago';
    }
  }
}

/// Session list item (simpler version)
class SessionListItem extends StatelessWidget {
  final SessionModel session;
  final bool isCurrent;
  final VoidCallback? onTap;
  final Widget? trailing;

  const SessionListItem({
    super.key,
    required this.session,
    this.isCurrent = false,
    this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(_getDeviceIcon(session.deviceType)),
      title: Text(session.deviceName),
      subtitle: Row(
        children: [
          if (isCurrent)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: Chip(
                label: const Text('Current', style: TextStyle(fontSize: 10)),
                backgroundColor: context.palette.positive.withValues(alpha: 0.2),
                labelStyle: TextStyle(color: context.palette.positive),
                padding: EdgeInsets.zero,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          Text(session.platform),
        ],
      ),
      trailing: trailing ??
          Text(
            _formatRelativeTime(session.lastActiveAt),
            style: Theme.of(context).textTheme.bodySmall,
          ),
      onTap: onTap,
    );
  }

  IconData _getDeviceIcon(String deviceType) {
    switch (deviceType) {
      case 'mobile':
        return Icons.phone_iphone;
      case 'tablet':
        return Icons.tablet;
      case 'desktop':
        return Icons.desktop_windows;
      case 'web':
        return Icons.language;
      default:
        return Icons.device_unknown;
    }
  }

  String _formatRelativeTime(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inMinutes < 1) {
      return 'Just now';
    } else if (difference.inHours < 1) {
      return '${difference.inMinutes}m';
    } else if (difference.inDays < 1) {
      return '${difference.inHours}h';
    } else {
      return '${difference.inDays}d';
    }
  }
}
