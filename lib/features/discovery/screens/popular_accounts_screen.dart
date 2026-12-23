import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/design_system/colors.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/discovery/models/user_suggestion_model.dart';
import 'package:postgram/features/discovery/providers/discovery_provider.dart';
import 'package:postgram/features/followers/providers/following_provider.dart';

/// Self-contained display helpers for popular-account cards. These read only
/// stable model primitives (`connectionCount`, `isVerified`, `bio`) so the
/// screen does not depend on any optional model getters.
String _followersText(UserSuggestionModel a) {
  final n = a.connectionCount;
  if (n >= 1000000) {
    final m = n / 1000000;
    return '${m.toStringAsFixed(m >= 10 ? 0 : 1)}M';
  }
  if (n >= 1000) {
    final k = n / 1000;
    return '${k.toStringAsFixed(k >= 10 ? 0 : 1)}K';
  }
  return '$n';
}

String _reasonText(UserSuggestionModel a) {
  if (a.isVerified) return 'Verified creator';
  if ((a.bio ?? '').trim().isNotEmpty) return 'Creator';
  return '${_followersText(a)} followers';
}

/// Fully dynamic Popular Accounts screen.
///
/// Backed by [popularAccountsFeedProvider] (Firestore, cursor-paginated, one
/// instance per category). Categories (`All` / `Verified` / `Creators` / `New`)
/// drive the server query; the list supports pull-to-refresh and infinite
/// scroll, shows real follower counts, and excludes accounts the current user
/// already follows or has a pending request to.
class PopularAccountsScreen extends ConsumerStatefulWidget {
  const PopularAccountsScreen({super.key});

  @override
  ConsumerState<PopularAccountsScreen> createState() =>
      _PopularAccountsScreenState();
}

class _PopularAccountsScreenState extends ConsumerState<PopularAccountsScreen> {
  int _selectedCategoryIndex = 0;
  final Map<String, bool> _followOverrides = {};
  final Set<String> _pending = {};
  final Set<String> _requested = {};

  final List<String> _categories = const ['All', 'Verified', 'Creators', 'New'];

  final ScrollController _scrollController = ScrollController();

  String get _category => _categories[_selectedCategoryIndex];

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 400) {
      final notifier = ref.read(
        popularAccountsFeedProvider(_category).notifier,
      );
      if (!notifier.isLoadingMore && notifier.hasMore) {
        notifier.loadMore();
      }
    }
  }

  void _selectCategory(int index) {
    if (index == _selectedCategoryIndex) return;
    setState(() => _selectedCategoryIndex = index);
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  Future<void> _toggleFollow(
    UserSuggestionModel account,
    bool wasFollowing,
  ) async {
    if (_pending.contains(account.id)) return;
    setState(() => _pending.add(account.id));
    try {
      final notifier = ref.read(followUserProvider.notifier);
      if (wasFollowing) {
        await notifier.unfollowUser(account.id);
        if (mounted) setState(() => _followOverrides[account.id] = false);
      } else {
        final outcome = await notifier.followUser(account.id);
        if (!mounted) return;
        if (outcome == FollowOutcome.requested) {
          _followOverrides.remove(account.id);
          _requested.add(account.id);
          setState(() {});
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Follow request sent')),
          );
        } else {
          _requested.remove(account.id);
          setState(() => _followOverrides[account.id] = true);
        }
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _followOverrides.remove(account.id);
        _requested.remove(account.id);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not update follow right now')),
      );
    } finally {
      if (mounted) setState(() => _pending.remove(account.id));
    }
  }

  Future<void> _cancel(UserSuggestionModel account) async {
    if (_pending.contains(account.id)) return;
    setState(() => _pending.add(account.id));
    try {
      await ref
          .read(followUserProvider.notifier)
          .cancelFollowRequest(account.id);
      if (!mounted) return;
      setState(() => _requested.remove(account.id));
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
      if (mounted) setState(() => _pending.remove(account.id));
    }
  }

  Future<void> _refresh() =>
      ref.read(popularAccountsFeedProvider(_category).notifier).refresh();

  @override
  Widget build(BuildContext context) {
    const primaryViolet = PostgramColors.primaryViolet;
    final feedAsync = ref.watch(popularAccountsFeedProvider(_category));
    final notifier = ref.read(popularAccountsFeedProvider(_category).notifier);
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
            'Popular Accounts',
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
            onPressed: _refresh,
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            height: 52,
            color: context.palette.surface,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              itemCount: _categories.length,
              itemBuilder: (context, index) {
                final isSelected = _selectedCategoryIndex == index;
                return Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: GestureDetector(
                    onTap: () => _selectCategory(index),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? primaryViolet
                            : context.palette.surface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isSelected
                              ? primaryViolet
                              : const Color(0xFFE0DDE8),
                        ),
                      ),
                      child: Text(
                        _categories[index],
                        style: TextStyle(
                          color: isSelected
                              ? Colors.white
                              : context.palette.textPrimary,
                          fontSize: 14,
                          fontWeight: isSelected
                              ? FontWeight.w600
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _refresh,
              color: primaryViolet,
              child: feedAsync.when(
                loading: () => const _LoadingGrid(),
                error: (err, _) => _ErrorState(
                  message: 'Could not load popular accounts',
                  onRetry: _refresh,
                ),
                data: (accounts) {
                  if (accounts.isEmpty) {
                    return ListView(
                      children: [
                        const SizedBox(height: 120),
                        Center(
                          child: Text(
                            _category == 'All'
                                ? 'No popular accounts yet.'
                                : 'No accounts found in this category.',
                            style: TextStyle(
                              color: context.palette.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    );
                  }
                  final showFooter = notifier.hasMore || notifier.isLoadingMore;
                  return GridView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 220,
                          crossAxisSpacing: 14,
                          mainAxisSpacing: 14,
                          childAspectRatio: 0.75,
                        ),
                    itemCount: accounts.length + (showFooter ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index >= accounts.length) {
                        return const Center(
                          child: SizedBox(
                            width: 26,
                            height: 26,
                            child: CircularProgressIndicator(strokeWidth: 2.4),
                          ),
                        );
                      }
                      final account = accounts[index];
                      final isFollowing =
                          _followOverrides[account.id] ??
                          followingUids.contains(account.id);
                      final isPending = _pending.contains(account.id);
                      final requested =
                          _requested.contains(account.id) ||
                          sentRequests.contains(account.id);

                      return InkWell(
                        onTap: () => context.push(
                          '/user-profile',
                          extra: {'uid': account.id},
                        ),
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          decoration: BoxDecoration(
                            color: context.palette.surface,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.04),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                height: 76,
                                width: double.infinity,
                                decoration: const BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      Color(0xFF6425ED),
                                      Color(0xFF8B5CF6),
                                    ],
                                  ),
                                ),
                                alignment: Alignment.bottomLeft,
                                padding: const EdgeInsets.only(
                                  left: 10,
                                  bottom: 8,
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    CircleAvatar(
                                      radius: 22,
                                      backgroundColor: Colors.white,
                                      backgroundImage:
                                          (account.avatarUrl != null &&
                                              account.avatarUrl!.isNotEmpty)
                                          ? NetworkImage(account.avatarUrl!)
                                          : null,
                                      child:
                                          (account.avatarUrl == null ||
                                              account.avatarUrl!.isEmpty)
                                          ? Text(
                                              (account.name.isNotEmpty
                                                      ? account.name[0]
                                                      : 'P')
                                                  .toUpperCase(),
                                              style: const TextStyle(
                                                color: primaryViolet,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            )
                                          : null,
                                    ),
                                    const Spacer(),
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        right: 10,
                                        bottom: 2,
                                      ),
                                      child: _FollowersPill(
                                        label:
                                            '${_followersText(account)} followers',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.all(10),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              account.name.isEmpty
                                                  ? account.username
                                                  : account.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color:
                                                    context.palette.textPrimary,
                                                fontWeight: FontWeight.w700,
                                                fontSize: 13.5,
                                              ),
                                            ),
                                          ),
                                          if (account.isVerified) ...[
                                            const SizedBox(width: 4),
                                            const Icon(
                                              Icons.verified,
                                              size: 14,
                                              color: primaryViolet,
                                            ),
                                          ],
                                          if (account.isPrivate) ...[
                                            const SizedBox(width: 4),
                                            Icon(
                                              Icons.lock_outline_rounded,
                                              size: 13,
                                              color:
                                                  context.palette.textSecondary,
                                            ),
                                          ],
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '@${account.username}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: context.palette.textSecondary,
                                          fontSize: 11.5,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        _reasonText(account),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: context.palette.textSecondary,
                                          fontSize: 11.5,
                                          fontStyle: FontStyle.italic,
                                        ),
                                      ),
                                      const Spacer(),
                                      SizedBox(
                                        width: double.infinity,
                                        child: ElevatedButton(
                                          onPressed: isPending
                                              ? null
                                              : () => requested
                                                    ? _cancel(account)
                                                    : _toggleFollow(
                                                        account,
                                                        isFollowing,
                                                      ),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor:
                                                (isFollowing || requested)
                                                ? const Color(0xFFEDE9FE)
                                                : primaryViolet,
                                            foregroundColor:
                                                (isFollowing || requested)
                                                ? primaryViolet
                                                : Colors.white,
                                            elevation: 0,
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 8,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                          ),
                                          child: Text(
                                            requested
                                                ? 'Requested'
                                                : (isFollowing
                                                      ? 'Following'
                                                      : 'Follow'),
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FollowersPill extends StatelessWidget {
  const _FollowersPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _LoadingGrid extends StatelessWidget {
  const _LoadingGrid();

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 220,
        crossAxisSpacing: 14,
        mainAxisSpacing: 14,
        childAspectRatio: 0.75,
      ),
      itemCount: 6,
      itemBuilder: (context, index) => Container(
        decoration: BoxDecoration(
          color: context.palette.surface,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Center(child: CircularProgressIndicator()),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        const SizedBox(height: 120),
        Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                message,
                style: TextStyle(color: context.palette.textSecondary),
              ),
              const SizedBox(height: 8),
              ElevatedButton(onPressed: onRetry, child: const Text('Retry')),
            ],
          ),
        ),
      ],
    );
  }
}
