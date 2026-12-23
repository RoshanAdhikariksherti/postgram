import 'package:flutter/material.dart';
import 'package:postgram/core/design_system/spacing.dart';

import '../models/poll_model.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Real poll card: numbers come from Firestore vote counts, tapping an option
/// casts a vote through [onVote].
///
/// Voting is optimistic: the tapped option (and its recalculated share) is
/// shown immediately, then [onVote] performs the Firestore transaction in the
/// background. The local override is dropped once the authoritative stream
/// reflects the same vote, and rolled back with a snackbar if [onVote] throws.
class PollPreview extends StatefulWidget {
  const PollPreview({
    super.key,
    required this.poll,
    this.onVote,
    this.onClose,
    this.onDelete,
    this.showAuthor = true,
  });

  final PollModel poll;

  /// Casts a vote for [option]. Must return a Future that completes when the
  /// write is durable and throws on failure so the card can roll back.
  final Future<void> Function(PollOption)? onVote;
  final VoidCallback? onClose;
  final VoidCallback? onDelete;
  final bool showAuthor;

  @override
  State<PollPreview> createState() => _PollPreviewState();
}

class _PollPreviewState extends State<PollPreview> {
  /// Locally applied vote shown immediately while the transaction round-trips.
  /// Null means "no pending local override" — the widget falls back to
  /// [widget.poll] (the authoritative stream value).
  PollModel? _optimistic;

  /// Option id the user tapped, used to detect when [widget.poll] has caught up
  /// so the local override can be dropped without a flicker.
  String? _pendingOptionId;

  bool _submitting = false;

  PollModel get _poll => _optimistic ?? widget.poll;

  @override
  void didUpdateWidget(covariant PollPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    final pending = _pendingOptionId;
    if (pending != null &&
        widget.poll.options.any(
          (option) => option.id == pending && option.isSelected,
        )) {
      // The stream now carries our vote; drop the local override.
      _optimistic = null;
      _pendingOptionId = null;
    }
  }

  Future<void> _handleVote(PollOption option) async {
    if (_submitting || widget.onVote == null) return;
    final base = _poll;

    String? previousId;
    for (final o in base.options) {
      if (o.isSelected) {
        previousId = o.id;
        break;
      }
    }
    // Already voted for this option — nothing to change (matches the
    // transaction's early-return guard).
    if (previousId == option.id) return;

    final optimistic = base.copyWith(
      totalVotes: base.totalVotes + (previousId == null ? 1 : 0),
      options: [
        for (final o in base.options)
          o.copyWith(
            isSelected: o.id == option.id,
            voteCount: o.id == option.id
                ? o.voteCount + 1
                : (previousId != null && o.id == previousId)
                    ? (o.voteCount - 1 < 0 ? 0 : o.voteCount - 1)
                    : o.voteCount,
          ),
      ],
    );

    setState(() {
      _optimistic = optimistic;
      _pendingOptionId = option.id;
      _submitting = true;
    });

    try {
      await widget.onVote!(option);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _optimistic = null;
        _pendingOptionId = null;
        _submitting = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not record your vote: $error')),
      );
      return;
    }
    if (mounted) setState(() => _submitting = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final poll = _poll;
    final hasVoted = poll.options.any((option) => option.isSelected);
    final total = poll.totalVotes;
    final canVote = !poll.isExpired && widget.onVote != null;
    return Padding(
      padding: const EdgeInsets.all(PostgramSpacing.medium),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.showAuthor)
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
                      poll.username.isNotEmpty ? poll.username : 'Creator',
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
          if (widget.showAuthor) const SizedBox(height: PostgramSpacing.medium),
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
                  onTap: canVote ? () => _handleVote(option) : null,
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
                hasVoted ? 'Tap another option to change vote' : 'Tap an option to vote',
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
    final poll = _poll;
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
            if (!poll.isExpired && widget.onClose != null)
              ListTile(
                leading: const Icon(Icons.lock_clock_outlined, size: 20),
                title: const Text('End poll early'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  widget.onClose!();
                },
              ),
            if (widget.onDelete != null)
              ListTile(
                leading: Icon(Icons.delete_outline_rounded,
                    size: 20, color: context.palette.negative),
                title: Text('Delete poll',
                    style: TextStyle(color: context.palette.negative)),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  widget.onDelete!();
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
