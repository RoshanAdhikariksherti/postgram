import 'dart:io';

import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/widgets/media_size_guard.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/stories/repositories/stories_repository.dart';
import 'package:postgram/features/story_highlights/screens/new_highlight_screen.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:postgram/core/design/app_spacing.dart';
import 'package:postgram/core/design/app_typography.dart';
import 'package:postgram/features/story_highlights/cubits/cubits.dart';
import 'package:postgram/features/story_highlights/models/story_highlight_model.dart';
import 'package:postgram/features/story_highlights/repositories/story_highlight_repository.dart';
import 'package:postgram/shared/models/story_model.dart';
import 'package:postgram/features/story_highlights/widgets/story_highlight_card.dart';
import 'package:postgram/shared/widgets/app_app_bar.dart';
import 'package:postgram/shared/widgets/empty_state_widget.dart';
import 'package:postgram/shared/widgets/loading_widget.dart';
import 'package:postgram/shared/widgets/primary_button.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Story Highlights Screen - Displays user's story highlights
class StoryHighlightsScreen extends StatelessWidget {
  final String userId;
  final bool isCurrentUser;

  const StoryHighlightsScreen({
    super.key,
    required this.userId,
    this.isCurrentUser = false,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => StoryHighlightsCubit(),
      child: Builder(
        builder: (screenContext) => Scaffold(
          backgroundColor: context.palette.background,
          appBar: PostgramAppBar(
            title: AppBarTitleWithLogo(child: Text(
              isCurrentUser ? 'My Highlights' : 'Highlights',
              style: AppTypography.subtitle1,
            )),
            actions: [
              if (isCurrentUser) ...[
                IconButton(
                  icon: Icon(Icons.add, color: context.palette.textPrimary),
                  onPressed: () async {
                    final created =
                        await screenContext.push<bool>('/highlights/new');
                    if (created == true && screenContext.mounted) {
                      await screenContext
                          .read<StoryHighlightsCubit>()
                          .loadHighlights(refresh: true);
                    }
                  },
                ),
                IconButton(
                  icon: Icon(Icons.edit, color: context.palette.textPrimary),
                  onPressed: () => screenContext.push('/story-highlights/edit'),
                ),
              ],
            ],
          ),
          body: isCurrentUser
              ? _CurrentUserHighlightsContent(userId: userId)
              : _OtherUserHighlightsContent(userId: userId),
        ),
      ),
    );
  }
}

/// Current User Highlights Content
class _CurrentUserHighlightsContent extends StatefulWidget {
  final String userId;

  const _CurrentUserHighlightsContent({required this.userId});

  @override
  State<_CurrentUserHighlightsContent> createState() =>
      _CurrentUserHighlightsContentState();
}

class _CurrentUserHighlightsContentState
    extends State<_CurrentUserHighlightsContent> {
  @override
  void initState() {
    super.initState();
    context.read<StoryHighlightsCubit>().loadHighlights();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<StoryHighlightsCubit, StoryHighlightsState>(
      builder: (context, state) {
        if (state.isLoading && !state.hasLoaded) {
          return const PostgramLoadingWidget();
        }

        if (state.hasError) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  'Failed to load highlights',
                  style: AppTypography.body1,
                ),
                const SizedBox(height: AppSpacing.md),
                PrimaryButton(
                  onPressed: () =>
                      context.read<StoryHighlightsCubit>().loadHighlights(),
                  text: 'Retry',
                ),
              ],
            ),
          );
        }

        if (!state.hasHighlights) {
          return EmptyStateWidget(
            icon: Icons.star,
            title: 'No Highlights Yet',
            description:
                'Save your favorite stories to highlight them on your profile',
            action: PrimaryButton(
              onPressed: () async {
                final created = await context.push<bool>('/highlights/new');
                if (created == true && context.mounted) {
                  await context
                      .read<StoryHighlightsCubit>()
                      .loadHighlights(refresh: true);
                }
              },
              text: 'Create Highlight',
              icon: Icons.add,
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: () => context.read<StoryHighlightsCubit>().refresh(),
          child: _buildHighlightsGrid(context, state),
        );
      },
    );
  }

  Widget _buildHighlightsGrid(
      BuildContext context, StoryHighlightsState state) {
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.all(AppSpacing.md),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              childAspectRatio: 0.9,
              crossAxisSpacing: AppSpacing.md,
              mainAxisSpacing: AppSpacing.md,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final highlight = state.highlights[index];
                return StoryHighlightCard(
                  highlight: highlight,
                  onTap: () => _onHighlightTap(context, highlight),
                  onLongPress: () => _showHighlightActions(context, highlight),
                  showEdit: true,
                );
              },
              childCount: state.highlights.length,
            ),
          ),
        ),
      ],
    );
  }

  void _onHighlightTap(BuildContext context, StoryHighlightModel highlight) {
    context.push(
        '/story-highlights/${widget.userId}/highlight/${highlight.id}');
  }

  void _showHighlightActions(
      BuildContext context, StoryHighlightModel highlight) {
    showModalBottomSheet(
      context: context,
      builder: (context) => _HighlightActionsSheet(highlight: highlight),
    );
  }
}

/// Other User Highlights Content
class _OtherUserHighlightsContent extends StatefulWidget {
  final String userId;

  const _OtherUserHighlightsContent({required this.userId});

  @override
  State<_OtherUserHighlightsContent> createState() =>
      _OtherUserHighlightsContentState();
}

class _OtherUserHighlightsContentState
    extends State<_OtherUserHighlightsContent> {
  @override
  void initState() {
    super.initState();
    context.read<StoryHighlightsCubit>().loadHighlightsForUser(widget.userId);
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<StoryHighlightsCubit, StoryHighlightsState>(
      builder: (context, state) {
        if (state.isLoading && !state.hasLoaded) {
          return const PostgramLoadingWidget();
        }

        if (state.hasError) {
          return const Center(
            child: Text(
              'Failed to load highlights',
              style: AppTypography.body1,
            ),
          );
        }

        if (!state.hasHighlights) {
          return const EmptyStateWidget(
            icon: Icons.star,
            title: 'No Highlights',
            description: 'This user hasn\'t created any highlights yet',
          );
        }

        return _buildHighlightsGrid(context, state);
      },
    );
  }

  Widget _buildHighlightsGrid(
      BuildContext context, StoryHighlightsState state) {
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.all(AppSpacing.md),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              childAspectRatio: 0.9,
              crossAxisSpacing: AppSpacing.md,
              mainAxisSpacing: AppSpacing.md,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final highlight = state.highlights[index];
                return StoryHighlightCard(
                  highlight: highlight,
                  onTap: () => _onHighlightTap(context, highlight),
                  showEdit: false,
                );
              },
              childCount: state.highlights.length,
            ),
          ),
        ),
      ],
    );
  }

  void _onHighlightTap(BuildContext context, StoryHighlightModel highlight) {
    context.push(
        '/story-highlights/${widget.userId}/highlight/${highlight.id}');
  }
}

/// Story Highlights Edit Screen
/// Edit Highlight — full editor for a single highlight (UIUX `b (32).png`):
/// cover + change cover, title + counter, selected stories strip,
/// drag-to-reorder story order, save changes, delete highlight.
class StoryHighlightsEditScreen extends ConsumerStatefulWidget {
  final String? highlightId;
  final StoryHighlightModel? highlight;

  const StoryHighlightsEditScreen(
      {super.key, this.highlightId, this.highlight});

  @override
  ConsumerState<StoryHighlightsEditScreen> createState() =>
      _StoryHighlightsEditScreenState();
}

class _StoryHighlightsEditScreenState
    extends ConsumerState<StoryHighlightsEditScreen> {
  bool _loading = true;
  StoryHighlightModel? _highlight;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.highlight != null) {
      _highlight = widget.highlight;
      _loading = false;
    } else if (widget.highlightId != null) {
      _load();
    } else {
      _loading = false;
    }
  }

  Future<void> _load() async {
    try {
      final h = await ref
          .read(storyHighlightRepositoryProvider)
          .getHighlight(widget.highlightId!);
      if (!mounted) return;
      setState(() {
        _highlight = h;
        _loading = false;
        if (h == null) _error = 'Highlight not found.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load highlight.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.highlightId == null && widget.highlight == null) {
      return const _HighlightPicker();
    }
    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: const PostgramAppBar(
        title: AppBarTitleWithLogo(child: Text('Edit Highlight', style: AppTypography.subtitle1)),
      ),
      body: _loading
          ? const PostgramLoadingWidget()
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: _load,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              : _HighlightEditor(highlight: _highlight!),
    );
  }
}

/// Fallback picker when the screen is opened without a highlight id.
class _HighlightPicker extends ConsumerWidget {
  const _HighlightPicker();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: const PostgramAppBar(
        title: AppBarTitleWithLogo(child: Text('Edit Highlight', style: AppTypography.subtitle1)),
      ),
      body: StreamBuilder<List<StoryHighlightModel>>(
        stream: Stream.fromFuture(
            ref.read(storyHighlightRepositoryProvider).getHighlights()),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const PostgramLoadingWidget();
          }
          final items = snapshot.data ?? <StoryHighlightModel>[];
          if (items.isEmpty) {
            return const Center(child: Text('No highlights to edit.'));
          }
          return ListView.separated(
            padding: const EdgeInsets.all(AppSpacing.md),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final h = items[index];
              return ListTile(
                onTap: () => context.push('/story-highlights/edit?id=${h.id}'),
                leading: ClipOval(
                  child: SizedBox(
                    width: 42,
                    height: 42,
                    child: h.coverImageUrl != null &&
                            h.coverImageUrl!.isNotEmpty
                        ? Image.network(h.coverImageUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => ColoredBox(
                                color: context.palette.card,
                                child: const Icon(Icons.image,
                                    color: Colors.white38)))
                        : ColoredBox(
                            color: context.palette.card,
                            child: const Icon(Icons.image,
                                color: Colors.white38)),
                  ),
                ),
                title: Text(h.title?.isNotEmpty == true ? h.title! : h.category,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w600)),
                subtitle: Text('${h.storyIds.length} stories',
                    style: TextStyle(
                        fontSize: 10.5, color: context.palette.textSecondary)),
                trailing: const Icon(Icons.chevron_right, size: 18),
              );
            },
          );
        },
      ),
    );
  }
}

/// The single-highlight editor body (cover / title / stories / order / actions).
class _HighlightEditor extends ConsumerStatefulWidget {
  final StoryHighlightModel highlight;

  const _HighlightEditor({required this.highlight});

  @override
  ConsumerState<_HighlightEditor> createState() => _HighlightEditorState();
}

class _HighlightEditorState extends ConsumerState<_HighlightEditor> {
  late final TextEditingController _title;
  late String? _coverUrl;
  late List<String> _storyIds;
  final Map<String, StoryModel> _storyCache = {};
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: widget.highlight.title ?? '');
    _coverUrl = widget.highlight.coverImageUrl;
    _storyIds = List.of(widget.highlight.storyIds);
    _loadStories();
  }

  Future<void> _loadStories() async {
    for (final id in _storyIds) {
      if (_storyCache.containsKey(id)) continue;
      try {
        final s = await ref.read(storiesRepositoryProvider).getStory(id);
        if (s != null) _storyCache[id] = s;
      } catch (_) {}
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _changeCover() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: context.palette.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.photo_camera_outlined,
                  color: context.palette.brand),
              title: const Text('Take Photo'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: Icon(Icons.photo_library_outlined,
                  color: context.palette.brand),
              title: const Text('Choose from Gallery'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    final picked =
        await ImagePicker().pickImage(source: source, imageQuality: 85);
    if (picked == null || !mounted) return;
    if (rejectOversizedMedia(
      context,
      picked,
      maxBytes: MediaSizeLimits.postMaxImageBytes,
      mediaLabel: 'cover photo',
    )) {
      return;
    }
    try {
      final url = await ref
          .read(storyHighlightRepositoryProvider)
          .uploadCoverImage(File(picked.path));
      if (mounted) setState(() => _coverUrl = url);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Cover upload failed. Try again.')),
        );
      }
    }
  }

  Future<void> _addStories() async {
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null) return;
    List<StoryModel> own = const [];
    try {
      own = await ref.read(storiesRepositoryProvider).getOwnStories(uid);
    } catch (_) {}
    if (!mounted) return;
    final selectable = own.where((s) => !_storyIds.contains(s.id)).toList();
    if (selectable.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No more stories to add.')),
      );
      return;
    }
    final picked = await showModalBottomSheet<List<String>>(
      context: context,
      backgroundColor: context.palette.card,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => _StoryPickerSheet(stories: selectable),
    );
    if (picked == null || picked.isEmpty) return;
    setState(() {
      _storyIds.addAll(picked.where((id) => !_storyIds.contains(id)));
    });
    await _loadStories();
  }

  void _removeStory(String id) => setState(() => _storyIds.remove(id));

  void _previewStory(StoryModel story) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(12),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: InteractiveViewer(
            child: Image.network(
              story.mediaUrl,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const Padding(
                padding: EdgeInsets.all(48),
                child: Icon(Icons.broken_image, color: Colors.white54),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final updated = widget.highlight.copyWith(
        title: _title.text.trim(),
        coverImageUrl: _coverUrl,
        storyIds: _storyIds,
      );
      await ref.read(storyHighlightRepositoryProvider).updateHighlight(updated);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Highlight updated')),
      );
      context.pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save changes. Try again.')),
      );
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Highlight?'),
        content: const Text(
            'This highlight will be removed from your profile permanently.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child:
                Text('Delete', style: TextStyle(color: context.palette.negative)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref
          .read(storyHighlightRepositoryProvider)
          .deleteHighlight(widget.highlight.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Highlight deleted')),
      );
      context.pop();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not delete. Try again.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        // Highlight Cover
        Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: context.palette.brand, width: 2),
                  ),
                  child: ClipOval(
                    child: _coverUrl != null && _coverUrl!.isNotEmpty
                        ? Image.network(_coverUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => ColoredBox(
                                color: context.palette.card,
                                child: const Icon(Icons.image,
                                    color: Colors.white38)))
                        : ColoredBox(
                            color: context.palette.card,
                            child: const Icon(Icons.image, color: Colors.white38)),
                  ),
                ),
                Positioned(
                  right: -2,
                  bottom: -2,
                  child: GestureDetector(
                    onTap: _changeCover,
                    child: Container(
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        color: context.palette.brand,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.edit,
                          size: 13, color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Highlight Cover', style: AppTypography.caption),
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: _changeCover,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: context.palette.brand.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.image_outlined,
                              size: 15, color: context.palette.brand),
                          const SizedBox(width: 6),
                          Text('Change Cover',
                              style: TextStyle(
                                  color: context.palette.brand,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),

        // Highlight Title
        const Text('Highlight Title', style: AppTypography.caption),
        const SizedBox(height: 8),
        TextField(
          controller: _title,
          maxLength: 30,
          decoration: InputDecoration(
            counterText: '${_title.text.length}/30',
            counterStyle: const TextStyle(fontSize: 10),
            hintText: 'Highlight name',
            filled: true,
            fillColor: context.palette.card,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            suffixIcon: _title.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close, size: 16),
                    onPressed: () => setState(() => _title.clear()),
                  ),
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 16),

        // Selected Stories
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Selected Stories',
                      style: TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(
                    '${_storyIds.length} stories - Tap to preview',
                    style: TextStyle(
                        fontSize: 11, color: context.palette.textSecondary),
                  ),
                ],
              ),
            ),
            GestureDetector(
              onTap: _addStories,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: context.palette.brand,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.add, size: 15, color: Colors.white),
                    SizedBox(width: 4),
                    Text('Add Stories',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 108,
          child: _storyIds.isEmpty
              ? Center(
                  child: Text('No stories yet - tap Add Stories.',
                      style: TextStyle(
                          fontSize: 12, color: context.palette.textSecondary)))
              : ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _storyIds.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final id = _storyIds[index];
                    final story = _storyCache[id];
                    return GestureDetector(
                      onTap: () {
                        if (story != null) _previewStory(story);
                      },
                      child: Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: SizedBox(
                              width: 72,
                              height: 96,
                              child: story == null
                                  ? ColoredBox(
                                      color: context.palette.card,
                                      child: const Icon(Icons.image,
                                          color: Colors.white38))
                                  : Image.network(story.mediaUrl,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) =>
                                          ColoredBox(
                                              color: context.palette.card,
                                              child: const Icon(Icons.image,
                                                  color: Colors.white38))),
                            ),
                          ),
                          if (story != null)
                            Positioned(
                              left: 5,
                              bottom: 5,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 5, vertical: 2),
                                decoration: BoxDecoration(
                                  color: context.palette.textSecondary,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  '${story.createdAt.month}/${story.createdAt.day}',
                                  style: const TextStyle(
                                      fontSize: 8.5, color: Colors.white),
                                ),
                              ),
                            ),
                          Positioned(
                            top: 4,
                            right: 4,
                            child: GestureDetector(
                              onTap: () => _removeStory(id),
                              child: Container(
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  color: context.palette.textSecondary,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.close,
                                    size: 11, color: Colors.white),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
        const SizedBox(height: 20),

        // Story Order
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Story Order',
                      style: TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text('Drag to reorder your stories',
                      style: TextStyle(
                          fontSize: 11, color: context.palette.textSecondary)),
                ],
              ),
            ),
            Icon(Icons.swap_vert, color: context.palette.textSecondary),
          ],
        ),
        const SizedBox(height: 8),
        ReorderableListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _storyIds.length,
          onReorder: (oldIndex, newIndex) {
            setState(() {
              if (newIndex > oldIndex) newIndex -= 1;
              final moved = _storyIds.removeAt(oldIndex);
              _storyIds.insert(newIndex, moved);
            });
          },
          itemBuilder: (context, index) {
            final id = _storyIds[index];
            final story = _storyCache[id];
            return ListTile(
              key: ValueKey('order_$id'),
              contentPadding: EdgeInsets.zero,
              leading: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: context.palette.brand.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Text('${index + 1}',
                        style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: context.palette.brand)),
                  ),
                  const SizedBox(width: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: SizedBox(
                      width: 38,
                      height: 50,
                      child: story == null
                          ? ColoredBox(
                              color: context.palette.card,
                              child: const Icon(Icons.image,
                                  size: 14, color: Colors.white38))
                          : Image.network(story.mediaUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => ColoredBox(
                                  color: context.palette.card,
                                  child: const Icon(Icons.image,
                                      size: 14, color: Colors.white38))),
                    ),
                  ),
                ],
              ),
              title: Text(
                story?.caption?.isNotEmpty == true
                    ? story!.caption!
                    : 'Story ${index + 1}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                story != null
                    ? '${_dateLabel(story.createdAt)} - ${_timeLabel(story.createdAt)}'
                    : '',
                style: TextStyle(
                    fontSize: 9.5, color: context.palette.textSecondary),
              ),
              trailing: Icon(Icons.drag_handle,
                  size: 18, color: context.palette.textSecondary),
            );
          },
        ),
        const SizedBox(height: 24),

        // Actions
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _saving ? null : _save,
            style: ElevatedButton.styleFrom(
              backgroundColor: context.palette.brand,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            child: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white))
                : const Text('Save Changes',
                    style:
                        TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _delete,
            style: OutlinedButton.styleFrom(
              foregroundColor: context.palette.negative,
              side: BorderSide(color: context.palette.negative),
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            icon: const Icon(Icons.delete_outline, size: 17),
            label: const Text('Delete Highlight',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  String _dateLabel(DateTime d) =>
      '${['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][d.month - 1]} ${d.day}, ${d.year}';

  String _timeLabel(DateTime d) {
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final m = d.minute.toString().padLeft(2, '0');
    return '$h:$m ${d.hour < 12 ? 'AM' : 'PM'}';
  }
}

/// Multi-select story picker sheet for "Add Stories".
class _StoryPickerSheet extends StatefulWidget {
  final List<StoryModel> stories;

  const _StoryPickerSheet({required this.stories});

  @override
  State<_StoryPickerSheet> createState() => _StoryPickerSheetState();
}

class _StoryPickerSheetState extends State<_StoryPickerSheet> {
  final Set<String> _picked = {};

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.62,
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.all(14),
              child: Text('Add Stories',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            ),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 0.72,
                ),
                itemCount: widget.stories.length,
                itemBuilder: (context, index) {
                  final s = widget.stories[index];
                  final sel = _picked.contains(s.id);
                  return GestureDetector(
                    onTap: () => setState(() {
                      sel ? _picked.remove(s.id) : _picked.add(s.id);
                    }),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.network(s.mediaUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => ColoredBox(
                                  color: context.palette.card,
                                  child: const Icon(Icons.image,
                                      color: Colors.white38))),
                        ),
                        if (sel)
                          Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                  color: context.palette.brand, width: 3),
                            ),
                          ),
                        Positioned(
                          top: 5,
                          right: 5,
                          child: Icon(
                            sel ? Icons.check_circle : Icons.circle_outlined,
                            size: 18,
                            color: sel ? context.palette.brand : Colors.white70,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context, _picked.toList()),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: context.palette.brand,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text(
                      'Add ${_picked.length} ${_picked.length == 1 ? 'Story' : 'Stories'}',
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w700)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Highlight Actions Sheet
class _HighlightActionsSheet extends StatelessWidget {
  final StoryHighlightModel highlight;

  const _HighlightActionsSheet({required this.highlight});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: Icon(Icons.edit, color: context.palette.textPrimary),
            title: const Text('Edit Highlight'),
            onTap: () {
              Navigator.pop(context);
              showDialog(
                context: context,
                builder: (context) => EditHighlightDialog(highlight: highlight),
              );
            },
          ),
          ListTile(
            leading: Icon(
              highlight.isPinned ? Icons.push_pin : Icons.push_pin_outlined,
              color: context.palette.textPrimary,
            ),
            title: Text(highlight.isPinned ? 'Unpin' : 'Pin to Profile'),
            onTap: () {
              Navigator.pop(context);
              context.read<StoryHighlightsCubit>().togglePin(
                    highlight.id,
                    !highlight.isPinned,
                  );
            },
          ),
          ListTile(
            leading: Icon(Icons.delete, color: context.palette.negative),
            title:
                Text('Delete', style: TextStyle(color: context.palette.negative)),
            onTap: () {
              Navigator.pop(context);
              context
                  .read<StoryHighlightsCubit>()
                  .deleteHighlight(highlight.id);
            },
          ),
        ],
      ),
    );
  }
}

/// Create Highlight Dialog
class CreateHighlightDialog extends StatefulWidget {
  const CreateHighlightDialog({super.key});

  @override
  State<CreateHighlightDialog> createState() => _CreateHighlightDialogState();
}

class _CreateHighlightDialogState extends State<CreateHighlightDialog> {
  String? _selectedCategory;
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  StoryHighlightPrivacy _privacy = StoryHighlightPrivacy.public;

  @override
  void initState() {
    super.initState();
    context.read<StoryHighlightsCubit>().loadCategories();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Create Highlight',
              style: AppTypography.subtitle1,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.md),

            // Title
            TextField(
              controller: _titleController,
              decoration: InputDecoration(
                labelText: 'Title',
                hintText: 'Enter a title for this highlight',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppSpacing.sm),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // Description
            TextField(
              controller: _descriptionController,
              decoration: InputDecoration(
                labelText: 'Description',
                hintText: 'Enter a description',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppSpacing.sm),
                ),
              ),
              maxLines: 3,
            ),
            const SizedBox(height: AppSpacing.md),

            // Category
            BlocBuilder<StoryHighlightsCubit, StoryHighlightsState>(
              builder: (context, state) {
                if (state.categories.isEmpty) {
                  return const PostgramLoadingWidget();
                }

                return DropdownButtonFormField<String>(
                  key: ValueKey(_selectedCategory),
                  initialValue: _selectedCategory,
                  hint: const Text('Select Category'),
                  items: state.categories.map((category) {
                    return DropdownMenuItem<String>(
                      value: category.name,
                      child: Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: Color(category.color),
                            radius: 12,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Text(category.name),
                        ],
                      ),
                    );
                  }).toList(),
                  onChanged: (value) {
                    setState(() => _selectedCategory = value);
                  },
                  decoration: InputDecoration(
                    labelText: 'Category',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppSpacing.sm),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: AppSpacing.md),

            // Privacy
            DropdownButtonFormField<StoryHighlightPrivacy>(
              key: ValueKey(_privacy),
              initialValue: _privacy,
              items: StoryHighlightPrivacy.values.map((privacy) {
                return DropdownMenuItem<StoryHighlightPrivacy>(
                  value: privacy,
                  child: Text(_getPrivacyDisplayName(privacy)),
                );
              }).toList(),
              onChanged: (value) {
                if (value != null) {
                  setState(() => _privacy = value);
                }
              },
              decoration: InputDecoration(
                labelText: 'Privacy',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppSpacing.sm),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            // Actions
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: PrimaryButton(
                    onPressed: () => _createHighlight(context),
                    text: 'Create',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _getPrivacyDisplayName(StoryHighlightPrivacy privacy) {
    switch (privacy) {
      case StoryHighlightPrivacy.public:
        return 'Public';
      case StoryHighlightPrivacy.followers:
        return 'Followers Only';
      case StoryHighlightPrivacy.private:
        return 'Private';
    }
  }

  Future<void> _createHighlight(BuildContext context) async {
    final navigator = Navigator.of(context);
    final cubit = context.read<StoryHighlightsCubit>();
    final created = await navigator.push<bool>(
      MaterialPageRoute(builder: (_) => const NewHighlightScreen()),
    );
    if (created == true && mounted) {
      await cubit.refresh();
    }
  }
}

/// Edit Highlight Dialog
class EditHighlightDialog extends StatefulWidget {
  final StoryHighlightModel highlight;

  const EditHighlightDialog({super.key, required this.highlight});

  @override
  State<EditHighlightDialog> createState() => _EditHighlightDialogState();
}

class _EditHighlightDialogState extends State<EditHighlightDialog> {
  late TextEditingController _titleController;
  late TextEditingController _descriptionController;
  late String? _selectedCategory;
  late StoryHighlightPrivacy _privacy;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.highlight.title);
    _descriptionController =
        TextEditingController(text: widget.highlight.description);
    _selectedCategory = widget.highlight.category;
    _privacy = widget.highlight.privacy;
    context.read<StoryHighlightsCubit>().loadCategories();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Edit Highlight',
              style: AppTypography.subtitle1,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.md),

            // Title
            TextField(
              controller: _titleController,
              decoration: InputDecoration(
                labelText: 'Title',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppSpacing.sm),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // Description
            TextField(
              controller: _descriptionController,
              decoration: InputDecoration(
                labelText: 'Description',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppSpacing.sm),
                ),
              ),
              maxLines: 3,
            ),
            const SizedBox(height: AppSpacing.md),

            // Category
            BlocBuilder<StoryHighlightsCubit, StoryHighlightsState>(
              builder: (context, state) {
                if (state.categories.isEmpty) {
                  return const PostgramLoadingWidget();
                }

                return DropdownButtonFormField<String>(
                  key: ValueKey(_selectedCategory),
                  initialValue: _selectedCategory,
                  hint: const Text('Select Category'),
                  items: state.categories.map((category) {
                    return DropdownMenuItem<String>(
                      value: category.name,
                      child: Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: Color(category.color),
                            radius: 12,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Text(category.name),
                        ],
                      ),
                    );
                  }).toList(),
                  onChanged: (value) {
                    setState(() => _selectedCategory = value);
                  },
                  decoration: InputDecoration(
                    labelText: 'Category',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppSpacing.sm),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: AppSpacing.md),

            // Privacy
            DropdownButtonFormField<StoryHighlightPrivacy>(
              key: ValueKey(_privacy),
              initialValue: _privacy,
              items: StoryHighlightPrivacy.values.map((privacy) {
                return DropdownMenuItem<StoryHighlightPrivacy>(
                  value: privacy,
                  child: Text(_getPrivacyDisplayName(privacy)),
                );
              }).toList(),
              onChanged: (value) {
                if (value != null) {
                  setState(() => _privacy = value);
                }
              },
              decoration: InputDecoration(
                labelText: 'Privacy',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppSpacing.sm),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            // Actions
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: PrimaryButton(
                    onPressed: () => _saveChanges(context),
                    text: 'Save',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _getPrivacyDisplayName(StoryHighlightPrivacy privacy) {
    switch (privacy) {
      case StoryHighlightPrivacy.public:
        return 'Public';
      case StoryHighlightPrivacy.followers:
        return 'Followers Only';
      case StoryHighlightPrivacy.private:
        return 'Private';
    }
  }

  Future<void> _saveChanges(BuildContext context) async {
    final updatedHighlight = widget.highlight.copyWith(
      title: _titleController.text.isNotEmpty ? _titleController.text : null,
      description: _descriptionController.text.isNotEmpty
          ? _descriptionController.text
          : null,
      category: _selectedCategory ?? widget.highlight.category,
      privacy: _privacy,
    );

    final navigator = Navigator.of(context);
    await context
        .read<StoryHighlightsCubit>()
        .updateHighlight(updatedHighlight);

    if (mounted) {
      navigator.pop();
    }
  }
}
