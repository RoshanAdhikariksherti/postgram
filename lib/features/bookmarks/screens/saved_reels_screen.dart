import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/reels/models/reel_model.dart';
import 'package:postgram/features/reels/providers/reel_providers.dart';
import 'package:postgram/shared/utils/share_utils.dart';

/// Saved reels — a live grid of the reels the signed-in user bookmarked.
///
/// Backed by [savedReelsStreamProvider] (the same `reel_saves` stream the reels
/// feed, reel viewer, bookmarks screen and saved grid use), so saving or
/// un-saving a reel anywhere updates this list in real time without a refresh.
class SavedReelsScreen extends ConsumerStatefulWidget {
  const SavedReelsScreen({super.key});

  @override
  ConsumerState<SavedReelsScreen> createState() => _SavedReelsScreenState();
}

class _SavedReelsScreenState extends ConsumerState<SavedReelsScreen> {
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

  String _fmt(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return '$n';
  }

  @override
  Widget build(BuildContext context) {
    final reelsAsync = ref.watch(savedReelsStreamProvider);

    return Scaffold(
      backgroundColor: context.palette.background,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 16, 4),
              child: Row(
                children: [
                  IconButton(
                    icon: Icon(
                      Icons.arrow_back_rounded,
                      color: context.palette.textPrimary,
                      size: 24,
                    ),
                    onPressed: () => context.canPop()
                        ? context.pop()
                        : context.go('/home'),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Saved reels',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: context.palette.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: Icon(
                      Icons.grid_view_rounded,
                      color: context.palette.textSecondary,
                      size: 22,
                    ),
                    tooltip: 'Saved posts & more',
                    onPressed: () => context.push('/saved-grid'),
                  ),
                ],
              ),
            ),

            Expanded(
              child: reelsAsync.when(
                loading: () => const Center(
                  child: CircularProgressIndicator(color: Color(0xFF8B5CF6)),
                ),
                error: (_, __) => Center(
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
                        'Could not load saved reels',
                        style: TextStyle(color: context.palette.textSecondary),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: () =>
                            ref.invalidate(savedReelsStreamProvider),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF8B5CF6),
                          foregroundColor: Colors.white,
                        ),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
                data: (savedReels) {
                  if (savedReels.isEmpty) {
                    return _buildEmpty(context);
                  }
                  final reels = savedReels.map((e) => e.reel).toList();
                  return RefreshIndicator(
                    color: const Color(0xFF8B5CF6),
                    backgroundColor: context.palette.surface,
                    onRefresh: () async =>
                        ref.invalidate(savedReelsStreamProvider),
                    child: GridView.builder(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 2,
                        vertical: 4,
                      ),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            mainAxisSpacing: 2,
                            crossAxisSpacing: 2,
                            childAspectRatio: 9 / 16,
                          ),
                      itemCount: reels.length,
                      itemBuilder: (context, index) => _reelTile(
                        context,
                        reels[index],
                        index,
                      ),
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

  Widget _reelTile(BuildContext context, ReelModel reel, int index) {
    final thumb = reel.coverImageUrl ?? reel.thumbnailUrl ?? '';
    final creator = reel.creator;
    final authorName = (creator?.displayName?.trim().isNotEmpty ?? false)
        ? creator!.displayName!.trim()
        : (creator?.username ?? 'Reel');
    return GestureDetector(
      onTap: () => context.push('/reels/${Uri.encodeComponent(reel.id)}'),
      onLongPress: () => _showActions(context, reel),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (thumb.isNotEmpty)
            Image.network(
              thumb,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _fallbackTile(context, index),
            )
          else
            _fallbackTile(context, index),

          // Bottom gradient with author + views
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(6, 14, 6, 6),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Color(0xCC000000)],
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      authorName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: 13,
                  ),
                  const SizedBox(width: 2),
                  Text(
                    _fmt(reel.views),
                    style: const TextStyle(color: Colors.white, fontSize: 11),
                  ),
                ],
              ),
            ),
          ),

          // Unsave button (top right)
          Positioned(
            top: 6,
            right: 6,
            child: GestureDetector(
              onTap: () => _unsaveReel(reel),
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Icon(
                  Icons.bookmark_rounded,
                  size: 14,
                  color: Color(0xFFFFC107),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _fallbackTile(BuildContext context, int index) {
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
      child: const Icon(
        Icons.videocam_rounded,
        size: 30,
        color: Colors.white70,
      ),
    );
  }

  void _showActions(BuildContext context, ReelModel reel) {
    showModalBottomSheet<void>(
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
                'Open reel',
                style: TextStyle(color: Colors.white),
              ),
              onTap: () {
                Navigator.of(sheetContext).pop();
                context.push('/reels/${Uri.encodeComponent(reel.id)}');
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
                copyShareLink(context, '/reels/${reel.id}');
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
                _unsaveReel(reel);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmpty(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      children: [
        SizedBox(height: MediaQuery.of(context).size.height * 0.18),
        Icon(
          Icons.bookmark_border_rounded,
          size: 56,
          color: context.palette.textMuted,
        ),
        const SizedBox(height: 12),
        Center(
          child: Text(
            'No saved reels yet',
            style: TextStyle(
              color: context.palette.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Center(
          child: Text(
            'Tap the bookmark icon on any reel to save it here',
            style: TextStyle(color: context.palette.textMuted, fontSize: 12),
          ),
        ),
        const SizedBox(height: 16),
        Center(
          child: ElevatedButton(
            onPressed: () => context.go('/reels'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF8B5CF6),
              foregroundColor: Colors.white,
            ),
            child: const Text('Watch reels'),
          ),
        ),
      ],
    );
  }
}
