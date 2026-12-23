import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:postgram/shared/utils/share_utils.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:postgram/core/design_system/typography.dart';
import 'package:postgram/core/widgets/avatar_widget.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/posts/repositories/reposts_repository.dart';
import 'package:postgram/shared/models/post_model.dart';
import 'package:postgram/core/theme/design_tokens.dart';

final _repostOriginalPostProvider =
    FutureProvider.autoDispose.family<PostModel?, String>((ref, postId) {
  if (postId.isEmpty) return Future.value(null);
  return ref.read(repostsRepositoryProvider).getOriginalPost(postId);
});

final _repostCountProvider = StreamProvider.autoDispose.family<int, String>((
  ref,
  postId,
) {
  if (postId.isEmpty) return Stream.value(0);
  return ref.read(repostsRepositoryProvider).getRepostCount(postId);
});

final _repostsListProvider =
    StreamProvider.autoDispose.family<List<RepostInfo>, String>((ref, postId) {
  if (postId.isEmpty) return Stream.value(const []);
  return ref.read(repostsRepositoryProvider).getRepostsForPost(postId);
});

final _quotePostsListProvider =
    StreamProvider.autoDispose.family<List<PostModel>, String>((ref, postId) {
  if (postId.isEmpty) return Stream.value(const []);
  return ref.read(repostsRepositoryProvider).getQuotePostsForPost(postId);
});

/// Screen for viewing reposts of a post
class RepostsScreen extends ConsumerStatefulWidget {
  final String postId;

  const RepostsScreen({super.key, this.postId = ''});

  @override
  ConsumerState<RepostsScreen> createState() => _RepostsScreenState();
}

class _RepostsScreenState extends ConsumerState<RepostsScreen> {
  // Tab index: 0 = Reposts, 1 = Quote Posts
  int _selectedTabIndex = 0;
  final Map<String, bool> _followOverrides = {};
  final Set<String> _followBusy = {};

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: context.palette.background,
      body: CustomScrollView(
        slivers: [
          // App Bar
          SliverAppBar(
            backgroundColor: context.palette.background,
            foregroundColor: isDark
                ? context.palette.card
                : context.palette.textPrimary,
            elevation: 0,
            floating: true,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_rounded, size: 24),
              onPressed: () => context.pop(),
            ),
            title: AppBarTitleWithLogo(
              child: Text(
                'Reposts & Quotes',
                style: PostgramTypography.heading2Style(
                  context,
                  color: isDark
                      ? context.palette.card
                      : context.palette.textPrimary,
                ),
              ),
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.share_outlined, size: 22),
                onPressed: widget.postId.isEmpty
                    ? null
                    : () => copyShareLink(context, '/post/${widget.postId}'),
              ),
            ],
          ),

          // Content
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(PostgramSpacing.screenMargin),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Tab Navigation
                  _buildTabNavigation(context),
                  const SizedBox(height: PostgramSpacing.space4),

                  // Original Post
                  _buildOriginalPost(context),
                  const SizedBox(height: PostgramSpacing.space6),

                  // Reposts Count
                  _buildRepostsCount(context),
                  const SizedBox(height: PostgramSpacing.space4),

                  // Reposts List
                  _buildRepostsList(context),

                  const SizedBox(height: PostgramSpacing.space16),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabNavigation(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: isDark ? context.palette.surface : context.palette.card,
        borderRadius: BorderRadius.circular(PostgramSpacing.space4),
        border: Border.all(color: context.palette.border, width: 1),
      ),
      child: Row(
        children: [
          // Reposts tab
          Expanded(
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _selectedTabIndex = 0;
                });
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: PostgramSpacing.space4,
                  vertical: PostgramSpacing.space2,
                ),
                decoration: BoxDecoration(
                  color: _selectedTabIndex == 0
                      ? context.palette.brand
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(PostgramSpacing.space3),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.repeat_rounded,
                      size: 18,
                      color: _selectedTabIndex == 0
                          ? context.palette.card
                          : (context.palette.textMuted),
                    ),
                    const SizedBox(width: PostgramSpacing.space1),
                    Flexible(
                      child: Text(
                        'Reposts',
                        overflow: TextOverflow.ellipsis,
                        style: PostgramTypography.labelStyle(
                        context,
                        color: _selectedTabIndex == 0
                            ? context.palette.card
                            : (context.palette.textMuted),
                       ),
                     ),
                    ),
                   ],
                 ),
               ),
             ),
           ),
           // Quote Posts tab
          Expanded(
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _selectedTabIndex = 1;
                });
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: PostgramSpacing.space4,
                  vertical: PostgramSpacing.space2,
                ),
                decoration: BoxDecoration(
                  color: _selectedTabIndex == 1
                      ? context.palette.brand
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(PostgramSpacing.space3),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.format_quote_rounded,
                      size: 18,
                      color: _selectedTabIndex == 1
                          ? context.palette.card
                          : (context.palette.textMuted),
                    ),
                    const SizedBox(width: PostgramSpacing.space1),
                    Flexible(
                      child: Text(
                        'Quote Posts',
                        overflow: TextOverflow.ellipsis,
                        style: PostgramTypography.labelStyle(
                          context,
                          color: _selectedTabIndex == 1
                              ? context.palette.card
                              : (context.palette.textMuted),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOriginalPost(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Consumer(
      builder: (context, ref, child) {
        final originalPostAsync = ref.watch(
          _repostOriginalPostProvider(widget.postId),
        );

        return originalPostAsync.when(
          loading: () => Container(
            padding: const EdgeInsets.all(PostgramSpacing.space4),
            decoration: BoxDecoration(
              color: isDark ? context.palette.surface : context.palette.card,
              borderRadius: BorderRadius.circular(PostgramSpacing.space4),
              border: Border.all(color: context.palette.border, width: 1),
            ),
            child: Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(
                  context.palette.brand,
                ),
              ),
            ),
          ),
          error: (error, stack) => Container(
            padding: const EdgeInsets.all(PostgramSpacing.space4),
            decoration: BoxDecoration(
              color: isDark ? context.palette.surface : context.palette.card,
              borderRadius: BorderRadius.circular(PostgramSpacing.space4),
              border: Border.all(color: context.palette.border, width: 1),
            ),
            child: Text(
              'Post not found',
              style: PostgramTypography.bodyStyle(
                context,
                color: context.palette.textMuted,
              ),
            ),
          ),
          data: (post) {
            if (post == null) {
              return Container(
                padding: const EdgeInsets.all(PostgramSpacing.space4),
                decoration: BoxDecoration(
                  color: isDark
                      ? context.palette.surface
                      : context.palette.card,
                  borderRadius: BorderRadius.circular(PostgramSpacing.space4),
                  border: Border.all(color: context.palette.border, width: 1),
                ),
                child: Text(
                  'Post not found',
                  style: PostgramTypography.bodyStyle(
                    context,
                    color: context.palette.textMuted,
                  ),
                ),
              );
            }

            return Container(
              padding: const EdgeInsets.all(PostgramSpacing.space4),
              decoration: BoxDecoration(
                color: isDark ? context.palette.surface : context.palette.card,
                borderRadius: BorderRadius.circular(PostgramSpacing.space4),
                border: Border.all(color: context.palette.border, width: 1),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Author info
                  Row(
                    children: [
                      AvatarWidget(
                        photoUrl: post.authorPhotoUrl,
                        name: post.authorDisplayName,
                        radius: 20,
                      ),
                      const SizedBox(width: PostgramSpacing.space3),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  post.displayNameOrUsername,
                                  style: PostgramTypography.heading4Style(
                                    context,
                                    color: isDark
                                        ? context.palette.card
                                        : context.palette.textPrimary,
                                  ),
                                ),
                                if (post.authorIsVerified)
                                  Padding(
                                    padding: EdgeInsets.only(
                                      left: PostgramSpacing.space1,
                                    ),
                                    child: Icon(
                                      Icons.verified_rounded,
                                      size: 14,
                                      color: context.palette.brand,
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      // Original Post badge
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: PostgramSpacing.space3,
                          vertical: PostgramSpacing.space1,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? context.palette.brand.withValues(alpha: 0.2)
                              : context.palette.brandSoft,
                          borderRadius: BorderRadius.circular(
                            PostgramSpacing.space3,
                          ),
                        ),
                        child: Text(
                          'Original Post',
                          style: PostgramTypography.labelSmallStyle(
                            context,
                            color: context.palette.brand,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.more_vert_rounded, size: 20),
                        onPressed: () =>
                            copyShareLink(context, '/post/${post.id}'),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                    ],
                  ),
                  const SizedBox(height: PostgramSpacing.space3),

                  // Post content
                  Text(
                    post.content,
                    style: PostgramTypography.bodyStyle(
                      context,
                      color: context.palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: PostgramSpacing.space3),

                  // Media
                  if (post.mediaUrls.isNotEmpty || post.videoUrl != null)
                    Container(
                      height: 180,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(
                          PostgramSpacing.space3,
                        ),
                        image: DecorationImage(
                          image: NetworkImage(
                            post.mediaUrls.isNotEmpty
                                ? post.mediaUrls.first
                                : post.videoUrl!,
                          ),
                          fit: BoxFit.cover,
                        ),
                      ),
                      child: Stack(
                        children: [
                          // Website overlay for reposted content
                          if (post.content.contains('TheFuture.com'))
                            Positioned(
                              bottom: PostgramSpacing.space3,
                              left: PostgramSpacing.space3,
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(
                                      PostgramSpacing.space1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(
                                        alpha: 0.7,
                                      ),
                                      borderRadius: BorderRadius.circular(
                                        PostgramSpacing.space2,
                                      ),
                                    ),
                                    child: Icon(
                                      Icons.language_rounded,
                                      size: 16,
                                      color: context.palette.card,
                                    ),
                                  ),
                                  const SizedBox(width: PostgramSpacing.space1),
                                  Text(
                                    'TheFuture.com',
                                    style: PostgramTypography.bodySmallStyle(
                                      context,
                                      color: context.palette.card,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                        ],
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildRepostsCount(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Consumer(
      builder: (context, ref, child) {
        if (_selectedTabIndex == 1) {
          final quoteCount =
              ref.watch(_quotePostsListProvider(widget.postId)).valueOrNull?.length ?? 0;
          return Text(
            '$quoteCount Quote Post${quoteCount == 1 ? '' : 's'}',
            style: PostgramTypography.heading2Style(
              context,
              color: isDark ? context.palette.card : context.palette.textPrimary,
            ),
          );
        }
        final repostCountAsync = ref.watch(
          _repostCountProvider(widget.postId),
        );

        return repostCountAsync.when(
          loading: () => const SizedBox.shrink(),
          error: (error, stack) => const SizedBox.shrink(),
          data: (count) {
            return Text(
              '${count.toString()} Repost${count == 1 ? '' : 's'}',
              style: PostgramTypography.heading2Style(
                context,
                color: isDark
                    ? context.palette.card
                    : context.palette.textPrimary,
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildRepostsList(BuildContext context) {
    return Consumer(
      builder: (context, ref, child) {
        if (_selectedTabIndex == 1) {
          final quotesAsync = ref.watch(_quotePostsListProvider(widget.postId));
          return quotesAsync.when(
            loading: () => Center(
              child: Padding(
                padding: EdgeInsets.all(PostgramSpacing.space8),
                child: CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(context.palette.brand),
                ),
              ),
            ),
            error: (_, __) => Center(
              child: Padding(
                padding: const EdgeInsets.all(PostgramSpacing.space8),
                child: Text(
                  'Error loading quote posts',
                  style: PostgramTypography.bodyStyle(
                    context,
                    color: context.palette.textMuted,
                  ),
                ),
              ),
            ),
            data: (quotes) {
              if (quotes.isEmpty) {
                return _buildEmptyState(context, isQuotes: true);
              }
              return Column(
                children: quotes.map((q) => _buildQuoteItem(context, q)).toList(),
              );
            },
          );
        }

        final repostsAsync = ref.watch(
          _repostsListProvider(widget.postId),
        );

        return repostsAsync.when(
          loading: () => Center(
            child: Padding(
              padding: EdgeInsets.all(PostgramSpacing.space8),
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(
                  context.palette.brand,
                ),
              ),
            ),
          ),
          error: (error, stack) => Center(
            child: Padding(
              padding: const EdgeInsets.all(PostgramSpacing.space8),
              child: Text(
                'Error loading reposts',
                style: PostgramTypography.bodyStyle(
                  context,
                  color: context.palette.textMuted,
                ),
              ),
            ),
          ),
          data: (reposts) {
            if (reposts.isEmpty) {
              return _buildEmptyState(context);
            }

            return Column(
              children: reposts
                  .map((repost) => _buildRepostItem(context, repost))
                  .toList(),
            );
          },
        );
      },
    );
  }

  Widget _buildRepostItem(BuildContext context, RepostInfo repost) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.only(bottom: PostgramSpacing.space2),
      padding: const EdgeInsets.all(PostgramSpacing.space3),
      decoration: BoxDecoration(
        color: isDark ? context.palette.surface : context.palette.card,
        borderRadius: BorderRadius.circular(PostgramSpacing.space3),
        border: Border.all(color: context.palette.border, width: 1),
      ),
      child: Row(
        children: [
          // User avatar
          AvatarWidget(
            photoUrl: repost.photoUrl,
            name: repost.displayName,
            radius: 20,
          ),
          const SizedBox(width: PostgramSpacing.space3),

          // User info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      repost.displayName,
                      style: PostgramTypography.heading4Style(
                        context,
                        color: isDark
                            ? context.palette.card
                            : context.palette.textPrimary,
                      ),
                    ),
                    if (repost.isVerified)
                      Padding(
                        padding: EdgeInsets.only(left: PostgramSpacing.space1),
                        child: Icon(
                          Icons.verified_rounded,
                          size: 14,
                          color: context.palette.brand,
                        ),
                      ),
                  ],
                ),
                Text(
                  '${repost.displayNameOrUsername} • ${_formatTimeAgo(repost.repostedAt)}',
                  style: PostgramTypography.bodySmallStyle(
                    context,
                    color: context.palette.textMuted,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: PostgramSpacing.space3),

          // Follow button
          _buildFollowButton(context, repost),

          // Chevron
          Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: context.palette.textMuted,
          ),
        ],
      ),
    );
  }

  String _formatTimeAgo(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inHours < 1) {
      return '${difference.inMinutes}m';
    } else if (difference.inDays < 1) {
      return '${difference.inHours}h';
    } else if (difference.inDays < 7) {
      return '${difference.inDays}d';
    } else if (difference.inDays < 30) {
      final weeks = (difference.inDays / 7).floor();
      return '${weeks}w';
    } else if (difference.inDays < 365) {
      final months = (difference.inDays / 30).floor();
      return '${months}mo';
    } else {
      final years = (difference.inDays / 365).floor();
      return '${years}y';
    }
  }

  Widget _buildFollowButton(BuildContext context, RepostInfo repost) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currentUser = ref.read(authRepositoryProvider).currentUser;

    // Don't show follow button for current user
    if (currentUser != null && currentUser.uid == repost.userId) {
      return const SizedBox.shrink();
    }

    final isFollowing = _followOverrides[repost.userId] ?? repost.isFollowing;
    final busy = _followBusy.contains(repost.userId);

    return GestureDetector(
      onTap: busy
          ? null
          : () async {
              setState(() {
                _followBusy.add(repost.userId);
                _followOverrides[repost.userId] = !isFollowing;
              });
              final repo = ref.read(repostsRepositoryProvider);
              final ok = isFollowing
                  ? await repo.unfollowUser(repost.userId)
                  : await repo.followUser(repost.userId);
              if (mounted) {
                setState(() {
                  _followBusy.remove(repost.userId);
                  if (!ok) _followOverrides[repost.userId] = isFollowing;
                });
              }
            },
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: PostgramSpacing.space4,
          vertical: PostgramSpacing.space2,
        ),
        decoration: BoxDecoration(
          color: isFollowing
              ? (isDark ? context.palette.elevated : context.palette.surface)
              : context.palette.brand,
          borderRadius: BorderRadius.circular(PostgramSpacing.space3),
          border: Border.all(
            color: isFollowing
                ? (context.palette.border)
                : context.palette.brand,
            width: 1,
          ),
        ),
        child: Text(
          isFollowing ? 'Following' : 'Follow',
          style: PostgramTypography.labelStyle(
            context,
            color: isFollowing
                ? (context.palette.textMuted)
                : context.palette.card,
          ),
        ),
      ),
    );
  }

  Widget _buildQuoteItem(BuildContext context, PostModel quote) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: () => context.push('/post/${quote.id}'),
      child: Container(
        margin: const EdgeInsets.only(bottom: PostgramSpacing.space2),
        padding: const EdgeInsets.all(PostgramSpacing.space3),
        decoration: BoxDecoration(
          color: isDark ? context.palette.surface : context.palette.card,
          borderRadius: BorderRadius.circular(PostgramSpacing.space3),
          border: Border.all(color: context.palette.border, width: 1),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AvatarWidget(
              photoUrl: quote.authorPhotoUrl,
              name: quote.displayNameOrUsername,
              radius: 18,
            ),
            const SizedBox(width: PostgramSpacing.space3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${quote.displayNameOrUsername} • ${_formatTimeAgo(quote.createdAt)}',
                    style: PostgramTypography.labelStyle(
                      context,
                      color: context.palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    quote.content,
                    style: PostgramTypography.bodyStyle(
                      context,
                      color: context.palette.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, {bool isQuotes = false}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(PostgramSpacing.space8),
      decoration: BoxDecoration(
        color: isDark ? context.palette.elevated : context.palette.surface,
        borderRadius: BorderRadius.circular(PostgramSpacing.space4),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.repeat_rounded,
            size: 48,
            color: context.palette.textMuted,
          ),
          const SizedBox(height: PostgramSpacing.space4),
          Text(
            isQuotes ? 'No quote posts yet' : 'No reposts yet',
            style: PostgramTypography.heading3Style(
              context,
              color: isDark
                  ? context.palette.card
                  : context.palette.textPrimary,
            ),
          ),
          const SizedBox(height: PostgramSpacing.space1),
          Text(
            isQuotes
                ? 'Be the first to quote this post'
                : 'Be the first to repost this',
            style: PostgramTypography.bodyStyle(
              context,
              color: context.palette.textMuted,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
