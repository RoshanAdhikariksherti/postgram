import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/design_system/components/postgram_nav_bar.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/bookmarks/repositories/bookmark_repository.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/shared/utils/share_utils.dart';

/// Saved bookmarks grid — the real saved posts of the signed-in user.
///
/// The grid streams from `users/{uid}/bookmarks`, supports the usual filters
/// (all / posts / reels / videos), opens any post, and can un-save, copy the
/// link or file the post into a collection.
class SavedGridScreen extends ConsumerStatefulWidget {
  const SavedGridScreen({super.key});

  @override
  ConsumerState<SavedGridScreen> createState() => _SavedGridScreenState();
}

final _savedGridProvider = StreamProvider.autoDispose
    .family<List<BookmarkEntry>, String>((ref, uid) {
      return ref.watch(bookmarkRepositoryProvider).streamBookmarkEntries(uid);
    });

class _SavedGridScreenState extends ConsumerState<SavedGridScreen> {
  int _selectedTab = 0;

  final List<String> _tabs = ['All Saved', 'Posts', 'Reels', 'Videos'];

  List<BookmarkEntry> _filter(List<BookmarkEntry> entries) {
    switch (_selectedTab) {
      case 1: // Posts
        return entries
            .where(
              (entry) =>
                  entry.post?.videoUrl == null &&
                  (entry.post?.mediaUrls.isEmpty ?? true),
            )
            .toList();
      case 2: // Reels
      case 3: // Videos
        return entries.where((entry) => entry.post?.videoUrl != null).toList();
      default:
        return entries;
    }
  }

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

  @override
  Widget build(BuildContext context) {
    final uid = ref.watch(authRepositoryProvider).currentUser?.uid;
    final savedAsync = uid == null
        ? const AsyncValue<List<BookmarkEntry>>.data([])
        : ref.watch(_savedGridProvider(uid));

    return Scaffold(
      backgroundColor: context.palette.background,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            _buildHeader(context),

            // Subtitle
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Your favorite posts, all in one place.',
                  style: TextStyle(
                    fontSize: 13,
                    color: context.palette.textMuted,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 12),

            // Organize banner
            _buildOrganizeBanner(context),

            const SizedBox(height: 12),

            // Tabs
            _buildTabs(),

            const SizedBox(height: 8),

            // Grid (real)
            Expanded(
              child: savedAsync.when(
                loading: () => const Center(
                  child: CircularProgressIndicator(color: Color(0xFF8B5CF6)),
                ),
                error: (e, _) => Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.wifi_off,
                        size: 48,
                        color: context.palette.textMuted,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Could not load saved posts',
                        style: TextStyle(color: context.palette.textSecondary),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: uid != null
                            ? () => ref.invalidate(_savedGridProvider(uid))
                            : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF8B5CF6),
                          foregroundColor: Colors.white,
                        ),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
                data: (entries) {
                  final items = _filter(entries);
                  if (items.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.bookmark_border,
                            size: 56,
                            color: context.palette.textMuted,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Nothing saved yet',
                            style: TextStyle(
                              color: context.palette.textPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Saved posts will appear here',
                            style: TextStyle(
                              color: context.palette.textMuted,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 14),
                          ElevatedButton(
                            onPressed: () => context.go('/home'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF8B5CF6),
                              foregroundColor: Colors.white,
                            ),
                            child: const Text('Explore posts'),
                          ),
                        ],
                      ),
                    );
                  }
                  return RefreshIndicator(
                    color: const Color(0xFF8B5CF6),
                    backgroundColor: context.palette.surface,
                    onRefresh: () async {
                      if (uid != null) {
                        ref.invalidate(_savedGridProvider(uid));
                        await ref.read(_savedGridProvider(uid).future);
                      }
                    },
                    child: _buildGrid(items),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: const PostgramNavHost(activeIndex: 0),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
      child: Row(
        children: [
          IconButton(
            icon: Icon(
              Icons.arrow_back_rounded,
              color: context.palette.textPrimary,
              size: 24,
            ),
            onPressed: () => context.pop(),
          ),
          const Spacer(),
          Text(
            'Saved',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: context.palette.textPrimary,
            ),
          ),
          const Spacer(),
          IconButton(
            icon: Icon(
              Icons.search_rounded,
              color: context.palette.textPrimary,
              size: 24,
            ),
            onPressed: () => context.push('/bookmarks'),
          ),
        ],
      ),
    );
  }

  Widget _buildOrganizeBanner(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: GestureDetector(
        onTap: () => context.push('/collections'),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: context.palette.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: context.palette.brand.withValues(alpha: 0.3),
            ),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.bookmark_rounded,
                color: Color(0xFF8B5CF6),
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Organize your saved posts',
                  style: TextStyle(
                    color: context.palette.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right,
                color: context.palette.textMuted,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTabs() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: List.generate(_tabs.length, (index) {
          final isSelected = _selectedTab == index;
          return GestureDetector(
            onTap: () => setState(() => _selectedTab = index),
            child: Container(
              margin: const EdgeInsets.only(right: 20),
              padding: const EdgeInsets.only(bottom: 6),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: isSelected
                        ? const Color(0xFF8B5CF6)
                        : Colors.transparent,
                    width: 2.5,
                  ),
                ),
              ),
              child: Text(
                _tabs[index],
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected ? Colors.white : context.palette.textMuted,
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildGrid(List<BookmarkEntry> entries) {
    final visible = entries.where((entry) => entry.isAvailable).toList();
    return GridView.builder(
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 2),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 2,
        crossAxisSpacing: 2,
        childAspectRatio: 1,
      ),
      itemCount: visible.length,
      itemBuilder: (context, index) {
        final entry = visible[index];
        final post = entry.post!;
        final isVideo = post.videoUrl != null;
        final thumb = post.mediaUrls.isNotEmpty
            ? post.mediaUrls.first
            : (post.videoUrl ?? '');
        return GestureDetector(
          onTap: () => context.push('/post/${post.id}'),
          onLongPress: () => _showActions(context, entry),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Media thumbnail (real) with fallback gradient
              if (thumb.isNotEmpty)
                Image.network(
                  thumb,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => _fallbackTile(index),
                )
              else
                _fallbackTile(index),

              // Bookmark icon (top right)
              Positioned(
                top: 6,
                right: 6,
                child: GestureDetector(
                  onTap: () => _unsave(entry.postId),
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Icon(
                      Icons.bookmark_rounded,
                      size: 14,
                      color: const Color(0xFFFFC107),
                    ),
                  ),
                ),
              ),

              // Video play icon (center)
              if (isVideo)
                Center(
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.35),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.play_arrow_rounded,
                      color: context.palette.textPrimary,
                      size: 20,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  void _showActions(BuildContext context, BookmarkEntry entry) {
    showModalBottomSheet(
      context: context,
      backgroundColor: context.palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(
                Icons.open_in_new_rounded,
                color: Color(0xFFA78BFA),
              ),
              title: const Text(
                'Open post',
                style: TextStyle(color: Colors.white),
              ),
              onTap: () {
                Navigator.of(sheetContext).pop();
                context.push('/post/${entry.postId}');
              },
            ),
            ListTile(
              leading: const Icon(Icons.link_rounded, color: Color(0xFFA78BFA)),
              title: const Text(
                'Copy link',
                style: TextStyle(color: Colors.white),
              ),
              onTap: () {
                Navigator.of(sheetContext).pop();
                copyShareLink(context, '/post/${entry.postId}');
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.bookmark_remove_outlined,
                color: Color(0xFFF87171),
              ),
              title: const Text(
                'Remove from saved',
                style: TextStyle(color: Color(0xFFF87171)),
              ),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _unsave(entry.postId);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _fallbackTile(int index) {
    const palette = [
      Color(0xFF6366F1),
      Color(0xFFEC4899),
      Color(0xFF10B981),
      Color(0xFF0EA5E9),
      Color(0xFF8B5CF6),
      Color(0xFFF59E0B),
      Color(0xFF14B8A6),
    ];
    final color = palette[index % palette.length];
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [color.withValues(alpha: 0.5), color],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Icon(
        Icons.image_rounded,
        size: 32,
        color: context.palette.textMuted,
      ),
    );
  }
}
