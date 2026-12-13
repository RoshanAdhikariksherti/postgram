import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/design_system/components/postgram_nav_bar.dart';
import 'package:postgram/features/followers/repositories/follow_repository.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';
import 'package:postgram/shared/utils/share_utils.dart';

import '../models/blocked_user_model.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/design_system/postgram_spacing.dart';

/// ============================================================================
/// BLOCKED PROFILE SCREEN
/// ============================================================================
///
/// Screen for viewing a blocked user profile.
/// Shows user info, block status, and unblock options.
///
/// ============================================================================

class BlockedProfileScreen extends ConsumerWidget {
  final String? userId;
  final BlockedUserModel? blockedUser;
  final VoidCallback? onUnblock;
  final VoidCallback? onViewDetails;
  final VoidCallback? onLearnMore;

  const BlockedProfileScreen({
    super.key,
    this.userId,
    this.blockedUser,
    this.onUnblock,
    this.onViewDetails,
    this.onLearnMore,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final model = this.blockedUser;
    if (model == null) {
      return FutureBuilder<BlockedUserModel?>(
        future: _loadBlockedUser(userId),
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          if (snapshot.hasError) {
            return _statusPage(
              context,
              'Could not load this blocked profile. Check your connection and retry.',
              onRetry: () => _reload(context),
            );
          }
          final user = snapshot.data;
          if (user == null) {
            return _statusPage(
              context,
              'This account is no longer on your blocked list.',
            );
          }
          final currentUid = FirebaseAuth.instance.currentUser?.uid;
          return BlockedProfileScreen(
            blockedUser: user,
            onUnblock: currentUid == null
                ? null
                : () async {
                    await ref
                        .read(followRepositoryProvider)
                        .unblockUser(
                          currentUid: currentUid,
                          targetUid: user.id,
                        );
                    if (context.mounted) Navigator.of(context).pop();
                  },
            onViewDetails: () => showInfoSheet(
              context,
              title: 'Block details',
              message:
                  'You blocked ${user.displayNameOrUsername} on ${user.blockedAt.toLocal()}. Unblocking restores access according to your privacy settings.',
            ),
            onLearnMore: () => showInfoSheet(
              context,
              title: 'About blocking',
              message:
                  'Blocked accounts cannot interact with your profile. You can unblock them from your blocked accounts list at any time.',
            ),
          );
        },
      );
    }
    final blockedUser = model;

    final theme = Theme.of(context);
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.background,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_rounded,
            color: theme.colorScheme.onSurface,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: AppBarTitleWithLogo(
          child: Text(
            'Postgram',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.onSurface,
            ),
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(
              Icons.more_vert_rounded,
              color: theme.colorScheme.onSurface,
            ),
            onPressed: () => showInfoSheet(
              context,
              title: 'Blocked accounts',
              message:
                  'Blocked people cannot message you, see your profile or find you in search. Unblock any account to restore access.',
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // Cover photo
            if (blockedUser.coverPhoto != null)
              Container(
                width: double.infinity,
                height: size.width * 0.4,
                decoration: BoxDecoration(
                  image: DecorationImage(
                    image: NetworkImage(blockedUser.coverPhoto!),
                    fit: BoxFit.cover,
                  ),
                ),
                child: Stack(
                  alignment: Alignment.bottomCenter,
                  children: [
                    // Gradient overlay
                    Container(
                      height: 80,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            context.palette.background,
                          ],
                        ),
                      ),
                    ),

                    // Profile picture
                    Positioned(
                      bottom: 20,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: context.palette.background,
                          shape: BoxShape.circle,
                        ),
                        child: CircleAvatar(
                          radius: 40,
                          backgroundImage: blockedUser.avatar != null
                              ? NetworkImage(blockedUser.avatar!)
                              : null,
                          child: blockedUser.avatar == null
                              ? Text(
                                  blockedUser.displayName.isNotEmpty
                                      ? blockedUser.displayName[0].toUpperCase()
                                      : 'D',
                                  style: theme.textTheme.headlineSmall
                                      ?.copyWith(
                                        color: theme.colorScheme.onSurface,
                                      ),
                                )
                              : null,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // Profile info
            Padding(
              padding: const EdgeInsets.all(PostgramSpacing.medium),
              child: Column(
                children: [
                  // Username and handle
                  Text(
                    blockedUser.displayName,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    blockedUser.formattedUsername,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                  const SizedBox(height: PostgramSpacing.xLarge),

                  // Stats
                  Row(
                    children: [
                      _buildStatItem(
                        context,
                        blockedUser.formattedPostCount,
                        'Posts',
                      ),
                      const SizedBox(width: PostgramSpacing.xLarge),
                      _buildStatItem(
                        context,
                        blockedUser.formattedFollowerCount,
                        'Followers',
                      ),
                      const SizedBox(width: PostgramSpacing.xLarge),
                      _buildStatItem(
                        context,
                        blockedUser.formattedFollowingCount,
                        'Following',
                      ),
                    ],
                  ),
                  const SizedBox(height: PostgramSpacing.xLarge),
                ],
              ),
            ),

            // Blocked status
            Container(
              margin: const EdgeInsets.symmetric(
                horizontal: PostgramSpacing.medium,
              ),
              decoration: BoxDecoration(
                color: context.palette.card,
                borderRadius: BorderRadius.circular(PostgramSpacing.medium),
                border: Border.all(color: theme.dividerColor),
              ),
              child: Padding(
                padding: const EdgeInsets.all(PostgramSpacing.medium),
                child: Column(
                  children: [
                    // Lock icon
                    Container(
                      padding: const EdgeInsets.all(PostgramSpacing.small),
                      decoration: BoxDecoration(
                        color: context.palette.brand.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.lock_rounded,
                        color: context.palette.brand,
                        size: 24,
                      ),
                    ),
                    const SizedBox(height: PostgramSpacing.medium),

                    // Title
                    Text(
                      'You blocked this account',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.onSurface,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    SizedBox(height: PostgramSpacing.small),

                    // Description
                    Text(
                      'This account cannot interact with you, view your posts, or message you on Postgram.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: PostgramSpacing.xLarge),

                    // Unblock button
                    Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: context.palette.brand,
                        borderRadius: BorderRadius.circular(
                          PostgramSpacing.xLarge,
                        ),
                      ),
                      child: TextButton.icon(
                        onPressed: onUnblock,
                        icon: const Icon(
                          Icons.lock_open_rounded,
                          color: Colors.white,
                        ),
                        label: Text(
                          'Unblock',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: PostgramSpacing.medium),

                    // Divider
                    Divider(color: theme.dividerColor, height: 1),
                    const SizedBox(height: PostgramSpacing.medium),

                    // View block details
                    Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: context.palette.card,
                        borderRadius: BorderRadius.circular(
                          PostgramSpacing.xLarge,
                        ),
                      ),
                      child: TextButton.icon(
                        onPressed: onViewDetails,
                        icon: Icon(
                          Icons.info_outline_rounded,
                          color: theme.colorScheme.onSurface,
                        ),
                        label: Text(
                          'View block details',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurface,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: PostgramSpacing.medium),

            // Restricted notice
            Container(
              margin: const EdgeInsets.symmetric(
                horizontal: PostgramSpacing.medium,
              ),
              decoration: BoxDecoration(
                color: context.palette.card,
                borderRadius: BorderRadius.circular(PostgramSpacing.medium),
                border: Border.all(color: theme.dividerColor),
              ),
              child: Padding(
                padding: const EdgeInsets.all(PostgramSpacing.medium),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Lock icon
                    Container(
                      padding: EdgeInsets.all(PostgramSpacing.small),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.05),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.lock_outline_rounded,
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: PostgramSpacing.small),

                    // Content
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'This account is restricted',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Posts, reels, and other content from this account are hidden while blocked.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurface.withValues(
                                alpha: 0.7,
                              ),
                            ),
                          ),
                          const SizedBox(height: PostgramSpacing.small),

                          // Learn more button
                          TextButton(
                            onPressed: onLearnMore,
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: Text.rich(
                              TextSpan(
                                text: 'Learn more',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: context.palette.brand,
                                  fontWeight: FontWeight.bold,
                                ),
                                children: [
                                  TextSpan(
                                    text: ' >',
                                    style: TextStyle(
                                      color: context.palette.brand,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: PostgramSpacing.medium),
          ],
        ),
      ),
      bottomNavigationBar: const PostgramNavHost(activeIndex: 4),
    );
  }

  Future<BlockedUserModel?> _loadBlockedUser(String? targetUid) async {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    if (targetUid == null || targetUid.isEmpty || currentUid == null) {
      throw StateError('Sign in to view blocked accounts.');
    }
    final block = await FirebaseFirestore.instance
        .collection('users')
        .doc(currentUid)
        .collection('blocks')
        .doc(targetUid)
        .get();
    if (!block.exists) return null;
    final profile = await ProfileRepository().getUserProfile(targetUid);
    if (profile == null) return null;
    final rawDate = block.data()?['blockedAt'];
    final blockedAt = rawDate is Timestamp
        ? rawDate.toDate()
        : DateTime.tryParse(rawDate?.toString() ?? '') ?? DateTime.now();
    return BlockedUserModel(
      id: profile.uid,
      username: profile.username,
      displayName: profile.displayName,
      avatar: profile.photoUrl,
      coverPhoto: profile.coverUrl,
      postCount: profile.postsCount,
      followerCount: profile.followersCount,
      followingCount: profile.followingCount,
      blockedAt: blockedAt,
    );
  }

  Widget _statusPage(
    BuildContext context,
    String message, {
    VoidCallback? onRetry,
  }) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: AppBarTitleWithLogo(child: const Text('Blocked profile')),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.block_rounded, size: 42, color: context.palette.brand),
              const SizedBox(height: 12),
              Text(
                message,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
              if (onRetry != null)
                TextButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Retry'),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _reload(BuildContext context) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => BlockedProfileScreen(userId: userId),
      ),
    );
  }

  Widget _buildStatItem(BuildContext context, String count, String label) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Text(
          count,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: theme.colorScheme.onSurface,
          ),
        ),
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
      ],
    );
  }
}
