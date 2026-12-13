import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/stories/repositories/stories_repository.dart';
import 'package:postgram/features/story_highlights/models/story_highlight_model.dart';
import 'package:postgram/features/story_highlights/repositories/story_highlight_repository.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// New Highlight Screen matching a (31).png
/// Displays selected stories row, story selection grid with dates,
/// and bottom sheet for Highlight Details (name, cover image, create highlight).
class NewHighlightScreen extends ConsumerStatefulWidget {
  const NewHighlightScreen({
    super.key,
    this.highlightId,
    this.initialStoryIds = const [],
  });

  final String? highlightId;
  final List<String> initialStoryIds;

  @override
  ConsumerState<NewHighlightScreen> createState() => _NewHighlightScreenState();
}

class _NewHighlightScreenState extends ConsumerState<NewHighlightScreen> {
  final TextEditingController _nameController = TextEditingController();
  bool _saving = false;

  List<_HighlightCandidate> _allStories = const [];
  final Set<String> _selectedIds = {};
  StoryHighlightModel? _editingHighlight;
  String? _selectedCoverStoryId;
  String? _coverImageUrl;
  bool _coverSelectionChanged = false;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadStories();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _loadStories() async {
    try {
      final uid = ref.read(authRepositoryProvider).currentUser?.uid;
      if (uid == null) {
        if (mounted) context.go('/login');
        return;
      }
      final isEditing = widget.highlightId != null;
      final storyRepository = ref.read(storiesRepositoryProvider);
      final highlightRepository = ref.read(storyHighlightRepositoryProvider);
      final stories = isEditing || widget.initialStoryIds.isNotEmpty
          ? await storyRepository.getOwnStories(uid)
          : await storyRepository.getCurrentUserStories(uid);
      final existing = isEditing
          ? await highlightRepository.getHighlight(widget.highlightId!)
          : null;
      if (isEditing && (existing == null || existing.userId != uid)) {
        throw StateError('This highlight is unavailable for editing.');
      }
      if (!mounted) return;
      setState(() {
        _editingHighlight = existing;
        _allStories = stories
            .where((story) =>
                (isEditing ||
                    !story.isExpired ||
                    widget.initialStoryIds.contains(story.id)) &&
                story.mediaUrl.isNotEmpty)
            .map((story) => _HighlightCandidate(
                  id: story.id,
                  dateLabel: '${story.createdAt.month}/${story.createdAt.day}',
                  imageUrl: story.mediaUrl,
                  isVideo: story.mediaType.name == 'video',
                ))
            .toList();
        if (existing != null) {
          _nameController.text = existing.displayTitle;
          _selectedIds
            ..clear()
            ..addAll(existing.storyIds.isEmpty
                ? [existing.storyId]
                : existing.storyIds);
          _selectedIds.removeWhere(
            (id) => !_allStories.any((story) => story.id == id),
          );
          _selectedCoverStoryId = existing.storyIds.isEmpty
              ? existing.storyId
              : existing.storyIds.first;
          _coverImageUrl = existing.coverImageUrl;
        } else if (widget.initialStoryIds.isNotEmpty) {
          _selectedIds
            ..clear()
            ..addAll(widget.initialStoryIds.where(
              (id) => _allStories.any((story) => story.id == id),
            ));
          _selectedCoverStoryId = _selectedIds.firstOrNull;
        }
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = '$error';
        _loading = false;
      });
    }
  }

  Widget _selectedStoryItem(_HighlightCandidate item, {Key? key}) {
    const purple = Color(0xFF7C3AED);
    return Container(
      key: key,
      margin: const EdgeInsets.only(right: 12),
      width: 86,
      child: Column(
        children: [
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: item.id == _selectedCoverStoryId
                    ? purple
                    : purple.withValues(alpha: 0.45),
                width: item.id == _selectedCoverStoryId ? 2.5 : 1,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.network(
                    item.imageUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const ColoredBox(
                      color: Color(0xFFEDE9FE),
                      child: Icon(Icons.image_not_supported_outlined),
                    ),
                  ),
                  if (item.isVideo)
                    const Center(
                      child: Icon(Icons.play_circle_fill,
                          color: Colors.white, size: 28),
                    ),
                  if (item.id == _selectedCoverStoryId)
                    const Positioned(
                      top: 4,
                      right: 4,
                      child: Icon(Icons.star, color: Colors.white, size: 16),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            item.dateLabel,
            style: TextStyle(color: context.palette.textSecondary, fontSize: 11),
          ),
        ],
      ),
    );
  }

  void _reorderSelectedStories(int oldIndex, int newIndex) {
    if (newIndex > oldIndex) newIndex -= 1;
    final ordered = _selectedIds.toList();
    final moved = ordered.removeAt(oldIndex);
    ordered.insert(newIndex, moved);
    setState(() {
      _selectedIds
        ..clear()
        ..addAll(ordered);
    });
  }

  void _toggleStory(String id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
        if (_selectedCoverStoryId == id) {
          _selectedCoverStoryId =
              _selectedIds.isEmpty ? null : _selectedIds.first;
          final coverCandidates = _allStories
              .where((story) => story.id == _selectedCoverStoryId)
              .toList();
          _coverImageUrl =
              coverCandidates.isEmpty ? null : coverCandidates.first.imageUrl;
          _coverSelectionChanged = true;
        }
      } else {
        _selectedIds.add(id);
        if (_selectedCoverStoryId == null) {
          _selectedCoverStoryId = id;
          _coverImageUrl =
              _allStories.where((story) => story.id == id).first.imageUrl;
          _coverSelectionChanged = true;
        }
      }
    });
  }

  Future<void> _chooseCover() async {
    final storiesById = {for (final story in _allStories) story.id: story};
    final selectedStories = _selectedIds
        .map((id) => storiesById[id])
        .whereType<_HighlightCandidate>()
        .toList();
    if (selectedStories.isEmpty) return;

    final selectedId = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const ListTile(title: Text('Choose a cover story')),
            for (final story in selectedStories)
              ListTile(
                leading: story.isVideo
                    ? const CircleAvatar(child: Icon(Icons.play_arrow))
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.network(
                          story.imageUrl,
                          width: 42,
                          height: 42,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const Icon(Icons.image),
                        ),
                      ),
                title: Text('Story from ${story.dateLabel}'),
                trailing: story.id == _selectedCoverStoryId
                    ? const Icon(Icons.check_circle, color: Color(0xFF7C3AED))
                    : null,
                onTap: () => Navigator.of(sheetContext).pop(story.id),
              ),
          ],
        ),
      ),
    );
    if (selectedId == null || !mounted) return;
    setState(() {
      _selectedCoverStoryId = selectedId;
      _coverImageUrl = selectedStories
          .firstWhere((story) => story.id == selectedId)
          .imageUrl;
      _coverSelectionChanged = true;
    });
  }

  Future<void> _createHighlight() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Give your highlight a name.')),
      );
      return;
    }
    if (_selectedIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select at least one story.')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final storiesById = {for (final story in _allStories) story.id: story};
      final selectedStories = _selectedIds
          .map((id) => storiesById[id])
          .whereType<_HighlightCandidate>()
          .toList();
      final cover = selectedStories.firstWhere(
        (story) => story.id == _selectedCoverStoryId,
        orElse: () => selectedStories.first,
      );
      final highlightRepository = ref.read(storyHighlightRepositoryProvider);
      final existing = _editingHighlight;
      if (existing != null) {
        await highlightRepository.updateHighlight(
          existing.copyWith(
            title: name,
            category: name,
            storyId: selectedStories.first.id,
            storyIds: selectedStories.map((story) => story.id).toList(),
            coverImageUrl: _coverSelectionChanged
                ? (cover.isVideo ? null : cover.imageUrl)
                : existing.coverImageUrl,
            updatedAt: DateTime.now(),
          ),
        );
      } else {
        await highlightRepository.createHighlight(
          storyId: selectedStories.first.id,
          storyIds: selectedStories.map((story) => story.id).toList(),
          title: name,
          category: name,
          coverImageUrl: cover.isVideo ? null : cover.imageUrl,
        );
      }
      if (!mounted) return;
      context.pop(true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not create highlight: $error')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const purplePrimary = Color(0xFF7C3AED);
    final storiesById = {for (final story in _allStories) story.id: story};
    final selectedStories = _selectedIds
        .map((id) => storiesById[id])
        .whereType<_HighlightCandidate>()
        .toList();
    final selectedCover = selectedStories.isEmpty
        ? null
        : selectedStories.any((story) => story.id == _selectedCoverStoryId)
            ? selectedStories
                .firstWhere((story) => story.id == _selectedCoverStoryId)
            : selectedStories.first;

    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.surface,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: context.palette.textPrimary),
          onPressed: () => Navigator.of(context).canPop()
              ? Navigator.of(context).pop()
              : context.go('/highlights'),
        ),
        title: AppBarTitleWithLogo(child: Text(
          _editingHighlight == null ? 'New Highlight' : 'Edit Highlight',
          style: TextStyle(
            color: context.palette.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        )),
        actions: [
          TextButton(
            onPressed: _selectedIds.isEmpty ? null : _createHighlight,
            child: Text(
              _editingHighlight == null ? 'Next' : 'Save',
              style: const TextStyle(
                color: purplePrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Could not load stories: $_error',
                            textAlign: TextAlign.center),
                        TextButton(
                            onPressed: _loadStories,
                            child: const Text('Retry')),
                      ],
                    ),
                  ),
                )
              : _allStories.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.auto_awesome_outlined, size: 42),
                            const SizedBox(height: 12),
                            const Text('No active stories to highlight'),
                            const SizedBox(height: 6),
                            const Text(
                              'Stories you have shared will appear here until they expire.',
                              textAlign: TextAlign.center,
                            ),
                            TextButton(
                                onPressed: () => context.go('/stories/create'),
                                child: const Text('Create a Story')),
                          ],
                        ),
                      ),
                    )
                  : Stack(
                      children: [
                        SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 280),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Selected Stories Header
                              Text(
                                '${selectedStories.length} Selected Stories',
                                style: const TextStyle(
                                  color: Color(0xFF6B46C1),
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 10),

                              // Selected story order
                              SizedBox(
                                height: 110,
                                child: widget.highlightId == null
                                    ? ListView.builder(
                                        scrollDirection: Axis.horizontal,
                                        itemCount: selectedStories.length,
                                        itemBuilder: (context, index) =>
                                            _selectedStoryItem(
                                                selectedStories[index]),
                                      )
                                    : ReorderableListView.builder(
                                        scrollDirection: Axis.horizontal,
                                        itemCount: selectedStories.length,
                                        onReorder: _reorderSelectedStories,
                                        itemBuilder: (context, index) =>
                                            _selectedStoryItem(
                                          selectedStories[index],
                                          key: ValueKey(
                                              selectedStories[index].id),
                                        ),
                                      ),
                              ),
                              if (_editingHighlight != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  'Hold and drag a story to change its order.',
                                  style: TextStyle(
                                    color: context.palette.textSecondary,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 14),

                              // Main 3-Column Stories Grid
                              GridView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: _allStories.length,
                                gridDelegate:
                                    const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 3,
                                  crossAxisSpacing: 10,
                                  mainAxisSpacing: 10,
                                  childAspectRatio: 0.9,
                                ),
                                itemBuilder: (context, index) {
                                  final item = _allStories[index];
                                  final isSelected =
                                      _selectedIds.contains(item.id);

                                  return GestureDetector(
                                    onTap: () => _toggleStory(item.id),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(14),
                                        border: isSelected
                                            ? Border.all(
                                                color: purplePrimary, width: 2)
                                            : Border.all(
                                                color: Colors.transparent),
                                      ),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(12),
                                        child: Stack(
                                          fit: StackFit.expand,
                                          children: [
                                            Image.network(item.imageUrl,
                                                fit: BoxFit.cover),
                                            Container(
                                              decoration: BoxDecoration(
                                                gradient: LinearGradient(
                                                  begin: Alignment.topCenter,
                                                  end: Alignment.bottomCenter,
                                                  colors: [
                                                    Colors.transparent,
                                                    Colors.black
                                                        .withValues(alpha: 0.6),
                                                  ],
                                                ),
                                              ),
                                            ),
                                            Positioned(
                                              top: 6,
                                              left: 6,
                                              child: Text(
                                                item.dateLabel,
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                  shadows: [
                                                    Shadow(
                                                        color: context.palette.textSecondary,
                                                        blurRadius: 4)
                                                  ],
                                                ),
                                              ),
                                            ),
                                            if (isSelected)
                                              Positioned(
                                                top: 6,
                                                right: 6,
                                                child: Container(
                                                  padding:
                                                      const EdgeInsets.all(2),
                                                  decoration:
                                                      const BoxDecoration(
                                                    color: purplePrimary,
                                                    shape: BoxShape.circle,
                                                  ),
                                                  child: const Icon(Icons.check,
                                                      color: Colors.white,
                                                      size: 12),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),

                        // Bottom Sheet: Highlight Details
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                            decoration: BoxDecoration(
                              color: context.palette.surface,
                              borderRadius: const BorderRadius.only(
                                topLeft: Radius.circular(26),
                                topRight: Radius.circular(26),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.1),
                                  blurRadius: 20,
                                  offset: const Offset(0, -6),
                                ),
                              ],
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Highlight Details',
                                  style: TextStyle(
                                    color: context.palette.textPrimary,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 14),

                                const Text(
                                  'Highlight Name',
                                  style: TextStyle(
                                    color: Color(0xFF4B5563),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 6),

                                // Name Input Box
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF3F0FA),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: TextField(
                                          controller: _nameController,
                                          style: TextStyle(
                                              fontSize: 14,
                                              color: context.palette.textPrimary),
                                          decoration: InputDecoration(
                                            hintText:
                                                'Give your highlight a name',
                                            hintStyle: TextStyle(
                                                color: context.palette.textMuted,
                                                fontSize: 13),
                                            border: InputBorder.none,
                                            isDense: true,
                                          ),
                                        ),
                                      ),
                                      Icon(Icons.person,
                                          color: context.palette.textSecondary, size: 20),
                                    ],
                                  ),
                                ),

                                const SizedBox(height: 14),

                                const Text(
                                  'Cover Image',
                                  style: TextStyle(
                                    color: Color(0xFF4B5563),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 8),

                                Row(
                                  children: [
                                    Container(
                                      width: 58,
                                      height: 58,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                            color: purplePrimary, width: 2.5),
                                      ),
                                      child: ClipOval(
                                        child: (_coverSelectionChanged
                                                ? selectedCover?.isVideo == true
                                                : _coverImageUrl == null &&
                                                    selectedCover?.isVideo ==
                                                        true)
                                            ? const ColoredBox(
                                                color: Color(0xFFEDE9FE),
                                                child: Icon(
                                                  Icons.play_circle_outline,
                                                  color: purplePrimary,
                                                ),
                                              )
                                            : Image.network(
                                                _coverImageUrl ??
                                                    selectedCover?.imageUrl ??
                                                    _allStories.first.imageUrl,
                                                fit: BoxFit.cover,
                                                errorBuilder: (_, __, ___) =>
                                                    const ColoredBox(
                                                  color: Color(0xFFEDE9FE),
                                                  child: Icon(Icons.image),
                                                ),
                                              ),
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        InkWell(
                                          borderRadius:
                                              BorderRadius.circular(20),
                                          onTap: _chooseCover,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 14, vertical: 6),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFEDE9FE),
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                            ),
                                            child: const Row(
                                              children: [
                                                Icon(Icons.image_outlined,
                                                    color: purplePrimary,
                                                    size: 16),
                                                SizedBox(width: 6),
                                                Text(
                                                  'Edit Cover',
                                                  style: TextStyle(
                                                    color: purplePrimary,
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${selectedStories.length} Stories Selected >',
                                          style: TextStyle(
                                              color: context.palette.textMuted,
                                              fontSize: 11),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),

                                const SizedBox(height: 18),

                                // Create Highlight Button
                                SizedBox(
                                  width: double.infinity,
                                  height: 50,
                                  child: ElevatedButton(
                                    onPressed:
                                        _saving ? null : _createHighlight,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: purplePrimary,
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(25),
                                      ),
                                      elevation: 4,
                                    ),
                                    child: Text(
                                      _saving
                                          ? (_editingHighlight == null
                                              ? 'Creating...'
                                              : 'Saving...')
                                          : (_editingHighlight == null
                                              ? 'Create Highlight'
                                              : 'Save Changes'),
                                      style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
    );
  }
}

class _HighlightCandidate {
  final String id;
  final String dateLabel;
  final String imageUrl;
  final bool isVideo;

  _HighlightCandidate({
    required this.id,
    required this.dateLabel,
    required this.imageUrl,
    this.isVideo = false,
  });
}
