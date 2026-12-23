import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/explore/models/explore_models.dart';
import 'package:postgram/features/explore/providers/explore_provider.dart';
import 'package:postgram/features/discovery/providers/discovery_provider.dart';
import 'package:postgram/features/followers/providers/following_provider.dart';
import 'package:postgram/core/widgets/avatar_widget.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// ============================================================================
/// HOME POPULAR ACCOUNTS
/// ============================================================================
///
/// Horizontal "Popular Accounts" rail shown on the Home tab, (moved here
/// from the deleted Explore tab) directly under the Trending Topics section.
///
/// Data flows from `popularAccountsProvider` (Firestore, see
/// `ExploreRepository.popularAccounts()`) — no bundled fake accounts. Tap a
/// card to open that profile; the pill button toggles follow / following via
/// [FollowUserNotifier]. "See all" opens the full `PopularAccountsScreen`.
/// ============================================================================

class HomePopularAccounts extends ConsumerStatefulWidget {
  const HomePopularAccounts({super.key});

  @override
  ConsumerState<HomePopularAccounts> createState() => _HomePopularAccounts();
}

class _HomePopularAccounts extends ConsumerState<HomePopularAccounts> {
  final Set<String> _doneUids = {};
  List<PopularAccount>? _source;
  List<PopularAccount> _shuffled = const [];

  /// Random order, reshuffled only when the fetched list changes so the rail
  /// doesn't jump around on every follow tap.
  List<PopularAccount> _orderAccounts(List<PopularAccount> accounts) {
    if (!identical(accounts, _source)) {
      _source = accounts;
      _shuffled = List<PopularAccount>.of(accounts)..shuffle(Random());
    }
    return _shuffled;
  }

  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.invalidate(popularAccountsProvider));
  }

  Future<void> _toggle(String uid, bool wasFollowing) async {
    if (uid.isEmpty || _doneUids.contains(uid)) return;
    setState(() => _doneUids.add(uid));
    try {
      final notifier = ref.read(followUserProvider.notifier);
      if (wasFollowing) {
        await notifier.unfollowUser(uid);
        if (mounted) setState(() => _isFollowing[uid] = false);
      } else {
        final outcome = await notifier.followUser(uid);
        if (!mounted) return;
        if (outcome == FollowOutcome.requested) {
          _isFollowing.remove(uid);
          _requested.add(uid);
          setState(() {});
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Follow request sent')),
          );
        } else {
          _requested.remove(uid);
          setState(() => _isFollowing[uid] = true);
        }
      }
    } catch (error) {
      if (mounted) {
        setState(() => _isFollowing.remove(uid));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update follow: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _doneUids.remove(uid));
    }
  }

  final Map<String, bool> _isFollowing = {};
  final Set<String> _requested = {};

  Future<void> _cancel(String uid) async {
    if (uid.isEmpty || _doneUids.contains(uid)) return;
    setState(() => _doneUids.add(uid));
    try {
      await ref.read(followUserProvider.notifier).cancelFollowRequest(uid);
      if (!mounted) return;
      setState(() => _requested.remove(uid));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Follow request cancelled')),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not cancel request: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _doneUids.remove(uid));
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    final accountsAsync = ref.watch(popularAccountsProvider);
    final followingUids =
        ref.watch(followingUidsProvider).valueOrNull ?? const <String>{};
    final sentRequests =
        ref.watch(sentFollowRequestsProvider).valueOrNull ??
        const <String>{};

    return Container(
      color: palette.background,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              DesignTokens.space4,
              DesignTokens.space3,
              DesignTokens.space2,
              DesignTokens.space1,
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(DesignTokens.space1),
                  decoration: BoxDecoration(
                    color: palette.brand.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                  ),
                  child: Icon(
                    Icons.person_search_rounded,
                    size: 16,
                    color: palette.brand,
                  ),
                ),
                const SizedBox(width: DesignTokens.space2),
                Flexible(
                  child: Text(
                    'Popular Accounts',
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: palette.textPrimary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () => context.push('/popular-accounts'),
                  style: TextButton.styleFrom(
                    foregroundColor: palette.brand,
                    minimumSize: const Size(64, 40),
                  ),
                  child: const Text('See all'),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 160,
            child: accountsAsync.when(
              loading: () => const _Skeleton(),
              error: (_, __) => _Error(
                onRetry: () => ref.invalidate(popularAccountsProvider),
              ),
              data: (fetched) {
                final accounts = _orderAccounts(fetched);
                if (accounts.isEmpty) return const _Error();
                return ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: DesignTokens.space4,
                    vertical: DesignTokens.space1,
                  ),
                  itemCount: accounts.length,
                  separatorBuilder: (_, __) =>
                      const SizedBox(width: DesignTokens.space3),
                  itemBuilder: (context, i) {
                    final account = accounts[i];
                    final isFollowing =
                        _isFollowing[account.uid] ??
                        followingUids.contains(account.uid);
                    final requested =
                        _requested.contains(account.uid) ||
                        sentRequests.contains(account.uid);
                    return _AccountCard(
                      account: account,
                      isFollowing: isFollowing,
                      requested: requested,
                      pending: _doneUids.contains(account.uid),
                      onToggle: () => requested
                          ? _cancel(account.uid)
                          : _toggle(account.uid, isFollowing),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.all(DesignTokens.space4),
      itemCount: 3,
      separatorBuilder: (_, __) => const SizedBox(width: DesignTokens.space3),
      itemBuilder: (context, i) => Container(
        width: 128,
        padding: const EdgeInsets.all(DesignTokens.space3),
        decoration: BoxDecoration(
          color: palette.skeleton.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
        ),
        child: const Column(
          children: [
            _ShimmerCircle(),
            SizedBox(height: DesignTokens.space2),
            _ShimmerBar(),
            SizedBox(height: DesignTokens.space1),
            _ShimmerBar(width: 60),
          ],
        ),
      ),
    );
  }
}

class _ShimmerCircle extends StatelessWidget {
  const _ShimmerCircle();

  @override
  Widget build(BuildContext context) => Container(
    width: 44,
    height: 44,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: context.palette.skeleton.withValues(alpha: 0.7),
    ),
  );
}

class _ShimmerBar extends StatelessWidget {
  const _ShimmerBar({this.width = 90});

  final double width;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: 10,
    decoration: BoxDecoration(
      color: context.palette.skeleton.withValues(alpha: 0.7),
      borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
    ),
  );
}

class _Error extends StatelessWidget {
  const _Error({this.onRetry});

  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Builder(
        builder: (context) {
          final palette = context.palette;
          return Text(
            onRetry == null
                ? 'No popular accounts to show yet.'
                : 'Popular accounts failed to load.',
            style: TextStyle(
              color: palette.textMuted,
              fontSize: DesignTokens.fontCaption,
            ),
          );
        },
      ),
    );
  }
}

class _AccountCard extends StatelessWidget {
  const _AccountCard({
    required this.account,
    required this.isFollowing,
    required this.pending,
    required this.onToggle,
    this.requested = false,
  });

  final PopularAccount account;
  final bool isFollowing;
  final bool pending;
  final bool requested;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return GestureDetector(
      onTap: () => context.push('/profile/${account.uid}'),
      child: Container(
        width: 128,
        padding: const EdgeInsets.all(DesignTokens.space3),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
          border: Border.all(color: palette.border),
        ),
        child: Column(
          children: [
            Stack(
              children: [
                AvatarWidget(
                  photoUrl: account.photoUrl,
                  name: account.displayName,
                  radius: 22,
                ),
                if (account.isVerified)
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Icon(
                      Icons.verified,
                      size: 14,
                      color: context.palette.brand,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              account.displayName.trim().isNotEmpty
                  ? account.displayName.trim()
                  : account.username,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: DesignTokens.fontCaption,
                fontWeight: FontWeight.w800,
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: pending ? null : onToggle,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 28),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  backgroundColor: (isFollowing || requested)
                      ? palette.subtle
                      : palette.brand,
                  foregroundColor: (isFollowing || requested)
                      ? palette.textPrimary
                      : palette.onBrand,
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(
                    fontSize: DesignTokens.fontCaption,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                child: Text(
                  requested
                      ? 'Requested'
                      : (isFollowing ? 'Following' : 'Follow'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
