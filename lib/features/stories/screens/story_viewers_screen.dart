import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/followers/repositories/follow_repository.dart';
import 'package:postgram/features/stories/repositories/stories_repository.dart';
import 'package:postgram/shared/models/story_model.dart';
import '../models/story_viewer_model.dart' show StoryWithViewers;

/// Story viewers are resolved from the story's viewerUids and current user
/// profiles. The legacy `story` argument remains accepted for deep links.
class StoryViewersScreen extends ConsumerStatefulWidget {
  const StoryViewersScreen({super.key, this.story, this.storyId});

  final StoryWithViewers? story;
  final String? storyId;

  @override
  ConsumerState<StoryViewersScreen> createState() => _StoryViewersScreenState();
}

class _StoryViewersScreenState extends ConsumerState<StoryViewersScreen> {
  static const _background = Color(0xFF0F0E17);
  static const _surface = Color(0xFF1B1926);
  static const _accent = Color(0xFF7C3AED);

  final _search = TextEditingController();
  late Future<List<StoryModel>> _storiesFuture;
  Future<List<Map<String, dynamic>>>? _viewersFuture;
  String? _viewersForStoryId;
  String? _selectedStoryId;
  String _query = '';
  String _viewerFilter = 'all';

  @override
  void initState() {
    super.initState();
    _search.addListener(_searchChanged);
    _storiesFuture = _loadStories();
  }

  Future<List<StoryModel>> _loadStories() {
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null || uid.isEmpty) return Future.value([]);
    return ref.read(storiesRepositoryProvider).getOwnStories(uid);
  }

  void _searchChanged() =>
      setState(() => _query = _search.text.trim().toLowerCase());

  @override
  void dispose() {
    _search.removeListener(_searchChanged);
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _background,
    appBar: AppBar(
      backgroundColor: _background,
      elevation: 0,
      title: AppBarTitleWithLogo(
        child: const Text(
          'Story Viewers',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
      ),
      centerTitle: true,
      iconTheme: const IconThemeData(color: Colors.white),
    ),
    body: FutureBuilder<List<StoryModel>>(
      future: _storiesFuture,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _message('Stories could not be loaded.');
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator(color: _accent));
        }
        final stories = snapshot.data!;
        if (stories.isEmpty) {
          return _message(
            'Your stories will appear here after you publish one.',
          );
        }
        final selectedId = _selectedStoryId ?? widget.storyId;
        final selected =
            stories.where((story) => story.id == selectedId).firstOrNull ??
            stories.first;
        if (_viewersForStoryId != selected.id) {
          _viewersForStoryId = selected.id;
          _viewersFuture = _loadViewers(selected.id);
        }
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Row(
                children: [
                  Expanded(
                    child: _statChip(
                      Icons.visibility_outlined,
                      '${selected.viewerUids.length}',
                      'Views',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _statChip(
                      selected.mediaType == StoryMediaType.video
                          ? Icons.videocam_outlined
                          : Icons.photo_outlined,
                      selected.mediaType == StoryMediaType.video
                          ? 'Video'
                          : 'Photo',
                      'Format',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _statChip(
                      Icons.people_outline,
                      selected.audience == 'closeFriends'
                          ? 'Close'
                          : selected.audience == 'followers'
                              ? 'Followers'
                              : selected.audience == 'custom'
                                  ? 'Custom'
                                  : 'Everyone',
                      'Audience',
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 112,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                scrollDirection: Axis.horizontal,
                itemCount: stories.length,
                separatorBuilder: (_, __) => const SizedBox(width: 9),
                itemBuilder: (context, index) {
                  final story = stories[index];
                  final isSelected = story.id == selected.id;
                  return InkWell(
                    onTap: () => setState(() {
                      _selectedStoryId = story.id;
                      _viewersForStoryId = null;
                    }),
                    child: SizedBox(
                      width: 68,
                      child: Column(
                        children: [
                          Container(
                            width: 62,
                            height: 76,
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(
                                color: isSelected ? _accent : Colors.white24,
                                width: isSelected ? 2 : 1,
                              ),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: CachedNetworkImage(
                                imageUrl: story.mediaUrl,
                                fit: BoxFit.cover,
                                errorWidget: (_, __, ___) => const ColoredBox(
                                  color: _surface,
                                  child: Icon(
                                    Icons.broken_image_outlined,
                                    color: Colors.white38,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${story.createdAt.month}/${story.createdAt.day}',
                            style: TextStyle(
                              color: isSelected ? Colors.white : Colors.white54,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: CachedNetworkImage(
                      imageUrl: selected.mediaUrl,
                      width: 54,
                      height: 68,
                      fit: BoxFit.cover,
                      errorWidget: (_, __, ___) => const SizedBox(
                        width: 54,
                        height: 68,
                        child: ColoredBox(
                          color: _surface,
                          child: Icon(
                            Icons.image_outlined,
                            color: Colors.white38,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          selected.caption?.isNotEmpty == true
                              ? selected.caption!
                              : 'Your story',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _timeLabel(selected.createdAt),
                          style: const TextStyle(
                            color: Colors.white54,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  FutureBuilder<List<Map<String, dynamic>>>(
                    future: _viewersFuture,
                    builder: (context, viewers) => Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text(
                          'Unique viewers',
                          style: TextStyle(color: Colors.white54, fontSize: 10),
                        ),
                        Text(
                          '${viewers.data?.length ?? selected.viewerUids.length}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _search,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        hintText: 'Search viewers...',
                        hintStyle: const TextStyle(color: Colors.white54),
                        prefixIcon: const Icon(
                          Icons.search,
                          color: Colors.white54,
                        ),
                        filled: true,
                        fillColor: _surface,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    tooltip: 'Filter viewers',
                    onPressed: _chooseViewerFilter,
                    style: IconButton.styleFrom(
                      backgroundColor: _viewerFilter == 'all'
                          ? _surface
                          : _accent.withValues(alpha: .35),
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.tune_rounded),
                  ),
                ],
              ),
            ),
            Expanded(
              child: FutureBuilder<List<Map<String, dynamic>>>(
                future: _viewersFuture,
                builder: (context, viewersSnapshot) {
                  if (viewersSnapshot.hasError) {
                    return _message('Viewer list could not be loaded.');
                  }
                  if (!viewersSnapshot.hasData) {
                    return const Center(
                      child: CircularProgressIndicator(color: _accent),
                    );
                  }
                  final viewers = viewersSnapshot.data!.where((viewer) {
                    final name =
                        (viewer['displayName'] ??
                                viewer['name'] ??
                                viewer['username'] ??
                                viewer['uid'])
                            .toString()
                            .toLowerCase();
                    final isFollowing = viewer['isFollowing'] == true;
                    final matchesFilter =
                        _viewerFilter == 'all' ||
                        (_viewerFilter == 'following' && isFollowing) ||
                        (_viewerFilter == 'notFollowing' && !isFollowing);
                    return name.contains(_query) && matchesFilter;
                  }).toList();
                  if (viewers.isEmpty) {
                    return _message(
                      _query.isEmpty
                          ? 'No one has viewed this story yet.'
                          : 'No viewers match your search.',
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                    itemCount: viewers.length,
                    separatorBuilder: (_, __) =>
                        const Divider(color: Colors.white12, height: 1),
                    itemBuilder: (context, index) {
                      final viewer = viewers[index];
                      final uid = (viewer['uid'] ?? '').toString();
                      final name =
                          (viewer['displayName'] ??
                                  viewer['name'] ??
                                  viewer['username'] ??
                                  uid)
                              .toString();
                      final photo =
                          (viewer['photoURL'] ?? viewer['photoUrl'] ?? '')
                              .toString();
                      final currentUid = ref
                          .read(authRepositoryProvider)
                          .currentUser
                          ?.uid;
                      final isSelf = uid == currentUid;
                      final isFollowing = viewer['isFollowing'] == true;
                      return ListTile(
                        onTap: uid.isEmpty
                            ? null
                            : () => context.push('/profile/$uid'),
                        contentPadding: const EdgeInsets.symmetric(vertical: 3),
                        leading: CircleAvatar(
                          backgroundColor: const Color(0xFF33254E),
                          backgroundImage: photo.isEmpty
                              ? null
                              : CachedNetworkImageProvider(photo),
                          child: photo.isNotEmpty
                              ? null
                              : Text(
                                  name.isEmpty ? '?' : name[0].toUpperCase(),
                                  style: const TextStyle(color: Colors.white),
                                ),
                        ),
                        title: Text(
                          name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        trailing: isSelf
                            ? null
                            : Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: isFollowing
                                      ? _surface
                                      : _accent.withValues(alpha: .18),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: isFollowing
                                        ? Colors.white12
                                        : _accent.withValues(alpha: .7),
                                  ),
                                ),
                                child: Text(
                                  isFollowing ? 'Following' : 'Not following',
                                  style: TextStyle(
                                    color: isFollowing
                                        ? Colors.white70
                                        : const Color(0xFFD2BFFF),
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        );
      },
    ),
  );

  Future<List<Map<String, dynamic>>> _loadViewers(String storyId) async {
    final viewers = await ref
        .read(storiesRepositoryProvider)
        .getStoryViewers(storyId);
    final currentUid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (currentUid == null || currentUid.isEmpty) return viewers;
    final following = await Future.wait(
      viewers.map((viewer) {
        final uid = (viewer['uid'] ?? '').toString();
        if (uid.isEmpty || uid == currentUid) return Future.value(false);
        return ref.read(followRepositoryProvider).isFollowing(currentUid, uid);
      }),
    );
    return List<Map<String, dynamic>>.generate(
      viewers.length,
      (index) => {...viewers[index], 'isFollowing': following[index]},
    );
  }

  Future<void> _chooseViewerFilter() async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: _surface,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _filterOption(context, 'all', 'All viewers'),
            _filterOption(context, 'following', 'Following'),
            _filterOption(context, 'notFollowing', 'Not following'),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
    if (selected != null && mounted) {
      setState(() => _viewerFilter = selected);
    }
  }

  Widget _filterOption(BuildContext context, String value, String label) =>
      ListTile(
        title: Text(label, style: const TextStyle(color: Colors.white)),
        trailing: _viewerFilter == value
            ? const Icon(Icons.check_rounded, color: Color(0xFFA78BFA))
            : null,
        onTap: () => Navigator.of(context).pop(value),
      );

  Widget _statChip(IconData icon, String value, String label) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: _surface,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: _accent, size: 16),
        const SizedBox(width: 6),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              label,
              style: const TextStyle(color: Colors.white54, fontSize: 9.5),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _message(String message) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.white60),
      ),
    ),
  );

  String _timeLabel(DateTime date) {
    final difference = DateTime.now().difference(date);
    if (difference.inMinutes < 1) return 'Just now';
    if (difference.inHours < 1) return '${difference.inMinutes}m ago';
    if (difference.inDays < 1) return '${difference.inHours}h ago';
    return '${date.month}/${date.day}/${date.year}';
  }
}
