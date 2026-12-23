import 'package:flutter/material.dart';
import 'package:postgram/core/effects/animated_story_ring.dart';
import 'package:postgram/core/effects/press_scale.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/avatar_widget.dart';
import 'package:postgram/features/stories/models/story_group.dart';
import 'package:postgram/shared/models/story_model.dart';

/// Reusable horizontal rail for the signed-in author and active story groups.
class StoryRail extends StatelessWidget {
  const StoryRail({
    super.key,
    required this.stories,
    required this.currentUserId,
    required this.currentUserName,
    required this.onOpenStory,
    required this.onCreateStory,
    this.onTapYourStory,
    this.currentUserPhotoUrl,
    this.isLoading = false,
    this.hasError = false,
    this.onRetry,
  });

  final List<StoryModel> stories;
  final String? currentUserId;
  final String currentUserName;
  final String? currentUserPhotoUrl;
  final ValueChanged<StoryModel> onOpenStory;
  final VoidCallback onCreateStory;
  final VoidCallback? onTapYourStory;
  final bool isLoading;
  final bool hasError;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final groups = orderStoryGroups(
      groupStoriesByAuthor(stories),
      currentUserId,
    );
    final ownGroup = groups
        .where((group) => group.authorUid == currentUserId)
        .firstOrNull;
    final otherGroups = groups
        .where((group) => group.authorUid != currentUserId)
        .toList(growable: false);

    final items = <Widget>[
      _StoryRingItem(
        label: 'Your story',
        photoUrl: ownGroup?.latest.authorPhotoUrl ?? currentUserPhotoUrl,
        name: ownGroup?.latest.authorDisplayName ?? currentUserName,
        hasActiveStory: ownGroup != null,
        hasUnviewedStory: true,
        isCreateAction: onTapYourStory != null,
        onTap:
            onTapYourStory ??
            (ownGroup == null
                ? onCreateStory
                : () => onOpenStory(ownGroup.latest)),
      ),
    ];

    if (isLoading) {
      items.addAll(List.generate(4, (_) => const _StoryRingSkeleton()));
    } else if (hasError) {
      items.add(
        _RailStatus(
          icon: Icons.cloud_off_outlined,
          message: 'Stories unavailable',
          onRetry: onRetry,
        ),
      );
    } else if (otherGroups.isEmpty) {
      items.add(
        const _RailStatus(
          icon: Icons.auto_awesome_outlined,
          message: 'No active stories yet',
        ),
      );
    } else {
      items.addAll(
        otherGroups.map(
          (group) => _StoryRingItem(
            label: group.latest.displayNameOrUsername,
            photoUrl: group.latest.authorPhotoUrl,
            name: group.latest.authorDisplayName,
            hasActiveStory: true,
            hasUnviewedStory: group.hasUnviewedStories(currentUserId),
            isCreateAction: false,
            isCloseFriends: group.hasCloseFriendsStory,
            onTap: () => onOpenStory(group.latest),
          ),
        ),
      );
    }

    return SizedBox(
      height: 112,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: DesignTokens.space4),
        itemCount: items.length,
        separatorBuilder: (context, index) =>
            const SizedBox(width: DesignTokens.space3),
        itemBuilder: (_, index) => items[index],
      ),
    );
  }
}

class _StoryRingItem extends StatelessWidget {
  const _StoryRingItem({
    required this.label,
    required this.photoUrl,
    required this.name,
    required this.hasActiveStory,
    required this.hasUnviewedStory,
    required this.onTap,
    this.isCreateAction = false,
    this.isCloseFriends = false,
  });

  final String label;
  final String? photoUrl;
  final String name;
  final bool hasActiveStory;
  final bool hasUnviewedStory;
  final VoidCallback onTap;
  final bool isCreateAction;
  final bool isCloseFriends;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final isOwnStory = label == 'Your story';
    final semanticsLabel = isOwnStory
        ? (isCreateAction
              ? 'Add a story or note'
              : (hasActiveStory ? 'Open your story' : 'Create your story'))
        : '${hasUnviewedStory ? 'Open' : 'Open viewed'} story from $name';

    return Semantics(
      button: true,
      label: semanticsLabel,
      child: PressScale(
        child: SizedBox(
          width: 76,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
            child: Column(
              children: [
                SizedBox.square(
                  dimension: 60,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        child: AnimatedStoryRing(
                          hasUnseen: hasActiveStory && hasUnviewedStory,
                          animate: hasActiveStory && hasUnviewedStory,
                          isCloseFriends: isCloseFriends,
                          child: AvatarWidget(
                            photoUrl: photoUrl,
                            name: name,
                            radius: 23,
                          ),
                        ),
                      ),
                      if (isOwnStory)
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: Container(
                            width: 20,
                            height: 20,
                            decoration: BoxDecoration(
                              color: context.palette.brand,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: palette.background,
                                width: 2,
                              ),
                            ),
                            child: Icon(
                              hasActiveStory && !isCreateAction
                                  ? Icons.check_rounded
                                  : Icons.add_rounded,
                              color: Colors.white,
                              size: 12,
                            ),
                          ),
                        )
                      else if (!hasUnviewedStory)
                        Positioned(
                          right: 1,
                          bottom: 1,
                          child: Container(
                            width: 20,
                            height: 20,
                            decoration: BoxDecoration(
                              color: palette.textSecondary,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: palette.background,
                                width: 2,
                              ),
                            ),
                            child: const Icon(
                              Icons.check_rounded,
                              color: Colors.white,
                              size: 12,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: DesignTokens.space2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: palette.textSecondary,
                    fontWeight: hasUnviewedStory
                        ? FontWeight.w600
                        : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StoryRingSkeleton extends StatelessWidget {
  const _StoryRingSkeleton();

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return SizedBox(
      width: 76,
      child: Column(
        children: [
          Container(
            width: 62,
            height: 62,
            decoration: BoxDecoration(
              color: palette.surface,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(height: DesignTokens.space3),
          Container(
            width: 52,
            height: 8,
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
            ),
          ),
        ],
      ),
    );
  }
}

class _RailStatus extends StatelessWidget {
  const _RailStatus({required this.icon, required this.message, this.onRetry});

  final IconData icon;
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return SizedBox(
      width: 164,
      child: Align(
        alignment: Alignment.centerLeft,
        child: InkWell(
          onTap: onRetry,
          borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              DesignTokens.space2,
              DesignTokens.space4,
              DesignTokens.space2,
              DesignTokens.space4,
            ),
            child: Row(
              children: [
                Icon(icon, color: palette.textMuted, size: 20),
                const SizedBox(width: DesignTokens.space2),
                Expanded(
                  child: Text(
                    message,
                    style: Theme.of(
                      context,
                    ).textTheme.labelSmall?.copyWith(color: palette.textMuted),
                  ),
                ),
                if (onRetry != null)
                  Icon(
                    Icons.refresh_rounded,
                    color: palette.textSecondary,
                    size: 18,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
