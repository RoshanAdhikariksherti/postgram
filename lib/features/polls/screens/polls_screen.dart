import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:postgram/features/polls/models/poll_model.dart';
import 'package:postgram/features/polls/repositories/poll_repository.dart';
import 'package:postgram/features/polls/widgets/poll_preview.dart';

/// Lists real polls from Firestore with search, filtering, voting and owner controls.
class PollsScreen extends ConsumerStatefulWidget {
  const PollsScreen({super.key});

  @override
  ConsumerState<PollsScreen> createState() => _PollsScreenState();
}

class _PollsScreenState extends ConsumerState<PollsScreen> {
  static const _filters = ['All', 'Active', 'My Polls', 'Ended'];
  final _searchController = TextEditingController();
  String _selectedFilter = 'All';
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _confirmDelete(PollModel poll) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete poll?'),
        content: const Text('This poll and its votes will be permanently removed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: context.palette.negative,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ref.read(pollRepositoryProvider).deletePoll(poll.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Poll deleted')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not delete poll: $error')),
      );
    }
  }

  Future<void> _closePoll(PollModel poll) async {
    try {
      await ref.read(pollRepositoryProvider).closePoll(poll.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Poll ended')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not end poll: $error')),
      );
    }
  }

  List<PollModel> _applyFilters(List<PollModel> polls, String currentUid) {
    final q = _query.trim().toLowerCase();
    return polls.where((poll) {
      switch (_selectedFilter) {
        case 'Active':
          if (poll.isExpired) return false;
        case 'My Polls':
          if (currentUid.isEmpty || poll.userId != currentUid) return false;
        case 'Ended':
          if (!poll.isExpired) return false;
      }
      if (q.isNotEmpty) {
        final inQuestion = poll.question.toLowerCase().contains(q);
        final inUser = poll.username.toLowerCase().contains(q);
        final inOptions = poll.options.any((o) => o.text.toLowerCase().contains(q));
        if (!inQuestion && !inUser && !inOptions) return false;
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final repository = ref.read(pollRepositoryProvider);
    final pollsAsync = ref.watch(_recentPollsProvider);
    final currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        title: const AppBarTitleWithLogo(child: Text('Polls')),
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
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
            child: TextField(
              controller: _searchController,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'Search polls, options or creators...',
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                      )
                    : null,
                isDense: true,
                filled: true,
                fillColor: p.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: p.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: p.border),
                ),
              ),
            ),
          ),
          SizedBox(
            height: 46,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              itemCount: _filters.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final filter = _filters[index];
                return ChoiceChip(
                  label: Text(filter),
                  selected: _selectedFilter == filter,
                  onSelected: (_) => setState(() => _selectedFilter = filter),
                );
              },
            ),
          ),
          Expanded(
            child: pollsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => _StateMessage(
                icon: Icons.cloud_off_rounded,
                title: 'Could not load polls',
                message: '$error',
                actionLabel: 'Retry',
                onAction: () => ref.invalidate(_recentPollsProvider),
              ),
              data: (allPolls) {
                final polls = _applyFilters(allPolls, currentUid);
                if (polls.isEmpty) {
                  return _StateMessage(
                    icon: Icons.bar_chart_rounded,
                    title: _query.isNotEmpty
                        ? 'No matching polls'
                        : 'No polls in $_selectedFilter',
                    message: 'Create a new poll to gather opinions from your community.',
                    actionLabel: 'Create Poll',
                    onAction: () => context.push('/polls/create'),
                  );
                }
                return RefreshIndicator(
                  color: p.brand,
                  onRefresh: () async {
                    ref.invalidate(_recentPollsProvider);
                    await ref.read(_recentPollsProvider.future);
                  },
                  child: ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: polls.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final poll = polls[index];
                      final isOwner = currentUid.isNotEmpty && poll.userId == currentUid;
                      return PollPreview(
                        poll: poll,
                        onClose: isOwner ? () => _closePoll(poll) : null,
                        onDelete: isOwner ? () => _confirmDelete(poll) : null,
                        onVote: (option) => repository.vote(
                          pollId: poll.id,
                          optionId: option.id,
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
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
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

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
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 16),
              FilledButton(
                onPressed: onAction,
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
