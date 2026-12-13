import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';
import 'package:postgram/features/audio_library/models/audio_track_model.dart';
import 'package:postgram/features/audio_library/repositories/audio_library_repository.dart';
import 'package:postgram/features/audio_library/services/audio_player_service.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Add Music / Audio Library Screen matching a (39).png.
/// Live Firestore data, real just_audio playback, working search,
/// like/save/use actions and per-user Saved and Original Audio tabs.
class AudioLibraryScreen extends ConsumerStatefulWidget {
  const AudioLibraryScreen({super.key});

  @override
  ConsumerState<AudioLibraryScreen> createState() => _AudioLibraryScreenState();
}

class _AudioLibraryScreenState extends ConsumerState<AudioLibraryScreen> {

  final _searchController = TextEditingController();
  final _player = AudioPlayerService.instance;
  final _tabs = ['For You', 'Trending', 'Original Audio', 'Saved'];

  int _selectedTabIndex = 0;
  String _query = '';
  String get _uid => FirebaseAuth.instance.currentUser?.uid ?? '';
  Timer? _debounce;
  Future<List<AudioTrackModel>>? _tracksFuture;

  @override
  void initState() {
    super.initState();
    _reload();
    _searchController.addListener(_onSearchChanged);
  }

  void _onSearchChanged() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      setState(() {
        _query = _searchController.text;
        _reload();
      });
    });
  }

  void _reload() {
    _tracksFuture = ref
        .read(audioLibraryRepositoryProvider)
        .fetchTracks(tab: _tabs[_selectedTabIndex], query: _query);
  }

  Future<void> _refresh() async {
    setState(_reload);
    await _tracksFuture;
    if (mounted) setState(() {});
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    try {
      await action();
      await _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(done)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Action failed: $e')));
      }
    }
  }

  Future<void> _pickTrack(AudioTrackModel track) async {
    await _run(() async {
      await ref.read(audioLibraryRepositoryProvider).markUsed(track);
    }, '“${track.title}” selected');
    if (mounted) context.pop(track);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.surface,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new,
              color: context.palette.textPrimary, size: 20),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/home'),
        ),
        title: AppBarTitleWithLogo(child: Text(
          'Add Music',
          style: TextStyle(
            color: context.palette.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        )),
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(Icons.close_rounded,
                color: context.palette.textPrimary, size: 24),
            onPressed: () =>
                context.canPop() ? context.pop() : context.go('/home'),
          ),
        ],
      ),
      body: Stack(
        children: [
          RefreshIndicator(
            onRefresh: _refresh,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 160),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _searchBar(),
                  const SizedBox(height: 16),
                  _featuredBanner(),
                  const SizedBox(height: 18),
                  _tabsRow(),
                  const SizedBox(height: 14),
                  _tracksSection(),
                ],
              ),
            ),
          ),
          _bottomPlayer(),
        ],
      ),
    );
  }

  Widget _searchBar() => Container(
        height: 46,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: context.palette.surface,
          borderRadius: BorderRadius.circular(23),
          border: Border.all(color: context.palette.border),
        ),
        child: Row(
          children: [
            Icon(Icons.search_rounded, color: context.palette.brand, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _searchController,
                style: TextStyle(fontSize: 14, color: context.palette.textPrimary),
                decoration: InputDecoration(
                  hintText: 'Search songs, artists...',
                  hintStyle:
                      TextStyle(color: context.palette.textMuted, fontSize: 13.5),
                  border: InputBorder.none,
                  isDense: true,
                ),
              ),
            ),
          ],
        ),
      );

  /// Featured hero card fed by the top track of the current tab.
  Widget _featuredBanner() => FutureBuilder<List<AudioTrackModel>>(
        future: _tracksFuture,
        builder: (context, snapshot) {
          final tracks = snapshot.data ?? <AudioTrackModel>[];
          final featured = tracks.isNotEmpty ? tracks.first : null;
          return Container(
            height: 140,
            decoration: BoxDecoration(
              color: context.palette.surface,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: featured == null
                ? Center(
                    child: Text('Featured track will appear here',
                        style:
                            TextStyle(color: context.palette.textMuted, fontSize: 13)),
                  )
                : Row(
                    children: [
                      ClipRRect(
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(20),
                          bottomLeft: Radius.circular(20),
                        ),
                        child: Stack(
                          children: [
                            Image.network(
                              featured.coverImageUrl ??
                                  'https://picsum.photos/seed/audio/500/300',
                              width: 170,
                              height: 140,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => SizedBox(
                                  width: 170,
                                  height: 140,
                                  child: ColoredBox(
                                      color: context.palette.brandSoft,
                                      child: Icon(Icons.music_note_rounded,
                                          color: context.palette.brand, size: 48))),
                            ),
                            Positioned(
                              top: 10,
                              left: 10,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.65),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Row(
                                  children: [
                                    Text('🔥', style: TextStyle(fontSize: 10)),
                                    SizedBox(width: 4),
                                    Text('TRENDING',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 9,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.5,
                                        )),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(featured.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: context.palette.textPrimary)),
                              const SizedBox(height: 2),
                              Text(featured.artist,
                                  style: TextStyle(
                                      fontSize: 12, color: context.palette.textSecondary)),
                              const SizedBox(height: 4),
                              Text(
                                '${_fmtCount(featured.usesCount)} reels used\nthis track',
                                style: TextStyle(
                                    fontSize: 11,
                                    color: context.palette.textMuted,
                                    height: 1.2),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  GestureDetector(
                                    onTap: () => _player.playTrack(featured),
                                    child: Container(
                                      width: 32,
                                      height: 32,
                                      decoration: BoxDecoration(
                                        color: context.palette.brandSoft,
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: Icon(
                                          Icons.play_arrow_rounded,
                                          color: context.palette.brand,
                                          size: 20),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Icon(Icons.close,
                                      color: context.palette.textMuted, size: 14),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
          );
        },
      );

  Widget _tabsRow() => SizedBox(
        height: 30,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            for (var i = 0; i < _tabs.length; i++)
              GestureDetector(
                onTap: () => setState(() {
                  _selectedTabIndex = i;
                  _reload();
                }),
                child: Container(
                  margin: const EdgeInsets.only(right: 20),
                  padding: const EdgeInsets.only(bottom: 6),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: _selectedTabIndex == i
                            ? context.palette.brand
                            : Colors.transparent,
                        width: 2.5,
                      ),
                    ),
                  ),
                  child: Text(
                    _tabs[i],
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: _selectedTabIndex == i
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: _selectedTabIndex == i
                          ? context.palette.brand
                          : context.palette.textSecondary,
                    ),
                  ),
                ),
              ),
          ],
        ),
      );

  Widget _tracksSection() => FutureBuilder<List<AudioTrackModel>>(
        future: _tracksFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          if (snapshot.hasError) {
            return _message(
              icon: Icons.cloud_off_outlined,
              text: 'Could not load tracks: ${snapshot.error}',
              actionLabel: 'Retry',
              onAction: _refresh,
            );
          }
          final tracks = snapshot.data ?? <AudioTrackModel>[];
          if (tracks.isEmpty) {
            return _message(
              icon: Icons.library_music_outlined,
              text: _query.isNotEmpty
                  ? 'No tracks match "$_query"'
                  : 'No tracks in this tab yet',
            );
          }
          return Column(
            children: [for (final track in tracks) _trackTile(track)],
          );
        },
      );

  Widget _trackTile(AudioTrackModel track) {
    final liked = track.likedByUids.contains(_uid);
    final saved = track.savedByUids.contains(_uid);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              track.coverImageUrl ??
                  'https://picsum.photos/seed/${track.id}/120/120',
              width: 54,
              height: 54,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => SizedBox(
                  width: 54,
                  height: 54,
                  child: ColoredBox(
                      color: context.palette.brandSoft,
                      child: Icon(Icons.music_note_rounded,
                          color: context.palette.brand, size: 26))),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(track.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: context.palette.textPrimary)),
                const SizedBox(height: 3),
                Text(track.artist,
                    style: TextStyle(
                        fontSize: 12, color: context.palette.textSecondary)),
                const SizedBox(height: 2),
                Text(
                  '${track.formattedDuration} · ${_fmtCount(track.usesCount)} uses',
                  style:
                      TextStyle(fontSize: 11, color: context.palette.textMuted),
                ),
              ],
            ),
          ),
          IconButton(
            icon: Icon(
              liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: liked ? context.palette.negative : context.palette.textSecondary,
              size: 22,
            ),
            onPressed: () => _run(
              () => ref.read(audioLibraryRepositoryProvider).toggleLike(track),
              liked ? 'Removed from likes' : 'Liked',
            ),
          ),
          IconButton(
            icon: Icon(
              saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
              color: saved ? context.palette.brand : context.palette.textSecondary,
              size: 22,
            ),
            onPressed: () => _run(
              () => ref.read(audioLibraryRepositoryProvider).toggleSave(track),
              saved ? 'Removed from saved' : 'Saved',
            ),
          ),
          IconButton(
            icon: Icon(Icons.play_circle_outline_rounded,
                color: context.palette.textSecondary, size: 28),
            onPressed: () => _player.playTrack(track),
          ),
          GestureDetector(
            onTap: () => _pickTrack(track),
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: context.palette.border, width: 1.5),
              ),
              child: Icon(Icons.add, color: context.palette.brand, size: 18),
            ),
          ),
        ],
      ),
    );
  }

  /// Bottom bar bound to the real player: current track, position and pause.
  Widget _bottomPlayer() => StreamBuilder<PlayerState>(
        stream: _player.playerState,
        builder: (context, stateSnap) {
          final track = _player.currentTrack;
          if (track == null) return const SizedBox.shrink();
          final playing = stateSnap.data?.playing ?? false;
          return Positioned(
            left: 14,
            right: 14,
            bottom: 20,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: context.palette.surface,
                borderRadius: BorderRadius.circular(22),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 20,
                    offset: const Offset(0, 6),
                  ),
                ],
                border: Border.all(color: context.palette.brandSoft),
              ),
              child: Row(
                children: [
                  IconButton(
                    onPressed: _player.togglePlayPause,
                    icon: Icon(
                      playing
                          ? Icons.pause_circle_filled_rounded
                          : Icons.play_circle_fill_rounded,
                      color: context.palette.brand,
                      size: 34,
                    ),
                  ),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.network(
                      track.coverImageUrl ??
                          'https://picsum.photos/seed/${track.id}/100/100',
                      width: 44,
                      height: 44,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => SizedBox(
                          width: 44,
                          height: 44,
                          child: ColoredBox(
                              color: context.palette.brandSoft,
                              child: Icon(Icons.music_note_rounded,
                                  color: context.palette.brand, size: 22))),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(track.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: context.palette.textPrimary)),
                        Text(track.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 11, color: context.palette.textSecondary)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: StreamBuilder<Duration>(
                      stream: _player.position,
                      builder: (context, posSnap) {
                        final pos = posSnap.data ?? Duration.zero;
                        final total = _player.duration;
                        return Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SliderTheme(
                              data: SliderTheme.of(context).copyWith(
                                trackHeight: 3,
                                thumbShape: const RoundSliderThumbShape(
                                    enabledThumbRadius: 5),
                                overlayShape: SliderComponentShape.noOverlay,
                              ),
                              child: Slider(
                                value: total.inMilliseconds == 0
                                    ? 0
                                    : (pos.inMilliseconds /
                                            total.inMilliseconds)
                                        .clamp(0.0, 1.0),
                                activeColor: context.palette.brand,
                                inactiveColor: context.palette.border,
                                onChanged: (v) => _player.seek(Duration(
                                    milliseconds:
                                        (total.inMilliseconds * v).round())),
                              ),
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(_fmtDuration(pos),
                                    style: TextStyle(
                                        fontSize: 9, color: context.palette.textSecondary)),
                                Text(_fmtDuration(total),
                                    style: TextStyle(
                                        fontSize: 9, color: context.palette.textSecondary)),
                              ],
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton(
                    onPressed: () => _pickTrack(track),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: context.palette.brand,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                      elevation: 0,
                    ),
                    child: const Text('Add to Story',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ),
          );
        },
      );

  Widget _message({
    required IconData icon,
    required String text,
    String? actionLabel,
    VoidCallback? onAction,
  }) =>
      Container(
        padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
        alignment: Alignment.center,
        child: Column(
          children: [
            Icon(icon, size: 44, color: context.palette.brand),
            const SizedBox(height: 12),
            Text(text,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 13, color: context.palette.textSecondary)),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 14),
              OutlinedButton(
                onPressed: onAction,
                style: OutlinedButton.styleFrom(
                  foregroundColor: context.palette.brand,
                  side: BorderSide(color: context.palette.brand),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20)),
                ),
                child: Text(actionLabel),
              ),
            ],
          ],
        ),
      );

  static String _fmtCount(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return '$n';
  }

  static String _fmtDuration(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }
}
