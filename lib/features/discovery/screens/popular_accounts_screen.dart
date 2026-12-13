import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/design_system/colors.dart';
import 'package:postgram/core/design_system/components/postgram_nav_bar.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/discovery/models/user_suggestion_model.dart';
import 'package:postgram/features/discovery/providers/discovery_provider.dart';
import 'package:postgram/features/followers/providers/following_provider.dart';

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

  final List<String> _categories = ['All', 'Creators', 'Verified', 'New'];

  Future<void> _toggleFollow(
    UserSuggestionModel account,
    bool wasFollowing,
  ) async {
    if (_pending.contains(account.id)) return;
    setState(() {
      _pending.add(account.id);
      _followOverrides[account.id] = !wasFollowing;
    });
    try {
      final notifier = ref.read(followUserProvider.notifier);
      if (wasFollowing) {
        await notifier.unfollowUser(account.id);
      } else {
        await notifier.followUser(account.id);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _followOverrides[account.id] = wasFollowing;
      });
    } finally {
      if (mounted) setState(() => _pending.remove(account.id));
    }
  }

  List<UserSuggestionModel> _filterAccounts(List<UserSuggestionModel> raw) {
    final list = List<UserSuggestionModel>.from(raw)
      ..sort((a, b) => b.connectionCount.compareTo(a.connectionCount));
    final category = _categories[_selectedCategoryIndex];
    if (category == 'Verified') {
      return list.where((u) => u.isVerified).toList();
    }
    if (category == 'Creators') {
      return list.where((u) => (u.bio ?? '').trim().isNotEmpty).toList();
    }
    if (category == 'New') {
      return list..sort(
        (a, b) => (b.joinedAt ?? DateTime(2000)).compareTo(
          a.joinedAt ?? DateTime(2000),
        ),
      );
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    const primaryViolet = PostgramColors.primaryViolet;
    final suggestionsAsync = ref.watch(userSuggestionsProvider);
    final followingUids =
        ref.watch(followingUidsProvider).valueOrNull ?? const <String>{};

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
            onPressed: () => ref.invalidate(userSuggestionsProvider),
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
                    onTap: () => setState(() => _selectedCategoryIndex = index),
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
            child: suggestionsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Could not load popular accounts'),
                    const SizedBox(height: 8),
                    ElevatedButton(
                      onPressed: () => ref.invalidate(userSuggestionsProvider),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
              data: (accounts) {
                final filtered = _filterAccounts(accounts);
                if (filtered.isEmpty) {
                  return Center(
                    child: Text(
                      'No accounts found in this category.',
                      style: TextStyle(color: context.palette.textSecondary),
                    ),
                  );
                }
                return GridView.builder(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 220,
                    crossAxisSpacing: 14,
                    mainAxisSpacing: 14,
                    childAspectRatio: 0.75,
                  ),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final account = filtered[index];
                    final isFollowing =
                        _followOverrides[account.id] ??
                        followingUids.contains(account.id);
                    final isPending = _pending.contains(account.id);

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
                              child: CircleAvatar(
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
                            ),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.all(10),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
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
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      account.bio?.trim().isNotEmpty == true
                                          ? account.bio!
                                          : '${account.connectionCount} followers',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: context.palette.textSecondary,
                                        fontSize: 11.5,
                                      ),
                                    ),
                                    const Spacer(),
                                    SizedBox(
                                      width: double.infinity,
                                      child: ElevatedButton(
                                        onPressed: isPending
                                            ? null
                                            : () => _toggleFollow(
                                                account,
                                                isFollowing,
                                              ),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: isFollowing
                                              ? const Color(0xFFEDE9FE)
                                              : primaryViolet,
                                          foregroundColor: isFollowing
                                              ? primaryViolet
                                              : Colors.white,
                                          elevation: 0,
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 8,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                          ),
                                        ),
                                        child: Text(
                                          isFollowing ? 'Following' : 'Follow',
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
        ],
      ),
      bottomNavigationBar: PostgramNavBar(
        activeIndex: 1,
        onSelected: (index) {
          switch (index) {
            case 0:
              context.go('/home');
            case 1:
              context.go('/reels');
            case 2:
              context.go('/live');
            case 3:
              context.go('/messaging');
            case 4:
              context.go('/profile');
          }
        },
      ),
    );
  }
}
