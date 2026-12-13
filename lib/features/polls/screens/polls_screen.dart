import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/polls/models/poll_model.dart';
import 'package:postgram/features/polls/repositories/poll_repository.dart';
import 'package:postgram/features/polls/widgets/poll_preview.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Lists real polls from Firestore and casts real votes.
class PollsScreen extends ConsumerWidget {
  const PollsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repository = ref.read(pollRepositoryProvider);
    final pollsAsync = ref.watch(_recentPollsProvider);
    return Scaffold(
      appBar: AppBar(
        title: AppBarTitleWithLogo(child: const Text('Polls')),
        actions: [
          IconButton(
            tooltip: 'Create poll',
            icon: const Icon(Icons.add_rounded),
            onPressed: () => context.push('/polls/create'),
          ),
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => ref.invalidate(_recentPollsProvider),
          ),
        ],
      ),
      body: pollsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _StateMessage(
          icon: Icons.cloud_off_rounded,
          title: 'Polls load हुन सकेन',
          message: '$error',
        ),
        data: (polls) {
          if (polls.isEmpty) {
            return const _StateMessage(
              icon: Icons.bar_chart_rounded,
              title: 'अझै कुनै poll छैन',
              message: 'Create बाट poll बनाउनुहोस्।',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: polls.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final poll = polls[index];
              return PollPreview(
                poll: poll,
                onVote: (option) async {
                  try {
                    await repository.vote(
                      pollId: poll.id,
                      optionId: option.id,
                    );
                  } catch (error) {
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Vote हुन सकेन: $error')),
                    );
                  }
                },
              );
            },
          );
        },
      ),
    );
  }
}

final _recentPollsProvider = StreamProvider<List<PollModel>>(
  (ref) => ref.watch(pollRepositoryProvider).watchRecentPolls(),
);

class _StateMessage extends StatelessWidget {
  const _StateMessage({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: context.palette.brand),
            const SizedBox(height: 16),
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
