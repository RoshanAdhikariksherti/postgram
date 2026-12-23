import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/discovery/models/user_suggestion_model.dart';
import 'package:postgram/features/discovery/providers/discovery_provider.dart';
import 'package:postgram/features/followers/providers/following_provider.dart';

class SuggestedForYouScreen extends ConsumerStatefulWidget {
  const SuggestedForYouScreen({super.key});

  @override
  ConsumerState<SuggestedForYouScreen> createState() =>
      _SuggestedForYouScreenState();
}

class _SuggestedForYouScreenState extends ConsumerState<SuggestedForYouScreen> {
  final Map<String, bool> _followOverrides = {};
  final Set<String> _pending = {};
  final Set<String> _dismissed = {};
  final Set<String> _requested = {};

  Future<void> _toggleFollow(
    UserSuggestionModel user,
    bool wasFollowing,
  ) async {
    if (_pending.contains(user.id)) return;
    setState(() => _pending.add(user.id));
    try {
      final notifier = ref.read(followUserProvider.notifier);
      if (wasFollowing) {
        await notifier.unfollowUser(user.id);
        if (mounted) setState(() => _followOverrides[user.id] = false);
      } else {
        final outcome = await notifier.followUser(user.id);
        if (!mounted) return;
        if (outcome == FollowOutcome.requested) {
          _followOverrides.remove(user.id);
          _requested.add(user.id);
          setState(() {});
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Follow request sent')),
          );
        } else {
          _requested.remove(user.id);
          setState(() => _followOverrides[user.id] = true);
        }
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _followOverrides.remove(user.id);
        _requested.remove(user.id);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not update follow right now')),
      );
    } finally {
      if (mounted) setState(() => _pending.remove(user.id));
    }
  }

  Future<void> _cancel(UserSuggestionModel user) async {
    if (_pending.contains(user.id)) return;
    setState(() => _pending.add(user.id));
    try {
      await ref.read(followUserProvider.notifier).cancelFollowRequest(user.id);
      if (!mounted) return;
      setState(() => _requested.remove(user.id));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Follow request cancelled')),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not cancel request')),
        );
      }
    } finally {
      if (mounted) setState(() => _pending.remove(user.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    const primaryViolet = Color(0xFF6425ED);
    final suggestionsAsync = ref.watch(userSuggestionsProvider);
    final followingUids =
        ref.watch(followingUidsProvider).valueOrNull ?? const <String>{};
    final sentRequests =
        ref.watch(sentFollowRequestsProvider).valueOrNull ??
        const <String>{};

    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.surface,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new,
            size: 20,
            color: context.palette.textPrimary,
          ),
          onPressed: () {
            if (context.canPop()) context.pop();
          },
        ),
        title: AppBarTitleWithLogo(
          child: Text(
            'Suggested For You',
            style: TextStyle(
              color: context.palette.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        actions: [
          IconButton(
            icon: Icon(
              Icons.refresh_rounded,
              size: 22,
              color: context.palette.textPrimary,
            ),
            onPressed: () => ref.invalidate(userSuggestionsProvider),
          ),
        ],
      ),
      body: suggestionsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Could not load suggestions'),
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: () => ref.invalidate(userSuggestionsProvider),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
        data: (users) {
          final visible = users
              .where((u) => !_dismissed.contains(u.id))
              .toList();
          if (visible.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.people_outline_rounded,
                      size: 46,
                      color: primaryViolet,
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'No more suggestions right now',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: () => context.push('/find-people'),
                      child: const Text('Search People'),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'People You May Know',
                    style: TextStyle(
                      color: context.palette.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  GestureDetector(
                    onTap: () => context.push('/find-people'),
                    child: const Row(
                      children: [
                        Text(
                          'See all',
                          style: TextStyle(
                            color: primaryViolet,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(width: 2),
                        Icon(
                          Icons.chevron_right,
                          size: 16,
                          color: primaryViolet,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              for (final user in visible)
                Builder(
                  builder: (context) {
                    final isFollowing =
                        _followOverrides[user.id] ??
                        followingUids.contains(user.id);
                    final requested =
                        _requested.contains(user.id) ||
                        sentRequests.contains(user.id);
                    return Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: context.palette.surface,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.04),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              CircleAvatar(
                                radius: 28,
                                backgroundColor: const Color(0xFFF0EDF9),
                                backgroundImage:
                                    (user.avatarUrl != null &&
                                        user.avatarUrl!.isNotEmpty)
                                    ? NetworkImage(user.avatarUrl!)
                                    : null,
                                child:
                                    (user.avatarUrl == null ||
                                        user.avatarUrl!.isEmpty)
                                    ? Text(
                                        (user.name.isNotEmpty
                                                ? user.name[0]
                                                : 'P')
                                            .toUpperCase(),
                                        style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                          color: primaryViolet,
                                        ),
                                      )
                                    : null,
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            user.name.isEmpty
                                                ? user.username
                                                : user.name,
                                            style: TextStyle(
                                              color:
                                                  context.palette.textPrimary,
                                              fontWeight: FontWeight.w700,
                                              fontSize: 15,
                                            ),
                                          ),
                                        ),
                                        if (user.isVerified) ...[
                                          const SizedBox(width: 4),
                                          const Icon(
                                            Icons.verified,
                                            size: 15,
                                            color: primaryViolet,
                                          ),
                                        ],
                                      ],
                                    ),
                                    if (user.matchReasonLabel != null)
                                      Text(
                                        user.matchReasonLabel!,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Color(0xFF6425ED),
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    Text(
                                      '${user.connectionCount} followers',
                                      style: TextStyle(
                                        color: context.palette.textSecondary,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                    if (user.bio != null &&
                                        user.bio!.trim().isNotEmpty) ...[
                                      const SizedBox(height: 6),
                                      Text(
                                        user.bio!,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: context.palette.textSecondary,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              IconButton(
                                onPressed: () =>
                                    setState(() => _dismissed.add(user.id)),
                                icon: const Icon(Icons.close_rounded, size: 18),
                                tooltip: 'Dismiss',
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: ElevatedButton(
                                  onPressed: _pending.contains(user.id)
                                      ? null
                                      : () => requested
                                            ? _cancel(user)
                                            : _toggleFollow(user, isFollowing),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: (isFollowing || requested)
                                        ? const Color(0xFFEDE9FE)
                                        : primaryViolet,
                                    foregroundColor: (isFollowing || requested)
                                        ? primaryViolet
                                        : Colors.white,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  child: Text(
                                    requested
                                        ? 'Requested'
                                        : (isFollowing ? 'Following' : 'Follow'),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              OutlinedButton(
                                onPressed: () => context.push(
                                  '/user-profile',
                                  extra: {'uid': user.id},
                                ),
                                style: OutlinedButton.styleFrom(
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                child: const Text('View'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
            ],
          );
        },
      ),
    );
  }
}
