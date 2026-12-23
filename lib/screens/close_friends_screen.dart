import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:postgram/core/widgets/avatar_widget.dart';
import 'package:postgram/features/close_friends/repositories/close_friends_repository.dart';
import 'package:postgram/features/followers/repositories/follow_repository.dart';
import 'package:postgram/shared/models/user_profile.dart';

/// Close Friends selection screen.
///
/// Fully live: the checked state comes from [myCloseFriendIdsProvider] (a live
/// `users/{uid}/closeFriends` stream) and the candidate pool merges the user's
/// following list with anyone already on the list, so a friend you unfollowed
/// still shows until you remove them. Tapping a row adds/removes immediately —
/// no separate "save" step — and the change syncs across devices on its own.
class CloseFriendsScreen extends ConsumerStatefulWidget {
  const CloseFriendsScreen({super.key});

  @override
  ConsumerState<CloseFriendsScreen> createState() => _CloseFriendsScreenState();
}

class _CloseFriendsScreenState extends ConsumerState<CloseFriendsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  final Set<String> _busy = {};

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _toggle(String friendUid) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in to manage Close Friends.')),
      );
      return;
    }
    final repo = ref.read(closeFriendsRepositoryProvider);
    final isSelected =
        ref.read(myCloseFriendIdsProvider).valueOrNull?.contains(friendUid) ??
        false;
    setState(() => _busy.add(friendUid));
    try {
      if (isSelected) {
        await repo.removeCloseFriend(uid: uid, friendId: friendUid);
      } else {
        await repo.addCloseFriend(uid: uid, friendId: friendUid);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not update close friends')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy.remove(friendUid));
    }
  }

  void _onSearch(String value) => setState(() => _query = value.trim());

  @override
  Widget build(BuildContext context) {
    const primaryViolet = Color(0xFF6425ED);
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';

    final selectedIds =
        ref.watch(myCloseFriendIdsProvider).valueOrNull ?? <String>{};
    final following =
        ref.watch(profileFollowingProvider(uid)).valueOrNull ?? const [];
    final closeFriends = ref.watch(myCloseFriendsProvider).valueOrNull ??
        const <UserProfile>[];
    final isLoading =
        ref.watch(myCloseFriendIdsProvider).isLoading ||
        ref.watch(profileFollowingProvider(uid)).isLoading;

    // Merge following + current close friends (dedup by uid) so already-added
    // friends who are no longer followed still appear (and can be removed).
    final merged = <String, UserProfile>{};
    for (final user in following) {
      merged[user.uid] = user;
    }
    for (final user in closeFriends) {
      merged.putIfAbsent(user.uid, () => user);
    }

    final lower = _query.toLowerCase();
    final candidates = merged.values.where((user) {
      if (lower.isEmpty) return true;
      return user.displayName.toLowerCase().contains(lower) ||
          user.username.toLowerCase().contains(lower);
    }).toList()
      // Selected first, then keep the existing following order.
      ..sort((a, b) {
        final aSel = selectedIds.contains(a.uid) ? 0 : 1;
        final bSel = selectedIds.contains(b.uid) ? 0 : 1;
        return aSel.compareTo(bSel);
      });

    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: primaryViolet,
            size: 20,
          ),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/profile'),
        ),
        title: AppBarTitleWithLogo(
          child: Text(
            'Close Friends',
            style: TextStyle(
              color: context.palette.textPrimary,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        actions: [
          if (selectedIds.isNotEmpty)
            TextButton(
              onPressed: () async {
                for (final id in selectedIds.toList()) {
                  await _toggle(id);
                }
              },
              child: const Text('Clear all'),
            ),
          IconButton(
            icon: const Icon(
              Icons.search_rounded,
              color: primaryViolet,
              size: 22,
            ),
            onPressed: () => context.push('/search'),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Banner Card
          Container(
            margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: context.palette.surface,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.02),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(
                    color: Color(0xFFECE6F8),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.people_alt_rounded,
                    color: primaryViolet,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Share exclusively with close friends.',
                        style: TextStyle(
                          color: context.palette.textPrimary,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Selected people will receive your Close Friends stories and posts.',
                        style: TextStyle(
                          color: context.palette.textSecondary,
                          fontSize: 13,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Search Field
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              height: 40,
              decoration: BoxDecoration(
                color: context.palette.surface,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: const Color(0xFFEBE6F5)),
              ),
              child: TextField(
                controller: _searchController,
                onChanged: _onSearch,
                style: TextStyle(
                  fontSize: 14,
                  color: context.palette.textPrimary,
                ),
                decoration: InputDecoration(
                  hintText: 'Search people',
                  hintStyle: TextStyle(
                    color: context.palette.textSecondary,
                    fontSize: 14,
                  ),
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    color: context.palette.textSecondary,
                    size: 20,
                  ),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            _onSearch('');
                          },
                        )
                      : null,
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Section Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              selectedIds.isEmpty
                  ? 'FRIENDS'
                  : 'FRIENDS · ${selectedIds.length} selected',
              style: TextStyle(
                color: context.palette.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
              ),
            ),
          ),
          const SizedBox(height: 4),

          // Friends List
          Expanded(
            child: isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: primaryViolet),
                  )
                : candidates.isEmpty
                    ? RefreshIndicator(
                        onRefresh: () async {
                          ref.invalidate(profileFollowingProvider(uid));
                          ref.invalidate(myCloseFriendIdsProvider);
                          ref.invalidate(myCloseFriendsProvider);
                        },
                        child: ListView(
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(32),
                              child: Column(
                                children: [
                                  const SizedBox(height: 24),
                                  Icon(
                                    Icons.people_outline_rounded,
                                    size: 52,
                                    color: context.palette.textSecondary,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    merged.isEmpty
                                        ? 'No following accounts yet'
                                        : 'No matching people',
                                    style: TextStyle(
                                      color: context.palette.textPrimary,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    merged.isEmpty
                                        ? 'Follow people first to add them to your Close Friends list.'
                                        : 'Try a different name or username.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: context.palette.textSecondary,
                                      fontSize: 13,
                                    ),
                                  ),
                                  if (merged.isEmpty) ...[
                                    const SizedBox(height: 16),
                                    FilledButton.icon(
                                      onPressed: () => context.push('/search'),
                                      icon: const Icon(Icons.search_rounded),
                                      label: const Text('Find people'),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: () async {
                          ref.invalidate(profileFollowingProvider(uid));
                          ref.invalidate(myCloseFriendIdsProvider);
                          ref.invalidate(myCloseFriendsProvider);
                        },
                        child: ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: candidates.length,
                          itemBuilder: (context, index) {
                            final user = candidates[index];
                            final isSelected = selectedIds.contains(user.uid);
                            final isBusy = _busy.contains(user.uid);
                            return GestureDetector(
                              onTap: isBusy ? null : () => _toggle(user.uid),
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: context.palette.surface,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  children: [
                                    AvatarWidget(
                                      photoUrl: user.photoUrl,
                                      name: user.displayNameOrUsername,
                                      radius: 22,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            user.displayNameOrUsername,
                                            style: TextStyle(
                                              color:
                                                  context.palette.textPrimary,
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          if (user.username.isNotEmpty)
                                            Text(
                                              '@${user.username}',
                                              style: TextStyle(
                                                color:
                                                    context.palette.textSecondary,
                                                fontSize: 12,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      width: 24,
                                      height: 24,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: isSelected
                                            ? primaryViolet
                                            : Colors.white,
                                        border: Border.all(
                                          color: isSelected
                                              ? primaryViolet
                                              : const Color(0xFFC9C4D8),
                                          width: 2,
                                        ),
                                      ),
                                      child: isBusy
                                          ? const Padding(
                                              padding: EdgeInsets.all(4),
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: Colors.white,
                                              ),
                                            )
                                          : isSelected
                                              ? const Icon(
                                                  Icons.check,
                                                  color: Colors.white,
                                                  size: 16,
                                                )
                                              : null,
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: context.palette.surface,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: SafeArea(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    const Icon(
                      Icons.people_outline_rounded,
                      color: primaryViolet,
                      size: 22,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        '${selectedIds.length} people selected',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: primaryViolet,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              ElevatedButton(
                onPressed: () =>
                    context.canPop() ? context.pop() : context.go('/profile'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryViolet,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                child: const Text(
                  'Done',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
