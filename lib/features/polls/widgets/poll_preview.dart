import 'package:flutter/material.dart';
import 'package:postgram/core/design_system/spacing.dart';

import '../models/poll_model.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Real poll card: numbers come from Firestore vote counts, tapping an option
/// casts a vote through [onVote].
class PollPreview extends StatelessWidget {
  const PollPreview({
    super.key,
    required this.poll,
    this.onVote,
    this.showAuthor = true,
  });

  final PollModel poll;
  final ValueChanged<PollOption>? onVote;
  final bool showAuthor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final hasVoted = poll.options.any((option) => option.isSelected);
    final total = poll.totalVotes;
    final canVote = !poll.isExpired && onVote != null && !hasVoted;
    return Padding(
      padding: const EdgeInsets.all(PostgramSpacing.medium),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showAuthor)
            Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: isDark
                      ? context.palette.card
                      : context.palette.elevated,
                  backgroundImage:
                      (poll.userAvatar != null && poll.userAvatar!.isNotEmpty)
                      ? NetworkImage(poll.userAvatar!)
                      : null,
                  child: (poll.userAvatar == null || poll.userAvatar!.isEmpty)
                      ? Text(
                          poll.username.isNotEmpty
                              ? poll.username[0].toUpperCase()
                              : 'A',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: context.palette.onBrand,
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: PostgramSpacing.xSmall),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      poll.username,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: context.palette.textPrimary,
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                IconButton(
                  icon: Icon(
                    Icons.more_vert_rounded,
                    color: context.palette.textPrimary,
                    size: 18,
                  ),
                  onPressed: () => _showResults(context),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
          if (showAuthor) const SizedBox(height: PostgramSpacing.medium),
          Text(
            poll.question,
            style: theme.textTheme.bodyLarge?.copyWith(
              fontWeight: FontWeight.bold,
              color: context.palette.textPrimary,
            ),
          ),
          const SizedBox(height: PostgramSpacing.medium),
          Column(
            children: [
              for (final option in poll.options)
                _PollOptionBar(
                  option: option,
                  percentage: total == 0 ? 0 : (option.voteCount / total) * 100,
                  isDark: isDark,
                  onTap: canVote ? () => onVote!(option) : null,
                ),
            ],
          ),
          const SizedBox(height: PostgramSpacing.medium),
          Row(
            children: [
              Text(
                poll.isExpired
                    ? 'Poll ended'
                    : 'Poll ends in ${poll.timeRemaining}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: context.palette.textPrimary.withValues(alpha: 0.6),
                ),
              ),
              const Spacer(),
              Text(
                '$total ${total == 1 ? 'vote' : 'votes'}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: context.palette.brand,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          if (canVote)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Tap an option to vote',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: context.palette.brand,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _showResults(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.bar_chart_rounded, size: 20),
              title: const Text('Poll results'),
              subtitle: Text('${poll.totalVotes} total votes'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                showDialog<void>(
                  context: context,
                  builder: (dialogContext) => AlertDialog(
                    title: Text(poll.question),
                    content: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final option in poll.options)
                          ListTile(
                            dense: true,
                            title: Text(option.text),
                            trailing: Text('${option.voteCount}'),
                          ),
                      ],
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(dialogContext).pop(),
                        child: const Text('Close'),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _PollOptionBar extends StatelessWidget {
  const _PollOptionBar({
    required this.option,
    required this.percentage,
    required this.isDark,
    this.onTap,
  });

  final PollOption option;
  final double percentage;
  final bool isDark;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isSelected = option.isSelected;
    return Padding(
      padding: const EdgeInsets.only(bottom: PostgramSpacing.xSmall),
      child: GestureDetector(
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(PostgramSpacing.medium),
          child: Stack(
            children: [
              Container(
                height: 48,
                color: isDark ? context.palette.card : context.palette.elevated,
              ),
              FractionallySizedBox(
                widthFactor: (percentage / 100).clamp(0.0, 1.0),
                child: Container(
                  height: 48,
                  color: isSelected
                      ? context.palette.brand
                      : context.palette.brand.withValues(alpha: 0.3),
                ),
              ),
              SizedBox(
                height: 48,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: PostgramSpacing.medium,
                  ),
                  child: Row(
                    children: [
                      if (option.emoji != null && option.emoji!.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: Text(
                            option.emoji!,
                            style: const TextStyle(fontSize: 16),
                          ),
                        ),
                      Expanded(
                        child: Text(
                          option.text,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: isSelected
                                ? context.palette.onBrand
                                : context.palette.textPrimary,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        '${percentage.toStringAsFixed(0)}%',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: isSelected
                              ? context.palette.onBrand
                              : context.palette.textPrimary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
