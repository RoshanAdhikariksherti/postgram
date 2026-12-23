import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/widgets/media_size_guard.dart';
import 'package:just_audio/just_audio.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:postgram/features/audio_library/models/audio_track_model.dart';
import 'package:postgram/features/audio_library/repositories/audio_library_repository.dart';
import 'package:postgram/features/audio_library/services/audio_player_service.dart';

/// Audio Library screen backed by Firestore, Cloudinary uploads and just_audio.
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
      if (!mounted) return;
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

  Future<void> _openUploadSheet() async {
    final uploaded = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => _UploadAudioSheet(
        onUpload: ({
          required String title,
          required String artist,
          required Uint8List audioBytes,
          required String fileName,
          Uint8List? coverBytes,
        }) async {
          await ref.read(audioLibraryRepositoryProvider).uploadOriginalAudio(
                title: title,
                artist: artist,
                audioBytes: audioBytes,
                fileName: fileName,
                coverBytes: coverBytes,
              );
        },
      ),
    );
    if (uploaded == true && mounted) {
      setState(() {
        _selectedTabIndex = 2; // Original Audio
        _reload();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Audio uploaded to your library')),
      );
    }
  }

  Future<void> _deleteTrack(AudioTrackModel track) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete audio track?'),
        content: Text('Remove "${track.title}" from the audio library?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: context.palette.negative,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    if (_player.currentTrack?.id == track.id) {
      await _player.stop();
    }
    await _run(
      () => ref.read(audioLibraryRepositoryProvider).deleteTrack(track),
      'Audio track deleted',
    );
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
        title: AppBarTitleWithLogo(
          child: Text(
            'Add Music',
            style: TextStyle(
              color: context.palette.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Upload original audio',
            icon: Icon(Icons.upload_rounded,
                color: context.palette.brand, size: 23),
            onPressed: _openUploadSheet,
          ),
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
                style:
                    TextStyle(fontSize: 14, color: context.palette.textPrimary),
                decoration: InputDecoration(
                  hintText: 'Search songs, artists...',
                  hintStyle: TextStyle(
                      color: context.palette.textMuted, fontSize: 13.5),
                  border: InputBorder.none,
                  isDense: true,
                ),
              ),
            ),
            if (_query.isNotEmpty)
              IconButton(
                icon: Icon(Icons.clear_rounded,
                    color: context.palette.textMuted, size: 18),
                onPressed: () {
                  _searchController.clear();
                  setState(() {
                    _query = '';
                    _reload();
                  });
                },
              ),
          ],
        ),
      );

  Widget _coverPlaceholder({double width = 54, double height = 54, double iconSize = 26}) =>
      SizedBox(
        width: width,
        height: height,
        child: ColoredBox(
          color: context.palette.brandSoft,
          child: Icon(Icons.music_note_rounded,
              color: context.palette.brand, size: iconSize),
        ),
      );

  /// Featured hero card fed by the top track of the current tab.
  Widget _featuredBanner() => FutureBuilder<List<AudioTrackModel>>(
        future: _tracksFuture,
        builder: (context, snapshot) {
          final tracks = snapshot.data ?? <AudioTrackModel>[];
          final featured = tracks.isNotEmpty ? tracks.first : null;
          return Container(
            height: 144,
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
                        style: TextStyle(
                            color: context.palette.textMuted, fontSize: 13)),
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
                            if (featured.coverImageUrl != null &&
                                featured.coverImageUrl!.isNotEmpty)
                              Image.network(
                                featured.coverImageUrl!,
                                width: 156,
                                height: 144,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => _coverPlaceholder(
                                  width: 156,
                                  height: 144,
                                  iconSize: 48,
                                ),
                              )
                            else
                              _coverPlaceholder(
                                width: 156,
                                height: 144,
                                iconSize: 48,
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
                                child: Text(
                                  featured.isTrending ? 'TRENDING' : 'FEATURED',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.5,
                                  ),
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
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: context.palette.textSecondary)),
                              const SizedBox(height: 4),
                              Text(
                                '${_fmtCount(featured.usesCount)} uses · ${featured.formattedDuration}',
                                style: TextStyle(
                                    fontSize: 11,
                                    color: context.palette.textMuted),
                              ),
                              const SizedBox(height: 10),
                              StreamBuilder<PlayerState>(
                                stream: _player.playerState,
                                builder: (context, stateSnap) {
                                  final isCurrentPlaying =
                                      _player.currentTrack?.id == featured.id &&
                                          (stateSnap.data?.playing ?? false);
                                  return Row(
                                    children: [
                                      GestureDetector(
                                        onTap: () => _player.playTrack(featured),
                                        child: Container(
                                          width: 34,
                                          height: 34,
                                          decoration: BoxDecoration(
                                            color: context.palette.brandSoft,
                                            borderRadius:
                                                BorderRadius.circular(17),
                                          ),
                                          child: Icon(
                                            isCurrentPlaying
                                                ? Icons.pause_rounded
                                                : Icons.play_arrow_rounded,
                                            color: context.palette.brand,
                                            size: 20,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      FilledButton.tonal(
                                        onPressed: () => _pickTrack(featured),
                                        style: FilledButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 12, vertical: 6),
                                          minimumSize: const Size(0, 32),
                                        ),
                                        child: const Text('Use',
                                            style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700)),
                                      ),
                                    ],
                                  );
                                },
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
            final isOriginalTab = _selectedTabIndex == 2;
            return _message(
              icon: Icons.library_music_outlined,
              text: _query.isNotEmpty
                  ? 'No tracks match "$_query"'
                  : (isOriginalTab
                      ? 'You have not uploaded any original audio yet'
                      : 'No tracks in this tab yet'),
              actionLabel: isOriginalTab ? 'Upload Audio' : null,
              onAction: isOriginalTab ? _openUploadSheet : null,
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
    final isOwner = _uid.isNotEmpty && track.ownerUid == _uid;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: (track.coverImageUrl != null &&
                    track.coverImageUrl!.isNotEmpty)
                ? Image.network(
                    track.coverImageUrl!,
                    width: 54,
                    height: 54,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => _coverPlaceholder(),
                  )
                : _coverPlaceholder(),
          ),
          const SizedBox(width: 12),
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
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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
              color: liked
                  ? context.palette.negative
                  : context.palette.textSecondary,
              size: 20,
            ),
            onPressed: () => _run(
              () => ref.read(audioLibraryRepositoryProvider).toggleLike(track),
              liked ? 'Removed from likes' : 'Liked',
            ),
          ),
          IconButton(
            icon: Icon(
              saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
              color:
                  saved ? context.palette.brand : context.palette.textSecondary,
              size: 20,
            ),
            onPressed: () => _run(
              () => ref.read(audioLibraryRepositoryProvider).toggleSave(track),
              saved ? 'Removed from saved' : 'Saved',
            ),
          ),
          if (isOwner)
            IconButton(
              tooltip: 'Delete track',
              icon: Icon(Icons.delete_outline_rounded,
                  color: context.palette.negative, size: 20),
              onPressed: () => _deleteTrack(track),
            ),
          StreamBuilder<PlayerState>(
            stream: _player.playerState,
            builder: (context, stateSnap) {
              final isPlaying = _player.currentTrack?.id == track.id &&
                  (stateSnap.data?.playing ?? false);
              return IconButton(
                icon: Icon(
                  isPlaying
                      ? Icons.pause_circle_filled_rounded
                      : Icons.play_circle_outline_rounded,
                  color: isPlaying
                      ? context.palette.brand
                      : context.palette.textSecondary,
                  size: 28,
                ),
                onPressed: () => _player.playTrack(track),
              );
            },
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
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
                    child: (track.coverImageUrl != null &&
                            track.coverImageUrl!.isNotEmpty)
                        ? Image.network(
                            track.coverImageUrl!,
                            width: 42,
                            height: 42,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                _coverPlaceholder(width: 42, height: 42, iconSize: 22),
                          )
                        : _coverPlaceholder(width: 42, height: 42, iconSize: 22),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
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
                                fontSize: 11,
                                color: context.palette.textSecondary)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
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
                                        fontSize: 9,
                                        color: context.palette.textSecondary)),
                                Text(_fmtDuration(total),
                                    style: TextStyle(
                                        fontSize: 9,
                                        color: context.palette.textSecondary)),
                              ],
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 6),
                  ElevatedButton(
                    onPressed: () => _pickTrack(track),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: context.palette.brand,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                      elevation: 0,
                    ),
                    child: const Text('Use',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w700)),
                  ),
                  IconButton(
                    tooltip: 'Stop player',
                    icon: Icon(Icons.close_rounded,
                        color: context.palette.textMuted, size: 18),
                    onPressed: _player.stop,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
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

class _UploadAudioSheet extends StatefulWidget {
  const _UploadAudioSheet({required this.onUpload});

  final Future<void> Function({
    required String title,
    required String artist,
    required Uint8List audioBytes,
    required String fileName,
    Uint8List? coverBytes,
  }) onUpload;

  @override
  State<_UploadAudioSheet> createState() => _UploadAudioSheetState();
}

class _UploadAudioSheetState extends State<_UploadAudioSheet> {
  final _title = TextEditingController();
  final _artist = TextEditingController();
  Uint8List? _audioBytes;
  String? _audioName;
  Uint8List? _coverBytes;
  bool _uploading = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _artist.dispose();
    super.dispose();
  }

  Future<void> _pickAudio() async {
    List<PlatformFile> picked = const [];
    try {
      picked = await FilePicker.pickFiles(type: FileType.audio);
    } catch (_) {
      setState(() => _error = 'Could not open the file picker.');
      return;
    }
    if (picked.isEmpty) return;
    final file = picked.first;
    {
      final sizeError = MediaSizeGuard.check(
        file.lengthSync(),
        maxBytes: MediaSizeLimits.libraryMaxAudioBytes,
        mediaLabel: 'audio file',
      );
      if (sizeError != null) {
        setState(() => _error = sizeError);
        return;
      }
    }
    Uint8List? bytes;
    try {
      bytes = await file.xFile.readAsBytes();
    } catch (_) {
      bytes = null;
    }
    if (bytes == null || bytes.isEmpty) {
      setState(() => _error = 'Could not read the selected audio file.');
      return;
    }
    setState(() {
      _audioBytes = bytes;
      _audioName = file.name;
      _error = null;
      if (_title.text.trim().isEmpty) {
        _title.text = file.name.replaceAll(RegExp(r'\.[^.]+$'), '');
      }
    });
  }

  Future<void> _pickCover() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (picked == null) return;
    if (rejectOversizedMedia(
      context,
      picked,
      maxBytes: MediaSizeLimits.postMaxImageBytes,
      mediaLabel: 'cover photo',
    )) {
      return;
    }
    final bytes = await picked.readAsBytes();
    if (mounted) setState(() => _coverBytes = bytes);
  }

  Future<void> _submit() async {
    if (_uploading) return;
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _error = 'Please enter a track title.');
      return;
    }
    if (_audioBytes == null || _audioName == null) {
      setState(() => _error = 'Please select an audio file.');
      return;
    }
    setState(() {
      _error = null;
      _uploading = true;
    });
    try {
      await widget.onUpload(
        title: title,
        artist: _artist.text.trim(),
        audioBytes: _audioBytes!,
        fileName: _audioName!,
        coverBytes: _coverBytes,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, bottom + 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Upload Original Audio',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!,
                style: TextStyle(color: context.palette.negative, fontSize: 12.5)),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: _title,
            decoration: const InputDecoration(
              labelText: 'Track Title',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _artist,
            decoration: const InputDecoration(
              labelText: 'Artist / Creator Name (optional)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _pickAudio,
            icon: const Icon(Icons.audiotrack_outlined),
            label: Text(_audioName ?? 'Select Audio File (MP3, WAV, M4A)'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _pickCover,
            icon: const Icon(Icons.image_outlined),
            label: Text(
              _coverBytes == null ? 'Add Cover Art (optional)' : 'Cover Art Selected',
            ),
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: _uploading ? null : _submit,
            child: _uploading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Upload Audio'),
          ),
        ],
      ),
    );
  }
}
