import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/story_highlights/repositories/story_highlight_repository.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/theme/app_text_styles.dart';

/// Model for a story highlight
class StoryHighlight {
  final String id;
  final String name;
  final String coverPhotoUrl;
  final int storyCount;

  StoryHighlight({
    required this.id,
    required this.name,
    required this.coverPhotoUrl,
    required this.storyCount,
  });
}

/// Screen for displaying and managing story highlights
class StoryHighlightsMainScreen extends ConsumerStatefulWidget {
  final List<StoryHighlight> highlights;
  final bool isEditable;

  const StoryHighlightsMainScreen({
    super.key,
    this.highlights = const [],
    this.isEditable = true,
  });

  @override
  ConsumerState<StoryHighlightsMainScreen> createState() =>
      _StoryHighlightsMainScreenState();
}

class _StoryHighlightsMainScreenState
    extends ConsumerState<StoryHighlightsMainScreen> {
  List<StoryHighlight> _highlights = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.highlights.isNotEmpty) {
      _highlights = List.from(widget.highlights);
      _loading = false;
    } else {
      _loadHighlights();
    }
  }

  Future<void> _loadHighlights() async {
    try {
      final models =
          await ref.read(storyHighlightRepositoryProvider).getHighlights();
      if (!mounted) return;
      setState(() {
        if (models.isNotEmpty) {
          _highlights = models
              .map(
                (model) => StoryHighlight(
                  id: model.id,
                  name: model.title?.isNotEmpty == true
                      ? model.title!
                      : (model.category.isEmpty ? 'Highlight' : model.category),
                  coverPhotoUrl: model.coverImageUrl ?? '',
                  storyCount: model.storyIds.length,
                ),
              )
              .toList();
        } else {
          _highlights = const [];
        }
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _highlights = const [];
        _loading = false;
        _error = 'Could not load highlights. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.background,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: context.palette.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: AppBarTitleWithLogo(child: Text(
          'Story Highlights',
          style: AppTextStyles.heading2.copyWith(
            color: context.palette.textPrimary,
            fontWeight: FontWeight.bold,
          ),
        )),
        actions: [
          if (widget.isEditable)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: ElevatedButton(
                onPressed: _openManageSheet,
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.palette.brand,
                  foregroundColor: context.palette.onBrand,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                child: Text(
                  'Edit',
                  style: AppTextStyles.labelLarge.copyWith(
                    color: context.palette.onBrand,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Subtitle
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            child: Text(
              'Keep your favorite stories on your profile.',
              style: AppTextStyles.bodyMedium.copyWith(
                color: context.palette.textMuted,
                fontSize: 14,
              ),
            ),
          ),

          // Highlights grid
          Expanded(
            child: _loading
                ? Center(
                    child: CircularProgressIndicator(
                        color: context.palette.brand),
                  )
                : _error != null
                    ? Center(
                        child: SingleChildScrollView(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _error!,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    color: context.palette.textSecondary, fontSize: 13),
                              ),
                              const SizedBox(height: 10),
                              TextButton(
                                onPressed: () {
                                  setState(() {
                                    _loading = true;
                                    _error = null;
                                  });
                                  _loadHighlights();
                                },
                                 child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                    : Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: GridView.builder(
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                            childAspectRatio: 1.0,
                          ),
                          itemCount: _highlights.length +
                              1, // +1 for "New Highlight" card
                          itemBuilder: (context, index) {
                            if (index < _highlights.length) {
                              return _buildHighlightCard(_highlights[index]);
                            } else {
                              return _buildNewHighlightCard();
                            }
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildHighlightCard(StoryHighlight highlight) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _openHighlight(highlight),
      child: Container(
        decoration: BoxDecoration(
          color: context.palette.background.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: context.palette.brand.withValues(alpha: 0.3),
            width: 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Cover photo with violet border
                  Center(
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: context.palette.brand,
                          width: 2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: context.palette.brand.withValues(alpha: 0.3),
                            blurRadius: 12,
                            offset: const Offset(0, 0),
                          ),
                        ],
                      ),
                      child: ClipOval(
                        child: CachedNetworkImage(
                          imageUrl: highlight.coverPhotoUrl,
                          fit: BoxFit.cover,
                          placeholder: (context, url) => Container(
                            color: context.palette.textMuted.withValues(alpha: 0.1),
                            child: const Center(
                                child: CircularProgressIndicator()),
                          ),
                          errorWidget: (context, url, error) => Container(
                            color: context.palette.textMuted.withValues(alpha: 0.1),
                            child: const Icon(Icons.image, size: 32),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Menu icon (top right)
                  Positioned(
                    top: 8,
                    right: 8,
                    child: IconButton(
                      icon: Icon(Icons.more_vert,
                          size: 18, color: context.palette.textMuted),
                      onPressed: () => _showHighlightMenu(context, highlight),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ),
                ],
              ),
            ),

            // Title and story count
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    highlight.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.bodySmall.copyWith(
                      color: context.palette.textPrimary,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  Text(
                    '${highlight.storyCount} ${highlight.storyCount == 1 ? 'story' : 'stories'}',
                    style: AppTextStyles.caption.copyWith(
                      color: context.palette.textMuted,
                      fontSize: 12,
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

  void _openHighlight(StoryHighlight highlight) {
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null) {
      context.go('/login');
      return;
    }
    context.push('/story-highlights/$uid/highlight/${highlight.id}');
  }

  void _openManageSheet() {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) => SafeArea(
        child: _highlights.isEmpty
            ? const Padding(
                padding: EdgeInsets.all(24),
                child: Text('No highlights yet'),
              )
            : ListView(
                shrinkWrap: true,
                children: [
                  for (final item in _highlights)
                    ListTile(
                      leading: const Icon(Icons.auto_awesome_rounded),
                      title: Text(item.name),
                      subtitle: Text('${item.storyCount} stories'),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline_rounded),
                        onPressed: () {
                          Navigator.of(sheetContext).pop();
                          _deleteHighlight(item);
                        },
                      ),
                      onTap: () async {
                        Navigator.of(sheetContext).pop();
                        await context.push('/story-highlights/edit?id=${item.id}');
                        if (mounted) await _loadHighlights();
                      },
                    ),
                ],
              ),
      ),
    );
  }

  void _showHighlightMenu(BuildContext context, StoryHighlight highlight) {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.auto_awesome_rounded, size: 20),
              title: Text(highlight.name),
              subtitle: Text('${highlight.storyCount} stories'),
            ),
            ListTile(
              leading: const Icon(Icons.edit_outlined, size: 20),
              title: const Text('Edit highlight'),
              onTap: () async {
                Navigator.of(sheetContext).pop();
                await context.push(
                    '/story-highlights/edit?id=${highlight.id}');
                if (mounted) await _loadHighlights();
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded, size: 20),
              title: const Text('Delete highlight'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _deleteHighlight(highlight);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteHighlight(StoryHighlight highlight) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete highlight?'),
        content: Text('"${highlight.name}" will be deleted.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ref
          .read(storyHighlightRepositoryProvider)
          .deleteHighlight(highlight.id);
      if (!mounted) return;
      setState(
          () => _highlights.removeWhere((item) => item.id == highlight.id));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Highlight deleted')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not delete highlight: $error')),
      );
    }
  }

  Widget _buildNewHighlightCard() {
    return GestureDetector(
      onTap: () async {
        final created = await context.push<bool>('/highlights/new');
        if (created == true && mounted) {
          setState(() => _loading = true);
          await _loadHighlights();
        }
      },
      child: Container(
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: context.palette.border,
            width: 1,
            style: BorderStyle.solid,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Plus icon
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: context.palette.brand,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.add,
                color: context.palette.onBrand,
                size: 24,
              ),
            ),
            const SizedBox(height: 12),

            // Title
            Text(
              'New Highlight',
              style: AppTextStyles.bodySmall.copyWith(
                color: context.palette.textPrimary,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 4),

            // Subtitle
            Text(
              'Create a new highlight',
              style: AppTextStyles.caption.copyWith(
                color: context.palette.textMuted,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Preview widget for testing
class StoryHighlightsMainScreenPreview extends StatelessWidget {
  const StoryHighlightsMainScreenPreview({super.key});

  @override
  Widget build(BuildContext context) {
    return const StoryHighlightsMainScreen(isEditable: true);
  }
}
