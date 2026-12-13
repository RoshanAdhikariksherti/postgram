import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/stories/repositories/stories_repository.dart';
import 'package:postgram/features/stories/story_navigation.dart';
import 'package:postgram/features/stories/widgets/story_rail.dart';
import 'package:postgram/features/notes/widgets/notes_strip.dart';
import 'package:postgram/shared/models/story_model.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Live story rail displayed between the home app bar and feed tabs.
class HomeStoryRail extends ConsumerWidget {
  const HomeStoryRail({
    super.key,
    this.showHeader = true,
    this.showSeeAll = true,
  });

  final bool showHeader;
  final bool showSeeAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final storiesAsync = ref.watch(activeStoriesProvider);
    final user = ref.watch(authStateProvider).valueOrNull;
    final currentUserName = user?.displayName?.trim().isNotEmpty == true
        ? user!.displayName!.trim()
        : (user?.email?.isNotEmpty == true
              ? user!.email!.split('@').first
              : 'Postgram User');

    return Container(
      color: palette.background,
      child: Column(
        children: [
          if (showHeader)
            Padding(
              padding: const EdgeInsets.only(
                left: DesignTokens.space4,
                right: DesignTokens.space2,
                top: DesignTokens.space2,
              ),
              child: Row(
                children: [
                  Text(
                    'Stories',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: palette.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  if (showSeeAll)
                    TextButton(
                      onPressed: () => context.push('/stories'),
                      style: TextButton.styleFrom(
                        foregroundColor: context.palette.brand,
                        minimumSize: const Size(64, 48),
                      ),
                      child: const Text('See all'),
                    ),
                ],
              ),
            ),
          StoryRail(
            stories: storiesAsync.valueOrNull ?? <StoryModel>[],
            currentUserId: user?.uid,
            currentUserName: currentUserName,
            currentUserPhotoUrl: user?.photoURL,
            isLoading: storiesAsync.isLoading,
            hasError: storiesAsync.hasError,
            onRetry: () => ref.invalidate(activeStoriesProvider),
            onTapYourStory: () => _showStoryOrNotePicker(context, ref),
            onCreateStory: () => _showStoryOrNotePicker(context, ref),
            onOpenStory: (story) =>
                openStoryViewer(context, storyId: story.id, story: story),
          ),
          Divider(height: 1, color: palette.border),
        ],
      ),
    );
  }
}

Future<void> _showStoryOrNotePicker(BuildContext context, WidgetRef ref) async {
  final choice = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.auto_awesome_rounded),
            title: const Text('Story'),
            onTap: () => Navigator.of(sheetContext).pop('story'),
          ),
          ListTile(
            leading: const Icon(Icons.edit_note_rounded),
            title: const Text('Note'),
            onTap: () => Navigator.of(sheetContext).pop('note'),
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );

  if (!context.mounted || choice == null) return;
  if (choice == 'story') {
    context.push('/stories/create');
  } else {
    await showCurrentUserNoteComposer(context, ref);
  }
}
