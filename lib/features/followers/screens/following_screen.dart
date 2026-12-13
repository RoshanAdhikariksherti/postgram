import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/design_system/borders.dart';
import 'package:postgram/core/design_system/spacing.dart';
import 'package:postgram/core/design_system/spacing.dart';

import 'package:postgram/core/design_system/typography.dart';
import 'package:postgram/core/design_system/components/buttons.dart';
import 'package:postgram/core/widgets/avatar_widget.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/feed/providers/feed_provider.dart';
import 'package:postgram/features/followers/controllers/following_controller.dart';
import 'package:postgram/features/followers/models/following_model.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/design_system/icons.dart';

/// ============================================================================
/// FOLLOWING SCREEN
/// ============================================================================
///
/// Screen that displays users that the current user is following.
/// Allows searching, filtering, and managing following relationships.
///
/// ============================================================================

class FollowingScreen extends ConsumerStatefulWidget {
  final String? uid; // User ID whose following list to show

  const FollowingScreen({super.key, this.uid});

  @override
  ConsumerState<FollowingScreen> createState() => _FollowingScreenState();
}

class _FollowingScreenState extends ConsumerState<FollowingScreen> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  String? _ownerUid;

  @override
  void initState() {
    super.initState();
    _ownerUid = widget.uid ?? ref.read(authRepositoryProvider).currentUser?.uid;
    final userUid = _ownerUid;
    if (userUid == null || userUid.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(followingControllerProvider.notifier).loadFollowing(userUid);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(followingControllerProvider);
    final controller = ref.read(followingControllerProvider.notifier);
    final viewerUid =
        ref.watch(authStateProvider).valueOrNull?.uid ??
        ref.watch(authRepositoryProvider).currentUser?.uid;
    if (viewerUid == null || viewerUid.isEmpty) {
      return Scaffold(
        appBar: AppBar(
          title: AppBarTitleWithLogo(child: const Text('Following')),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock_outline_rounded, size: 44),
                const SizedBox(height: 12),
                const Text('Sign in to view following accounts.'),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => context.go('/login'),
                  child: const Text('Sign in'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final ownerUid = widget.uid ?? _ownerUid ?? viewerUid;
    final hasOwnerData = state.followingList.currentUserUid == ownerUid;
    final canManage = viewerUid == ownerUid && hasOwnerData;

    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.card,
        foregroundColor: context.palette.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(PostgramIcons.back),
          onPressed: () => context.pop(),
        ),
        title: AppBarTitleWithLogo(
          child: Text(
            'Following',
            style: PostgramTypography.heading3Style(context).copyWith(
              fontWeight: PostgramTypography.weightBold,
              color: context.palette.textPrimary,
            ),
          ),
        ),
        actions: [
          if (canManage && state.followingList.users.isNotEmpty)
            TextButton(
              onPressed: controller.toggleMultiSelectMode,
              child: Text(state.isMultiSelectMode ? 'Done' : 'Select'),
            ),
          IconButton(
            icon: Icon(
              PostgramIcons.search,
              color: context.palette.textPrimary,
              size: PostgramIcons.md,
            ),
            onPressed: () => _searchFocus.requestFocus(),
          ),
        ],
      ),
      body: Column(
        children: [
          if (!hasOwnerData)
            const Expanded(child: Center(child: CircularProgressIndicator()))
          else ...[
            if (state.ownerProfile != null)
              _buildOwnerProfileHeader(context, state, controller),
            _buildSearchBar(context, state, controller),
            _buildFollowingList(context, state, controller, canManage),
          ],
        ],
      ),
      // Bottom action bar for multi-select
      bottomNavigationBar: canManage && state.isMultiSelectMode
          ? _buildMultiSelectBar(context, state, controller)
          : null,
    );
  }

  /// Build owner profile header
  Widget _buildOwnerProfileHeader(
    BuildContext context,
    FollowingState state,
    FollowingController controller,
  ) {
    final owner = state.ownerProfile!;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: PostgramSpacing.screenPaddingHorizontal,
        vertical: PostgramSpacing.space3,
      ),
      decoration: BoxDecoration(
        color: context.palette.card,
        border: Border(
          bottom: BorderSide(color: context.palette.border, width: 1.0),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Profile picture
          AvatarWidget(
            photoUrl: owner.photoUrl,
            name: owner.displayName,
            radius: PostgramSpacing.space12 / 2,
          ),
          const SizedBox(width: PostgramSpacing.space3),

          // User info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  owner.displayNameOrUsername,
                  style: PostgramTypography.heading4Style(context).copyWith(
                    fontWeight: PostgramTypography.weightBold,
                    color: context.palette.textPrimary,
                  ),
                ),
                const SizedBox(height: PostgramSpacing.space1),
                Row(
                  children: [
                    Text(
                      '${owner.followingCount} Following',
                      style: PostgramTypography.captionSmallStyle(context)
                          .copyWith(
                            color: context.palette.textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                    ),
                    const SizedBox(width: PostgramSpacing.space2),
                    Container(
                      width: 4,
                      height: 4,
                      decoration: BoxDecoration(
                        color: context.palette.textMuted,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: PostgramSpacing.space2),
                    Text(
                      '${owner.followersCount} Followers',
                      style: PostgramTypography.captionSmallStyle(context)
                          .copyWith(
                            color: context.palette.textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Build search bar
  Widget _buildSearchBar(
    BuildContext context,
    FollowingState state,
    FollowingController controller,
  ) {
    return Container(
      margin: const EdgeInsets.symmetric(
        horizontal: PostgramSpacing.screenPaddingHorizontal,
        vertical: PostgramSpacing.space3,
      ),
      child: TextField(
        controller: _searchController,
        focusNode: _searchFocus,
        onChanged: controller.search,
        decoration: InputDecoration(
          prefixIcon: Icon(
            PostgramIcons.search,
            color: context.palette.textMuted,
            size: PostgramIcons.md,
          ),
          hintText: 'Search accounts',
          hintStyle: PostgramTypography.bodyStyle(
            context,
          ).copyWith(color: context.palette.textMuted),
          filled: true,
          fillColor: context.palette.card,
          border: const OutlineInputBorder(
            borderRadius: PostgramBorders.cardRadius,
            borderSide: BorderSide.none,
          ),
          enabledBorder: const OutlineInputBorder(
            borderRadius: PostgramBorders.cardRadius,
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: PostgramBorders.cardRadius,
            borderSide: BorderSide(color: context.palette.brand, width: 2.0),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: PostgramSpacing.space4,
            vertical: PostgramSpacing.space3,
          ),
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  icon: Icon(
                    Icons.close_rounded,
                    color: context.palette.textMuted,
                    size: PostgramIcons.sm,
                  ),
                  onPressed: () {
                    _searchController.clear();
                    controller.search('');
                  },
                )
              : null,
        ),
        style: PostgramTypography.bodyStyle(context),
        keyboardType: TextInputType.text,
        textInputAction: TextInputAction.search,
        onSubmitted: (value) => controller.search(value),
      ),
    );
  }

  /// Build following list
  Widget _buildFollowingList(
    BuildContext context,
    FollowingState state,
    FollowingController controller,
    bool canManage,
  ) {
    if (state.followingList.isLoading && state.followingList.users.isEmpty) {
      return Expanded(
        child: Center(
          child: CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(context.palette.brand),
          ),
        ),
      );
    }

    if (state.followingList.isEmpty && !state.followingList.isLoading) {
      if (state.followingList.error != null) {
        return Expanded(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.cloud_off_outlined, size: 42),
                  const SizedBox(height: 12),
                  const Text('Could not load this following list.'),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: () {
                      final uid =
                          state.followingList.currentUserUid ?? _ownerUid;
                      if (uid != null && uid.isNotEmpty) {
                        controller.loadFollowing(uid);
                      }
                    },
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Try again'),
                  ),
                ],
              ),
            ),
          ),
        );
      }
      return Expanded(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.people_alt_outlined,
                size: PostgramSpacing.space12,
                color: context.palette.textMuted,
              ),
              const SizedBox(height: PostgramSpacing.space3),
              Text(
                'Not following anyone yet',
                style: PostgramTypography.heading4Style(
                  context,
                ).copyWith(color: context.palette.textSecondary),
              ),
              const SizedBox(height: PostgramSpacing.space2),
              Text(
                'Find users to follow and they will appear here',
                style: PostgramTypography.bodySmallStyle(
                  context,
                ).copyWith(color: context.palette.textMuted),
              ),
            ],
          ),
        ),
      );
    }

    if (state.filteredUsers.isEmpty && state.followingList.users.isNotEmpty) {
      return Expanded(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.search_off_rounded, size: 40),
              const SizedBox(height: 10),
              const Text('No accounts match this search or filter.'),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () {
                  _searchController.clear();
                  controller.search('');
                  controller.setFilter(FollowingFilter.all);
                },
                child: const Text('Clear search and filters'),
              ),
              if (state.followingList.hasMore)
                TextButton.icon(
                  onPressed: controller.loadMoreFollowing,
                  icon: const Icon(Icons.expand_more_rounded),
                  label: const Text('Load more accounts'),
                ),
            ],
          ),
        ),
      );
    }

    return Expanded(
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(
          horizontal: PostgramSpacing.screenPaddingHorizontal,
        ),
        itemCount:
            state.filteredUsers.length + (state.followingList.hasMore ? 1 : 0),
        separatorBuilder: (context, index) =>
            const SizedBox(height: PostgramSpacing.space2),
        itemBuilder: (context, index) {
          if (index == state.filteredUsers.length) {
            if (state.followingList.isLoadingMore) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: CircularProgressIndicator(),
                ),
              );
            }
            return Center(
              child: TextButton.icon(
                onPressed: controller.loadMoreFollowing,
                icon: Icon(
                  state.followingList.error == null
                      ? Icons.expand_more_rounded
                      : Icons.refresh_rounded,
                ),
                label: Text(
                  state.followingList.error == null
                      ? 'Load more accounts'
                      : 'Retry loading accounts',
                ),
              ),
            );
          }

          final user = state.filteredUsers[index];
          return _buildFollowingUserItem(
            context,
            user,
            state,
            controller,
            canManage,
          );
        },
      ),
    );
  }

  /// Build following user item
  Widget _buildFollowingUserItem(
    BuildContext context,
    FollowingUser user,
    FollowingState state,
    FollowingController controller,
    bool canManage,
  ) {
    final isSelected =
        state.isMultiSelectMode && state.selectedUids.contains(user.user.uid);

    return Container(
      padding: const EdgeInsets.all(PostgramSpacing.space3),
      decoration: BoxDecoration(
        color: context.palette.card,
        borderRadius: PostgramBorders.cardRadius,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Multi-select checkbox
          if (canManage && state.isMultiSelectMode)
            Padding(
              padding: const EdgeInsets.only(right: PostgramSpacing.space2),
              child: Checkbox(
                value: isSelected,
                onChanged: (value) => controller.toggleSelection(user.user.uid),
                activeColor: context.palette.brand,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(4),
                ),
                side: BorderSide(color: context.palette.border, width: 1.5),
              ),
            ),

          // Profile picture
          AvatarWidget(
            photoUrl: user.photoUrl,
            name: user.displayName,
            radius: PostgramSpacing.space10 / 2,
          ),
          const SizedBox(width: PostgramSpacing.space3),

          // User info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      user.displayName,
                      style: PostgramTypography.labelStyle(context).copyWith(
                        fontWeight: PostgramTypography.weightSemiBold,
                        color: context.palette.textPrimary,
                      ),
                    ),
                    if (user.isVerified)
                      Icon(
                        Icons.verified_rounded,
                        color: context.palette.info,
                        size: PostgramIcons.sm,
                      ),
                  ],
                ),
                if (user.mutualFollowers > 0)
                  Text(
                    user.mutualFollowersText,
                    style: PostgramTypography.captionSmallStyle(
                      context,
                    ).copyWith(color: context.palette.textMuted),
                  ),
              ],
            ),
          ),

          // Follow button
          if (canManage)
            PostgramButton(
              text: user.isFollowing ? 'Following' : 'Follow',
              onPressed: () {
                if (user.isFollowing) {
                  _showUnfollowDialog(context, user, controller);
                } else {
                  controller.followUser(user.user.uid);
                }
              },
              variant: user.isFollowing && !isSelected
                  ? PostgramButtonVariant.outlined
                  : PostgramButtonVariant.primary,
              size: PostgramButtonSize.small,
              backgroundColor: user.isFollowing && !isSelected
                  ? context.palette.card
                  : context.palette.brand,
              foregroundColor: user.isFollowing && !isSelected
                  ? context.palette.textPrimary
                  : Colors.white,
              borderColor: user.isFollowing && !isSelected
                  ? context.palette.border
                  : context.palette.brand,
              padding: const EdgeInsets.symmetric(
                horizontal: PostgramSpacing.space3,
                vertical: PostgramSpacing.space1,
              ),
            ),

          if (canManage) const SizedBox(width: PostgramSpacing.space2),

          // More options
          if (canManage)
            IconButton(
              icon: Icon(
                Icons.more_vert_rounded,
                color: context.palette.textMuted,
                size: PostgramIcons.sm,
              ),
              onPressed: () =>
                  _showUserOptionsDialog(context, user, controller),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(
                minWidth: PostgramSpacing.space8,
                minHeight: PostgramSpacing.space8,
              ),
            ),
        ],
      ),
    );
  }

  /// Build multi-select action bar
  Widget _buildMultiSelectBar(
    BuildContext context,
    FollowingState state,
    FollowingController controller,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: PostgramSpacing.screenPaddingHorizontal,
        vertical: PostgramSpacing.space2,
      ),
      decoration: BoxDecoration(
        color: context.palette.card,
        border: Border(
          top: BorderSide(color: context.palette.border, width: 1.0),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: Icon(
                    state.allSelected
                        ? Icons.check_box_rounded
                        : Icons.check_box_outline_blank_rounded,
                    color: context.palette.brand,
                  ),
                  onPressed: state.allSelected
                      ? controller.deselectAll
                      : controller.selectAll,
                ),
                const SizedBox(width: PostgramSpacing.space2),
                Text(
                  '${state.selectedUsers.length} selected',
                  style: PostgramTypography.labelStyle(context).copyWith(
                    color: context.palette.textPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            PostgramButton(
              text: 'Unfollow',
              onPressed: state.selectedUsers.isNotEmpty
                  ? () =>
                        _showUnfollowMultipleDialog(context, state, controller)
                  : null,
              variant: PostgramButtonVariant.text,
              foregroundColor: context.palette.negative,
              padding: const EdgeInsets.symmetric(
                horizontal: PostgramSpacing.space4,
                vertical: PostgramSpacing.space2,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Show unfollow dialog
  void _showUnfollowDialog(
    BuildContext context,
    FollowingUser user,
    FollowingController controller,
  ) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        margin: const EdgeInsets.all(PostgramSpacing.space4),
        decoration: BoxDecoration(
          color: context.palette.card,
          borderRadius: PostgramBorders.cardRadius,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: PostgramSpacing.space4),
            Container(
              width: PostgramSpacing.space8,
              height: 4,
              decoration: BoxDecoration(
                color: context.palette.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: PostgramSpacing.space4),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: PostgramSpacing.screenPaddingHorizontal,
              ),
              child: Column(
                children: [
                  Text(
                    'Unfollow ${user.displayName}?',
                    style: PostgramTypography.heading3Style(context).copyWith(
                      fontWeight: FontWeight.bold,
                      color: context.palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: PostgramSpacing.space2),
                  Text(
                    'This removes the following connection. You can follow them again later.',
                    style: PostgramTypography.bodySmallStyle(
                      context,
                    ).copyWith(color: context.palette.textSecondary),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: PostgramSpacing.space4),
                  Row(
                    children: [
                      Expanded(
                        child: PostgramButton(
                          text: 'Cancel',
                          onPressed: () => Navigator.pop(context),
                          variant: PostgramButtonVariant.outlined,
                          foregroundColor: context.palette.textPrimary,
                          borderColor: context.palette.border,
                          fullWidth: true,
                        ),
                      ),
                      const SizedBox(width: PostgramSpacing.space3),
                      Expanded(
                        child: PostgramButton(
                          text: 'Unfollow',
                          onPressed: () {
                            controller.unfollowUser(user.user.uid);
                            Navigator.pop(context);
                          },
                          variant: PostgramButtonVariant.primary,
                          backgroundColor: context.palette.negative,
                          fullWidth: true,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: PostgramSpacing.space4),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Show unfollow multiple dialog
  void _showUnfollowMultipleDialog(
    BuildContext context,
    FollowingState state,
    FollowingController controller,
  ) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        margin: const EdgeInsets.all(PostgramSpacing.space4),
        decoration: BoxDecoration(
          color: context.palette.card,
          borderRadius: PostgramBorders.cardRadius,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: PostgramSpacing.space4),
            Container(
              width: PostgramSpacing.space8,
              height: 4,
              decoration: BoxDecoration(
                color: context.palette.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: PostgramSpacing.space4),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: PostgramSpacing.screenPaddingHorizontal,
              ),
              child: Column(
                children: [
                  Text(
                    'Unfollow ${state.selectedUsers.length} people?',
                    style: PostgramTypography.heading3Style(context).copyWith(
                      fontWeight: FontWeight.bold,
                      color: context.palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: PostgramSpacing.space2),
                  Text(
                    'These accounts will be removed from your following list. You can follow them again later.',
                    style: PostgramTypography.bodySmallStyle(
                      context,
                    ).copyWith(color: context.palette.textSecondary),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: PostgramSpacing.space4),
                  Row(
                    children: [
                      Expanded(
                        child: PostgramButton(
                          text: 'Cancel',
                          onPressed: () => Navigator.pop(context),
                          variant: PostgramButtonVariant.outlined,
                          foregroundColor: context.palette.textPrimary,
                          borderColor: context.palette.border,
                          fullWidth: true,
                        ),
                      ),
                      const SizedBox(width: PostgramSpacing.space3),
                      Expanded(
                        child: PostgramButton(
                          text: 'Unfollow',
                          onPressed: () {
                            controller.removeSelected();
                            Navigator.pop(context);
                          },
                          variant: PostgramButtonVariant.primary,
                          backgroundColor: context.palette.negative,
                          fullWidth: true,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: PostgramSpacing.space4),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _togglePostMute(
    BuildContext context,
    FollowingUser user,
    FollowingController controller,
  ) async {
    try {
      final muted = await controller.togglePostsMuted(user.user.uid);
      ref.invalidate(forYouPostsProvider);
      ref.invalidate(latestPostsProvider);
      ref.invalidate(followingPostsProvider);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            muted
                ? 'Posts from ${user.displayUsername} are muted in your feed.'
                : 'Posts from ${user.displayUsername} are unmuted.',
          ),
        ),
      );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not update the feed mute setting.'),
        ),
      );
    }
  }

  Future<void> _toggleNotificationMute(
    BuildContext context,
    FollowingUser user,
    FollowingController controller,
  ) async {
    try {
      final muted = await controller.toggleNotificationsMuted(user.user.uid);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            muted
                ? 'Notifications from ${user.displayUsername} are muted.'
                : 'Notifications from ${user.displayUsername} are unmuted.',
          ),
        ),
      );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not update the notification setting.'),
        ),
      );
    }
  }

  /// Show user options dialog
  void _showUserOptionsDialog(
    BuildContext pageContext,
    FollowingUser user,
    FollowingController controller,
  ) {
    showModalBottomSheet(
      context: pageContext,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) => Container(
        margin: const EdgeInsets.all(PostgramSpacing.space4),
        decoration: BoxDecoration(
          color: context.palette.card,
          borderRadius: PostgramBorders.cardRadius,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: PostgramSpacing.space4),
            Container(
              width: PostgramSpacing.space8,
              height: 4,
              decoration: BoxDecoration(
                color: context.palette.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: PostgramSpacing.space3),
            ListTile(
              leading: Icon(
                Icons.volume_off_rounded,
                color: context.palette.textSecondary,
              ),
              title: const Text('Toggle feed mute'),
              subtitle: const Text(
                'Mute or unmute their posts without unfollowing',
              ),
              onTap: () {
                Navigator.pop(sheetContext);
                _togglePostMute(pageContext, user, controller);
              },
            ),
            ListTile(
              leading: Icon(
                Icons.notifications_off_rounded,
                color: context.palette.textSecondary,
              ),
              title: const Text('Toggle social notifications'),
              subtitle: const Text(
                'Mute or unmute social activity from this account',
              ),
              onTap: () {
                Navigator.pop(sheetContext);
                _toggleNotificationMute(pageContext, user, controller);
              },
            ),
            ListTile(
              leading: Icon(
                Icons.person_remove_rounded,
                color: context.palette.negative,
              ),
              title: Text(
                'Unfollow',
                style: TextStyle(color: context.palette.negative),
              ),
              onTap: () {
                Navigator.pop(sheetContext);
                _showUnfollowDialog(pageContext, user, controller);
              },
            ),
            const SizedBox(height: PostgramSpacing.space2),
          ],
        ),
      ),
    );
  }
}
