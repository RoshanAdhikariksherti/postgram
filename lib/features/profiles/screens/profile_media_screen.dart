import 'dart:async';

import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:postgram/shared/utils/share_utils.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/followers/repositories/follow_repository.dart';
import 'package:postgram/features/profiles/models/profile_media_model.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';
import 'package:postgram/features/profiles/widgets/profile_media_grid_item.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/reels/providers/reel_providers.dart';

/// ============================================================================
/// PROFILE MEDIA SCREEN
/// ============================================================================
///
/// Screen displaying a user's media posts in a grid layout
/// Matches the UI design from the provided screenshot
///
/// ============================================================================

class ProfileMediaScreen extends ConsumerStatefulWidget {
  final String uid;
  final String username;
  final String? displayName;
  final String? avatarUrl;
  final ProfileStats stats;

  const ProfileMediaScreen({
    super.key,
    required this.uid,
    required this.username,
    this.displayName,
    this.avatarUrl,
    required this.stats,
  });

  @override
  ConsumerState<ProfileMediaScreen> createState() => _ProfileMediaScreenState();
}

class _ProfileMediaScreenState extends ConsumerState<ProfileMediaScreen> {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final postsAsync = ref.watch(profilePostsProvider(widget.uid));
    final reelsAsync = ref.watch(userReelsProvider(widget.uid));
    final posts = postsAsync.valueOrNull;
    final reels = reelsAsync.valueOrNull;
    final loading =
        (posts == null && postsAsync.isLoading) ||
        (reels == null && reelsAsync.isLoading);
    final media = ref.watch(profileMediaProvider(widget.uid));

    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_rounded,
            color: context.palette.textPrimary,
            size: 24,
          ),
          onPressed: () => context.pop(),
        ),
        title: AppBarTitleWithLogo(
          child: Text(
            widget.displayName?.trim().isNotEmpty == true
                ? widget.displayName!.trim()
                : widget.username,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
              color: context.palette.textPrimary,
            ),
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(
              Icons.more_vert_rounded,
              color: context.palette.textPrimary,
              size: 24,
            ),
            onPressed: () => copyShareLink(context, '/profile/${widget.uid}'),
          ),
        ],
      ),
      body: loading
          ? Center(
              child: CircularProgressIndicator(color: context.palette.brand),
            )
          : posts == null && reels == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Could not load this profile’s media.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: context.palette.textSecondary,
                  ),
                ),
              ),
            )
          : SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildProfileStats(context, theme),
                  if (media.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 48),
                      child: Center(
                        child: Text(
                          'No photos, GIFs, videos or reels yet',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: context.palette.textMuted,
                          ),
                        ),
                      ),
                    )
                  else
                    _buildMediaGrid(context, theme, media),
                ],
              ),
            ),
    );
  }

  Widget _buildProfileStats(BuildContext context, ThemeData theme) {
    final stats = widget.stats;
    // Live source of truth (mirrors ProfileScreen): watch the actual
    // follower/following subcollections and the profile document's
    // increment-maintained postsCount, and derive the media count from the same
    // live media provider the grid uses. The [stats] passed at navigation time
    // are only a fallback while a stream is still loading, so the row never
    // goes blank and can never drift from the profile header.
    final liveFollowers =
        ref.watch(profileFollowersCountProvider(widget.uid)).valueOrNull ??
        stats.followersCount;
    final liveFollowing =
        ref.watch(profileFollowingCountProvider(widget.uid)).valueOrNull ??
        stats.followingCount;
    final livePosts =
        ref.watch(profileStreamProvider(widget.uid)).valueOrNull?.postsCount ??
        stats.postsCount;
    final liveMedia = ref.watch(profileMediaProvider(widget.uid)).length;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: DesignTokens.space4,
        vertical: DesignTokens.space3,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildStatItem(context, theme, livePosts, 'Posts'),
          _buildStatItem(context, theme, liveFollowers, 'Followers'),
          _buildStatItem(context, theme, liveFollowing, 'Following'),
          _buildStatItem(context, theme, liveMedia, 'Media'),
        ],
      ),
    );
  }

  Widget _buildStatItem(
    BuildContext context,
    ThemeData theme,
    int value,
    String label,
  ) {
    final formattedValue = value >= 1000
        ? value >= 1000000
              ? '${(value / 1000000).toStringAsFixed(1)}M'
              : '${(value / 1000).toStringAsFixed(1)}K'
        : value.toString();

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          formattedValue,
          style: theme.textTheme.bodyLarge?.copyWith(
            fontWeight: FontWeight.w800,
            color: context.palette.textPrimary,
            fontSize: 18,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: context.palette.textMuted,
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  Widget _buildMediaGrid(
    BuildContext context,
    ThemeData theme,
    List<ProfileMedia> mediaList,
  ) {
    return Padding(
      padding: const EdgeInsets.all(DesignTokens.space2),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          crossAxisSpacing: DesignTokens.space2,
          mainAxisSpacing: DesignTokens.space2,
          childAspectRatio: 1.0,
        ),
        itemCount: mediaList.length,
        itemBuilder: (context, index) {
          if (index >= mediaList.length - 6) {
            unawaited(
              ref.read(profilePostsProvider(widget.uid).notifier).loadMore(),
            );
            unawaited(
              ref.read(userReelsProvider(widget.uid).notifier).loadMore(),
            );
          }
          final media = mediaList[index];
          return ProfileMediaGridItem(
            media: media,
            showDuration: true,
            showItemCount: true,
            onTap: () => context.push(
              media.isReel
                  ? '/reels/${Uri.encodeComponent(media.postId)}'
                  : '/post/${Uri.encodeComponent(media.postId)}',
            ),
          );
        },
      ),
    );
  }
}
