import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/features/polls/repositories/poll_repository.dart';
import 'package:postgram/features/polls/widgets/poll_preview.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Embeds the realtime poll referenced by a feed post.
class PostPollPreview extends ConsumerWidget {
  const PostPollPreview({super.key, required this.pollId});

  final String pollId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pollAsync = ref.watch(pollStreamProvider(pollId));
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.palette.border),
      ),
      child: pollAsync.when(
        loading: () => SizedBox(
          height: 150,
          child: Center(
            child: CircularProgressIndicator(
              color: context.palette.brand,
            ),
          ),
        ),
        error: (error, _) => _PollMessage(
          icon: Icons.cloud_off_rounded,
          text: 'Could not load this poll. Pull to refresh and try again.',
          onRetry: () => ref.invalidate(pollStreamProvider(pollId)),
        ),
        data: (poll) {
          if (poll.userId.isEmpty || poll.question.isEmpty) {
            return const _PollMessage(
              icon: Icons.poll_outlined,
              text: 'This poll is no longer available.',
            );
          }
          return PollPreview(
            poll: poll,
            showAuthor: false,
            onVote: (option) async {
              try {
                await ref.read(pollRepositoryProvider).vote(
                      pollId: poll.id,
                      optionId: option.id,
                    );
              } catch (error) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Could not record your vote: $error')),
                );
              }
            },
          );
        },
      ),
    );
  }
}

class _PollMessage extends StatelessWidget {
  const _PollMessage({required this.icon, required this.text, this.onRetry});

  final IconData icon;
  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Icon(icon, color: context.palette.brand),
          const SizedBox(height: 8),
          Text(text, textAlign: TextAlign.center),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}
