import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/bookmarks/repositories/bookmark_repository.dart';
import 'package:postgram/features/collections/repositories/collections_repository.dart';
import 'package:postgram/features/reels/models/reel_model.dart';
import 'package:postgram/features/reels/providers/reel_providers.dart';
import 'package:postgram/features/reels/repositories/reel_repository.dart';
import 'package:postgram/shared/models/post_model.dart';
import 'package:postgram/shared/utils/share_utils.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Bookmarks Screen — the real saved posts of the signed-in user.
///
/// Saved posts stream live from `users/{uid}/bookmarks` and the posts are
/// fetched in batches. The tabs filter the saved stream, the search box
/// filters captions live, sorting can be switched between newest and oldest,
/// and every card can be un-saved, copied or filed into a collection.
class BookmarksScreen extends ConsumerStatefulWidget {
  const BookmarksScreen({super.key});

  @override
  ConsumerState<BookmarksScreen> createState() => _BookmarksScreenState();
}

class _BookmarksScreenState extends ConsumerState<BookmarksScreen> {
  final TextEditingController _searchController = TextEditingController();
  int _selectedTabIndex = 0;
  String _query = '';
  bool _newestFirst = true;

  final List<String> _tabs = [
    'All',
    'Collections',
    'Posts',
    'Reels',
    'Articles',
  ];

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      setState(() => _query = _searchController.text.trim().toLowerCase());
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<_SavedItem> _filter(List<_SavedItem> items) {
    var list = items;
    switch (_tabs[_selectedTabIndex]) {
      case 'Posts':
        list = list.where((item) => !item.isReel).toList();
        break;
      case 'Reels':
        list = list.where((item) => item.isReel).toList();
        break;
      case 'Articles':
        list = list
            .where(
              (item) =>
                  !item.isReel && (item.entry?.post?.content.length ?? 0) > 180,
            )
            .toList();
        break;
      default:
        break;
    }
    if (_query.isNotEmpty) {
      list = list.where((item) {
        if (item.isReel) {
          final reel = item.reel!;
          return reel.caption.toLowerCase().contains(_query) ||
              reel.title.toLowerCase().contains(_query) ||
              (reel.creator?.username.toLowerCase().contains(_query) ?? false) ||
              reel.hashtags.any((tag) => tag.contains(_query));
        }
        final post = item.entry?.post;
        if (post == null) return false;
        return post.content.toLowerCase().contains(_query) ||
            post.authorUsername.toLowerCase().contains(_query) ||
            post.hashtags.any((tag) => tag.contains(_query));
      }).toList();
    }
    list = [...list]
      ..sort(
        (a, b) => _newestFirst
            ? b.savedAt.compareTo(a.savedAt)
            : a.savedAt.compareTo(b.savedAt),
      );
    return list;
  }

  String _timeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inDays >= 1) return '${diff.inDays}d ago';
    if (diff.inHours >= 1) return '${diff.inHours}h ago';
    if (diff.inMinutes >= 1) return '${diff.inMinutes}m ago';
    return 'just now';
  }

  String _fmt(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return '$n';
  }

  @override
  Widget build(BuildContext context) {
    final bgDark = context.palette.background;
    final cardDark = context.palette.card;
    final purpleAccent = context.palette.brand;

    final uid = ref.watch(authRepositoryProvider).currentUser?.uid;
    final bookmarksAsync = uid == null
        ? const AsyncValue<List<BookmarkEntry>>.data([])
        : ref.watch(_bookmarksProvider(uid));
    final collectionsAsync = ref.watch(collectionsStreamProvider);
    final reelsAsync = ref.watch(savedReelsStreamProvider);

    return Scaffold(
      backgroundColor: bgDark,
      body: SafeArea(
        child: Column(
          children: [
            // Top Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      'Bookmarks',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.palette.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: Icon(
                      Icons.swap_vert_rounded,
                      color: context.palette.textSecondary,
                      size: 22,
                    ),
                    tooltip: _newestFirst ? 'Newest first' : 'Oldest first',
                    onPressed: () =>
                        setState(() => _newestFirst = !_newestFirst),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.collections_bookmark_outlined,
                      color: context.palette.textSecondary,
                      size: 22,
                    ),
                    onPressed: () => context.push('/collections'),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.grid_view_rounded,
                      color: context.palette.textSecondary,
                      size: 22,
                    ),
                    tooltip: 'Saved grid',
                    onPressed: () => context.push('/saved-grid'),
                  ),
                ],
              ),
            ),

            // Search Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Container(
                height: 44,
                decoration: BoxDecoration(
                  color: context.palette.card,
                  borderRadius: BorderRadius.circular(22),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: [
                    Icon(
                      Icons.search,
                      color: context.palette.textMuted,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        style: TextStyle(
                          color: context.palette.textPrimary,
                          fontSize: 14,
                        ),
                        decoration: InputDecoration(
                          hintText: _tabs[_selectedTabIndex] == 'Collections'
                              ? 'Search collections'
                              : _tabs[_selectedTabIndex] == 'Reels'
                              ? 'Search saved reels'
                              : 'Search saved posts',
                          hintStyle: TextStyle(
                            color: context.palette.textSecondary,
                            fontSize: 14,
                          ),
                          border: InputBorder.none,
                          isDense: true,
                        ),
                      ),
                    ),
                    if (_query.isNotEmpty)
                      IconButton(
                        icon: Icon(
                          Icons.close_rounded,
                          color: context.palette.textSecondary,
                          size: 18,
                        ),
                        onPressed: () => _searchController.clear(),
                      ),
                  ],
                ),
              ),
            ),

            // Tabs Row
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: List.generate(_tabs.length, (index) {
                    final tab = _tabs[index];
                    final isSelected = _selectedTabIndex == index;
                    return GestureDetector(
                      onTap: () => setState(() => _selectedTabIndex = index),
                      child: Container(
                        margin: const EdgeInsets.only(right: 18),
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(
                              color: isSelected
                                  ? purpleAccent
                                  : Colors.transparent,
                              width: 2.5,
                            ),
                          ),
                        ),
                        child: Text(
                          tab,
                          style: TextStyle(
                            color: isSelected
                                ? context.palette.onBrand
                                : context.palette.textSecondary,
                            fontSize: 14,
                            fontWeight: isSelected
                                ? FontWeight.bold
                                : FontWeight.w500,
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),
            ),

            // Saved Posts List (real)
            Expanded(
              child: bookmarksAsync.when(
                loading: () => Center(
                  child: CircularProgressIndicator(color: purpleAccent),
                ),
                error: (e, _) => _BookmarksError(
                  onRetry: () => uid != null
                      ? ref.invalidate(_bookmarksProvider(uid))
                      : null,
                ),
                data: (entries) {
                  if (_tabs[_selectedTabIndex] == 'Collections') {
                    return collectionsAsync.when(
                      loading: () => Center(
                        child: CircularProgressIndicator(color: purpleAccent),
                      ),
                      error: (_, __) => _BookmarksError(
                        onRetry: () =>
                            ref.invalidate(collectionsStreamProvider),
                      ),
                      data: (collections) {
                        final filtered = _query.isEmpty
                            ? collections
                            : collections
                                  .where(
                                    (collection) => collection.name
                                        .toLowerCase()
                                        .contains(_query),
                                  )
                                  .toList();
                        if (filtered.isEmpty) {
                          return _CollectionsEmpty(
                            onCreate: () => context.push('/collections/new'),
                          );
                        }
                        return GridView.builder(
                          padding: const EdgeInsets.all(16),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                crossAxisSpacing: 12,
                                mainAxisSpacing: 12,
                                childAspectRatio: 1.15,
                              ),
                          itemCount: filtered.length + 1,
                          itemBuilder: (context, index) {
                            if (index == filtered.length) {
                              return _CreateCollectionTile(
                                onTap: () => context.push('/collections/new'),
                              );
                            }
                            final collection = filtered[index];
                            return _CollectionBookmarkTile(
                              collection: collection,
                              onTap: () => context.push(
                                '/collections/detail',
                                extra: {
                                  'id': collection.id,
                                  'ownerId': collection.ownerId,
                                },
                              ),
                            );
                          },
                        );
                      },
                    );
                  }

                  final savedReels =
                      reelsAsync.valueOrNull ?? const <SavedReel>[];
                  final items = <_SavedItem>[
                    for (final entry in entries) _SavedItem.post(entry),
                    for (final saved in savedReels)
                      _SavedItem.reel(saved.reel, saved.savedAt),
                  ];
                  final availablePosts = entries
                      .where((e) => e.isAvailable)
                      .length;
                  final totalSaved = availablePosts + savedReels.length;
                  final list = _filter(items);
                  if (list.isEmpty) {
                    return _BookmarksEmpty(
                      hasQuery: _query.isNotEmpty,
                      onExplore: () => context.go('/home'),
                    );
                  }
                  return RefreshIndicator(
                    color: purpleAccent,
                    backgroundColor: cardDark,
                    onRefresh: () async {
                      if (uid != null) {
                        ref.invalidate(_bookmarksProvider(uid));
                        await ref.read(_bookmarksProvider(uid).future);
                      }
                      ref.invalidate(savedReelsStreamProvider);
                    },
                    child: ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      itemCount: list.length + 1,
                      separatorBuilder: (_, __) => const SizedBox(height: 14),
                      itemBuilder: (context, index) {
                        if (index == 0) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(
                              '$totalSaved saved • $availablePosts posts • '
                              '${savedReels.length} reels',
                              style: TextStyle(
                                color: context.palette.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          );
                        }
                        final item = list[index - 1];
                        if (item.isReel) {
                          return _ReelBookmarkCard(
                            reel: item.reel!,
                            savedAt: item.savedAt,
                            timeAgo: _timeAgo,
                            formatCount: _fmt,
                            onOpen: () => context.push('/reels/${item.reel!.id}'),
                            onUnsave: () => _unsaveReel(item.reel!),
                          );
                        }
                        final entry = item.entry!;
                        final post = entry.post;
                        if (post == null) {
                          return _RemovedPostTile(
                            savedAt: entry.savedAt,
                            onRemove: () => _unsave(entry.postId),
                          );
                        }
                        return _BookmarkCard(
                          post: post,
                          savedAt: entry.savedAt,
                          timeAgo: _timeAgo,
                          formatCount: _fmt,
                          onOpen: () => context.push('/post/${post.id}'),
                          onUnsave: () => _unsave(entry.postId),
                          onCopy: () {
                            copyShareLink(context, '/post/${post.id}');
                          },
                          onAddToCollection: () => _addToCollection(post),
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Removes a saved post and offers an undo action.
  Future<void> _unsave(String postId) async {
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null) return;
    final repository = ref.read(bookmarkRepositoryProvider);
    try {
      await repository.unsavePost(uid, postId);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: const Text('Removed from saved'),
            action: SnackBarAction(
              label: 'Undo',
              onPressed: () => repository.savePost(uid, postId),
            ),
          ),
        );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not remove. Try again.')),
      );
    }
  }

  /// Removes a saved reel (toggles `reel_saves` off) and offers an undo.
  Future<void> _unsaveReel(ReelModel reel) async {
    final repository = ref.read(reelRepositoryProvider);
    try {
      await repository.saveReel(reel.id);
      ref.invalidate(savedReelsStreamProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: const Text('Removed from saved'),
            action: SnackBarAction(
              label: 'Undo',
              onPressed: () async {
                await repository.saveReel(reel.id);
                ref.invalidate(savedReelsStreamProvider);
              },
            ),
          ),
        );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not remove. Try again.')),
      );
    }
  }

  /// Files a saved post into one of the user's collections.
  Future<void> _addToCollection(PostModel post) async {
    final collections = await ref.read(collectionsStreamProvider.future);
    if (!mounted) return;
    if (collections.isEmpty) {
      await context.push('/collections/new');
      return;
    }
    await showModalBottomSheet(
      context: context,
      backgroundColor: context.palette.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            Text(
              'Add to collection',
              style: TextStyle(
                color: context.palette.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            for (final collection in collections)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor: context.palette.border,
                  child: Icon(
                    Icons.collections_bookmark_outlined,
                    color: context.palette.link,
                    size: 18,
                  ),
                ),
                title: Text(
                  collection.name,
                  style: TextStyle(
                    color: context.palette.textPrimary,
                    fontSize: 14,
                  ),
                ),
                subtitle: Text(
                  '${collection.postCount} items',
                  style: TextStyle(
                    color: context.palette.textSecondary,
                    fontSize: 11,
                  ),
                ),
                onTap: () async {
                  Navigator.of(sheetContext).pop();
                  try {
                    await ref
                        .read(collectionsRepositoryProvider)
                        .savePost(collection.id, post.id);
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Added to ${collection.name}')),
                    );
                  } catch (error) {
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Could not add to collection: $error'),
                      ),
                    );
                  }
                },
              ),
          ],
        ),
      ),
    );
  }
}

/// A single saved post rendered as a list card.
class _BookmarkCard extends StatelessWidget {
  const _BookmarkCard({
    required this.post,
    required this.savedAt,
    required this.timeAgo,
    required this.formatCount,
    required this.onOpen,
    required this.onUnsave,
    required this.onCopy,
    required this.onAddToCollection,
  });

  final PostModel post;
  final DateTime savedAt;
  final String Function(DateTime) timeAgo;
  final String Function(int) formatCount;
  final VoidCallback onOpen;
  final VoidCallback onUnsave;
  final VoidCallback onCopy;
  final VoidCallback onAddToCollection;

  @override
  Widget build(BuildContext context) {
    final cardDark = context.palette.card;
    final purpleAccent = context.palette.brand;
    final authorName = post.authorDisplayName.trim().isNotEmpty
        ? post.authorDisplayName.trim()
        : post.authorUsername;
    return GestureDetector(
      onTap: onOpen,
      onLongPress: () => _showActions(context),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: cardDark,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundImage: post.authorPhotoUrl != null
                      ? NetworkImage(post.authorPhotoUrl!)
                      : null,
                  child: post.authorPhotoUrl == null
                      ? const Icon(Icons.person, size: 16)
                      : null,
                ),
                const SizedBox(width: 8),
                Text(
                  authorName,
                  style: TextStyle(
                    color: context.palette.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (post.authorIsVerified) ...[
                  const SizedBox(width: 4),
                  Icon(Icons.verified, color: purpleAccent, size: 14),
                ],
                const SizedBox(width: 6),
                Text(
                  '• ${timeAgo(post.createdAt)}',
                  style: TextStyle(
                    color: context.palette.textSecondary,
                    fontSize: 12,
                  ),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: onUnsave,
                  child: const Icon(
                    Icons.bookmark,
                    color: Color(0xFFFFC107),
                    size: 20,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              post.content,
              style: TextStyle(
                color: context.palette.textPrimary,
                fontSize: 13,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 10),
            if (post.mediaUrls.length > 1)
              Row(
                children: post.mediaUrls.take(3).toList().asMap().entries.map((
                  entry,
                ) {
                  final pIndex = entry.key;
                  final url = entry.value;
                  return Expanded(
                    child: Container(
                      height: 90,
                      margin: EdgeInsets.only(right: pIndex < 2 ? 6 : 0),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        image: DecorationImage(
                          image: NetworkImage(url),
                          fit: BoxFit.cover,
                        ),
                      ),
                      child: (post.videoUrl != null && pIndex == 0)
                          ? Center(
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.5),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.play_arrow_rounded,
                                  color: Colors.white,
                                  size: 20,
                                ),
                              ),
                            )
                          : null,
                    ),
                  );
                }).toList(),
              )
            else if (post.mediaUrls.isNotEmpty || post.videoUrl != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: post.mediaUrls.isNotEmpty
                    ? Image.network(
                        post.mediaUrls.first,
                        height: 120,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          height: 120,
                          color: context.palette.border,
                          child: Icon(
                            Icons.videocam,
                            color: context.palette.textMuted,
                            size: 40,
                          ),
                        ),
                      )
                    : Container(
                        height: 120,
                        color: context.palette.border,
                        child: Icon(
                          Icons.videocam,
                          color: context.palette.textMuted,
                          size: 40,
                        ),
                      ),
              ),
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(Icons.favorite, color: context.palette.link, size: 16),
                const SizedBox(width: 4),
                Text(
                  formatCount(post.likesCount),
                  style: TextStyle(
                    color: context.palette.textSecondary,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(width: 14),
                Icon(
                  Icons.chat_bubble_outline,
                  color: context.palette.textSecondary,
                  size: 16,
                ),
                const SizedBox(width: 4),
                Text(
                  formatCount(post.commentsCount),
                  style: TextStyle(
                    color: context.palette.textSecondary,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(width: 14),
                Icon(
                  Icons.repeat,
                  color: context.palette.textSecondary,
                  size: 16,
                ),
                const SizedBox(width: 4),
                Text(
                  formatCount(post.repostsCount),
                  style: TextStyle(
                    color: context.palette.textSecondary,
                    fontSize: 11,
                  ),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: onUnsave,
                  child: Icon(
                    Icons.bookmark,
                    color: context.palette.link,
                    size: 20,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  Icons.bookmark_border,
                  color: context.palette.textSecondary,
                  size: 14,
                ),
                const SizedBox(width: 4),
                Text(
                  'Saved ${timeAgo(savedAt)}',
                  style: TextStyle(
                    color: context.palette.textMuted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showActions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: context.palette.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(
                Icons.open_in_new_rounded,
                color: context.palette.link,
              ),
              title: Text(
                'Open post',
                style: TextStyle(color: context.palette.textPrimary),
              ),
              onTap: () {
                Navigator.of(sheetContext).pop();
                onOpen();
              },
            ),
            ListTile(
              leading: Icon(
                Icons.collections_bookmark_outlined,
                color: context.palette.link,
              ),
              title: Text(
                'Add to collection',
                style: TextStyle(color: context.palette.textPrimary),
              ),
              onTap: () {
                Navigator.of(sheetContext).pop();
                onAddToCollection();
              },
            ),
            ListTile(
              leading: Icon(Icons.link_rounded, color: context.palette.link),
              title: Text(
                'Copy link',
                style: TextStyle(color: context.palette.textPrimary),
              ),
              onTap: () {
                Navigator.of(sheetContext).pop();
                onCopy();
              },
            ),
            ListTile(
              leading: Icon(
                Icons.bookmark_remove_outlined,
                color: context.palette.negative,
              ),
              title: Text(
                'Remove from saved',
                style: TextStyle(color: context.palette.negative),
              ),
              onTap: () {
                Navigator.of(sheetContext).pop();
                onUnsave();
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// A bookmark whose post was deleted by its author.
class _RemovedPostTile extends StatelessWidget {
  const _RemovedPostTile({required this.savedAt, required this.onRemove});

  final DateTime savedAt;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.palette.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.palette.border),
      ),
      child: Row(
        children: [
          Icon(
            Icons.delete_outline_rounded,
            color: context.palette.textSecondary,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'This post is no longer available',
              style: TextStyle(
                color: context.palette.textMuted,
                fontSize: 12.5,
              ),
            ),
          ),
          TextButton(
            onPressed: onRemove,
            child: Text(
              'Remove',
              style: TextStyle(color: context.palette.link, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

/// Bookmarks stream for a user.
final _bookmarksProvider = StreamProvider.autoDispose
    .family<List<BookmarkEntry>, String>((ref, uid) {
      return ref.watch(bookmarkRepositoryProvider).streamBookmarkEntries(uid);
    });

/// A unified saved item — either a saved post ([entry]) or a saved reel
/// ([reel]) — so both stream together in the bookmarks tabs.
class _SavedItem {
  _SavedItem.post(BookmarkEntry entry)
    : entry = entry,
      reel = null,
      savedAt = entry.savedAt;

  _SavedItem.reel(ReelModel reel, this.savedAt)
    : entry = null,
      reel = reel;

  final BookmarkEntry? entry;
  final ReelModel? reel;
  final DateTime savedAt;

  bool get isReel => reel != null;
}

/// A single saved reel rendered as a list card, matching the post card style.
class _ReelBookmarkCard extends StatelessWidget {
  const _ReelBookmarkCard({
    required this.reel,
    required this.savedAt,
    required this.timeAgo,
    required this.formatCount,
    required this.onOpen,
    required this.onUnsave,
  });

  final ReelModel reel;
  final DateTime savedAt;
  final String Function(DateTime) timeAgo;
  final String Function(int) formatCount;
  final VoidCallback onOpen;
  final VoidCallback onUnsave;

  @override
  Widget build(BuildContext context) {
    final creator = reel.creator;
    final authorName = (creator?.displayName?.trim().isNotEmpty ?? false)
        ? creator!.displayName!.trim()
        : (creator?.username ?? 'Reel');
    final thumb = reel.coverImageUrl ?? reel.thumbnailUrl;
    return GestureDetector(
      onTap: onOpen,
      onLongPress: () => _showActions(context),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: context.palette.card,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundImage: creator?.profileImageUrl != null
                      ? NetworkImage(creator!.profileImageUrl!)
                      : null,
                  child: creator?.profileImageUrl == null
                      ? const Icon(Icons.person, size: 16)
                      : null,
                ),
                const SizedBox(width: 8),
                Text(
                  authorName,
                  style: TextStyle(
                    color: context.palette.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '• ${timeAgo(reel.createdAt)}',
                  style: TextStyle(
                    color: context.palette.textSecondary,
                    fontSize: 12,
                  ),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: onUnsave,
                  child: const Icon(
                    Icons.bookmark,
                    color: Color(0xFFFFC107),
                    size: 20,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (reel.title.trim().isNotEmpty || reel.caption.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  reel.title.trim().isNotEmpty ? reel.title : reel.caption,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: context.palette.textPrimary,
                    fontSize: 13,
                    height: 1.35,
                  ),
                ),
              ),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                height: 150,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (thumb != null && thumb.isNotEmpty)
                      Image.network(
                        thumb,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => _thumbFallback(context),
                      )
                    else
                      _thumbFallback(context),
                    Center(
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.5),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.play_arrow_rounded,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(Icons.play_circle_outline, color: context.palette.link, size: 16),
                const SizedBox(width: 4),
                Text(
                  formatCount(reel.views),
                  style: TextStyle(
                    color: context.palette.textSecondary,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(width: 14),
                Icon(Icons.favorite, color: context.palette.link, size: 16),
                const SizedBox(width: 4),
                Text(
                  formatCount(reel.likes),
                  style: TextStyle(
                    color: context.palette.textSecondary,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(width: 14),
                Icon(
                  Icons.chat_bubble_outline,
                  color: context.palette.textSecondary,
                  size: 16,
                ),
                const SizedBox(width: 4),
                Text(
                  formatCount(reel.comments),
                  style: TextStyle(
                    color: context.palette.textSecondary,
                    fontSize: 11,
                  ),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: onUnsave,
                  child: Icon(
                    Icons.bookmark,
                    color: context.palette.link,
                    size: 20,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  Icons.bookmark_border,
                  color: context.palette.textSecondary,
                  size: 14,
                ),
                const SizedBox(width: 4),
                Text(
                  'Saved ${timeAgo(savedAt)}',
                  style: TextStyle(
                    color: context.palette.textMuted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _thumbFallback(BuildContext context) => ColoredBox(
    color: context.palette.border,
    child: Icon(
      Icons.videocam,
      color: context.palette.textMuted,
      size: 40,
    ),
  );

  void _showActions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: context.palette.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(
                Icons.open_in_new_rounded,
                color: context.palette.link,
              ),
              title: Text(
                'Open reel',
                style: TextStyle(color: context.palette.textPrimary),
              ),
              onTap: () {
                Navigator.of(sheetContext).pop();
                onOpen();
              },
            ),
            ListTile(
              leading: Icon(
                Icons.bookmark_remove_outlined,
                color: context.palette.negative,
              ),
              title: Text(
                'Remove from saved',
                style: TextStyle(color: context.palette.negative),
              ),
              onTap: () {
                Navigator.of(sheetContext).pop();
                onUnsave();
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _CollectionBookmarkTile extends StatelessWidget {
  const _CollectionBookmarkTile({
    required this.collection,
    required this.onTap,
  });

  final CollectionModel collection;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(16),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (collection.coverUrl?.isNotEmpty == true)
            Image.network(
              collection.coverUrl!,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _collectionPlaceholder(context),
            )
          else
            _collectionPlaceholder(context),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Color(0xD9000000)],
                stops: [0.35, 1],
              ),
            ),
          ),
          const Positioned(
            top: 10,
            right: 10,
            child: CircleAvatar(
              radius: 16,
              backgroundColor: Color(0xA6241F44),
              child: Icon(Icons.lock_outline, color: Colors.white, size: 17),
            ),
          ),
          Positioned(
            left: 11,
            right: 11,
            bottom: 11,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  collection.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: context.palette.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${collection.postCount} items',
                  style: TextStyle(
                    color: context.palette.textPrimary,
                    fontSize: 11,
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

class _CreateCollectionTile extends StatelessWidget {
  const _CreateCollectionTile({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: onTap,
    style: OutlinedButton.styleFrom(
      foregroundColor: context.palette.brand,
      side: BorderSide(color: context.palette.brand),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    child: const Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.add_circle_outline, size: 38),
        SizedBox(height: 8),
        Text('Create Collection', textAlign: TextAlign.center),
      ],
    ),
  );
}

class _CollectionsEmpty extends StatelessWidget {
  const _CollectionsEmpty({required this.onCreate});
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.collections_bookmark_outlined,
          color: context.palette.brand,
          size: 52,
        ),
        const SizedBox(height: 10),
        Text(
          'No collections yet',
          style: TextStyle(color: context.palette.textPrimary, fontSize: 16),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: onCreate,
          child: const Text('Create Collection'),
        ),
      ],
    ),
  );
}

Widget _collectionPlaceholder(BuildContext context) => ColoredBox(
  color: context.palette.brandSoft,
  child: Center(
    child: Icon(
      Icons.photo_library_outlined,
      color: context.palette.brand,
      size: 38,
    ),
  ),
);

class _BookmarksEmpty extends StatelessWidget {
  const _BookmarksEmpty({required this.hasQuery, required this.onExplore});

  final bool hasQuery;
  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.bookmark_border,
            size: 64,
            color: context.palette.textSecondary,
          ),
          const SizedBox(height: 12),
          Text(
            hasQuery ? 'No matching saved posts' : 'No saved posts yet',
            style: TextStyle(
              color: context.palette.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            hasQuery
                ? 'Try a different search term'
                : 'Tap the bookmark icon on any post to save it here',
            textAlign: TextAlign.center,
            style: TextStyle(color: context.palette.textMuted, fontSize: 12),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: onExplore,
            style: ElevatedButton.styleFrom(
              backgroundColor: context.palette.brand,
              foregroundColor: context.palette.onBrand,
            ),
            child: const Text('Explore posts'),
          ),
        ],
      ),
      ),
    );
  }
}

class _BookmarksError extends StatelessWidget {
  final VoidCallback? onRetry;

  const _BookmarksError({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.wifi_off, size: 56, color: context.palette.textSecondary),
          const SizedBox(height: 12),
          Text(
            'Could not load saved posts',
            style: TextStyle(color: context.palette.textPrimary),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: onRetry,
            style: ElevatedButton.styleFrom(
              backgroundColor: context.palette.brand,
              foregroundColor: context.palette.onBrand,
            ),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}
