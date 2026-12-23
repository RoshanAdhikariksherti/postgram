import 'dart:async';
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/audio_library/models/audio_track_model.dart';
import 'package:postgram/features/audio_library/repositories/audio_library_repository.dart';
import 'package:postgram/features/audio_library/services/audio_player_service.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/analytics/event_tracker.dart';
import 'package:postgram/core/widgets/avatar_widget.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/followers/repositories/follow_repository.dart';
import 'package:postgram/features/reels/models/reel_model.dart';
import 'package:postgram/features/reels/models/reel_sound_model.dart';
import 'package:postgram/features/reels/providers/reel_providers.dart';
import 'package:postgram/features/reels/widgets/reel_comments_sheet.dart';
import 'package:postgram/features/reels/widgets/reel_seek_bar.dart';
import 'package:postgram/features/reels/widgets/reel_share_sheet.dart';
import 'package:postgram/features/reels/widgets/reel_sound_widgets.dart';
import 'package:video_player/video_player.dart';

/// Fixed dark tone behind video placeholders (media is always dark).
const Color _mediaInk = Color(0xFF181233);

const Color _likeRed = Color(0xFFFF2D55);
const Color _savedYellow = Color(0xFFFFD54F);

/// Follow relationship of the reel's creator for the signed-in viewer.
enum _FollowState { none, requested, following }

/// Vertical reels feed sourced from the ReelsRepository (For You / Following).
///
/// Behaves like TikTok: tap pauses, double-tap likes, long-press opens options,
/// the sound label opens the sound page, the rail has avatar/follow + actions
/// and a spinning disc, and a hairline scrubber sits along the bottom.
class ReelsFeedScreen extends ConsumerStatefulWidget {
  const ReelsFeedScreen({super.key});

  @override
  ConsumerState<ReelsFeedScreen> createState() => _ReelsFeedScreenState();
}

class _ReelsFeedScreenState extends ConsumerState<ReelsFeedScreen>
    with WidgetsBindingObserver {
  final PageController _pageController = PageController();
  final AudioPlayerService _audioPlayer = AudioPlayerService.instance;
  VideoPlayerController? _controller;
  AudioTrackModel? _activeReelAudioTrack;
  String? _activeReelSoundId;
  bool _soundOff = false;
  bool _paused = false;

  /// True while another route (camera / publish / gallery picker / etc.) is
  /// stacked on top of this feed. Late-completing async tasks must not resume
  /// playback in the background while this is set.
  bool _routeCovered = false;
  int _videoRequestId = 0;
  bool _didRefreshForFocusRequest = false;
  String? _loadingVideoUrl;
  String? _failedVideoUrl;
  bool _hasAutoAdvancedCurrentReel = false;
  bool _autoAdvanceInProgress = false;
  bool _scrubbing = false;
  bool _didInitialPreload = false;

  /// Web only: set when a reel had to autoplay muted (browser autoplay policy).
  /// The first user tap/swipe on the feed enables sound.
  bool _needsUnmuteGesture = false;
  final Set<String> _pendingLikeIds = {};
  Offset? _heartBurstPosition;
  int _heartBurstToken = 0;
  Timer? _heartBurstTimer;
  late ReelFeedType _feedType;

  /// Pre-initialized controllers for the next couple of reels so swiping
  /// starts playback instantly instead of showing a loading thumbnail.
  static const int _preloadWindow = 2;
  final Map<String, VideoPlayerController> _preloadedControllers = {};

  /// Watch-time tracking for the reel currently on screen.
  String? _watchedReelId;
  String? _watchedReelCreatorId;
  int _watchedReelDuration = 0;
  DateTime? _watchStartedAt;

  /// Duet source playback: the reel playing alongside the current reel.
  VideoPlayerController? _duetSourceController;
  String? _duetSourceReelId;
  final Map<String, String> _duetSourceUrlCache = {};

  bool _captionExpanded = false;
  double _playbackSpeed = 1;
  final Map<String, _FollowState> _followStates = {};
  final Set<String> _followBusy = {};
  final Set<String> _viewsCounted = {};

  @override
  void initState() {
    super.initState();
    _feedType = ref.read(reelFeedTypeProvider);
    WidgetsBinding.instance.addObserver(this);
    // If a reel was just published, auto-play it as soon as the feed renders.
    WidgetsBinding.instance.addPostFrameCallback((_) => _consumeFocusRequest());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _videoRequestId++;
    _heartBurstTimer?.cancel();
    _controller?.removeListener(_handleVideoProgress);
    _controller?.dispose();
    for (final c in _preloadedControllers.values) {
      c.dispose();
    }
    _preloadedControllers.clear();
    _duetSourceController?.dispose();
    _duetSourceController = null;
    _duetSourceReelId = null;
    _flushWatchTime();
    unawaited(_stopActiveReelAudio());
    _pageController.dispose();
    super.dispose();
  }

  /// Pause while the app is in the background instead of playing to nobody.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
        if (controller.value.isPlaying) unawaited(controller.pause());
        if (_duetSourceController?.value.isPlaying ?? false) {
          unawaited(_duetSourceController!.pause());
        }
        if (_activeReelAudioTrack != null && _audioPlayer.isPlaying) {
          unawaited(_audioPlayer.pause());
        }
      case AppLifecycleState.resumed:
        if (!_paused && !_routeCovered) {
          unawaited(controller.play());
          if (_duetSourceController != null && !_duetSourceController!.value.isPlaying) {
            unawaited(_duetSourceController!.play());
          }
          unawaited(_resumeActiveReelAudio());
        }
      case AppLifecycleState.detached:
        break;
    }
  }

  /// Tabs: For You | Following
  void _setFeedType(ReelFeedType type) {
    if (type == _feedType) return;
    final oldController = _controller;
    _controller = null;
    _loadingVideoUrl = null;
    _videoRequestId++;
    oldController?.dispose();
    for (final c in _preloadedControllers.values) {
      c.dispose();
    }
    _preloadedControllers.clear();
    _duetSourceController?.dispose();
    _duetSourceController = null;
    _duetSourceReelId = null;
    if (_pageController.hasClients) _pageController.jumpToPage(0);
    setState(() {
      _feedType = type;
      _paused = false;
      _captionExpanded = false;
    });
    ref.read(reelFeedTypeProvider.notifier).state = type;
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final reelsAsync = ref.watch(reelFeedProvider);
    final reels = reelsAsync.valueOrNull ?? <ReelModel>[];
    // Live bookmark state from reel_saves — the same system the bookmarks screen
    // uses, so the save button reflects real-time state (tap + cross-device).
    final liveSavedIds =
        ref.watch(savedReelIdsProvider).valueOrNull ?? const <String>{};

    // React to a "play this reel now" request (e.g. right after publishing).
    ref.listen<String?>(reelFocusRequestProvider, (previous, next) {
      if (next != null) _consumeFocusRequest();
    });

    // Warm the first swipe so scrolling into reel 1/2 is instant (no init hitch).
    if (reels.isNotEmpty && !_didInitialPreload) {
      _didInitialPreload = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _precacheAround(0, reels);
        _preloadNextVideos(0, reels);
      });
    }

    return Scaffold(
      backgroundColor: context.palette.background,
      body: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.space): _togglePlay,
          const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
              unawaited(_goToPage(1)),
          const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
              unawaited(_goToPage(-1)),
          const SingleActivator(LogicalKeyboardKey.keyM): _toggleMute,
        },
        child: Focus(
          autofocus: true,
          child: Stack(
            children: [
              if (reelsAsync.isLoading && reels.isEmpty)
                Center(
                  child: CircularProgressIndicator(
                    color: context.palette.brand,
                  ),
                )
              else if (reelsAsync.hasError && reels.isEmpty)
                _feedError()
              else if (reels.isEmpty)
                _emptyState()
              else
                PageView.builder(
                  controller: _pageController,
                  scrollDirection: Axis.vertical,
                  itemCount: reels.length,
                  onPageChanged: (i) => _onPageChanged(i, reels),
                  itemBuilder: (context, index) {
                    if (_controller?.dataSource != reels[index].videoUrl &&
                        _loadingVideoUrl != reels[index].videoUrl &&
                        (index == 0 ||
                            _pageController.hasClients &&
                                (_pageController.page?.round() ?? 0) ==
                                    index)) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) _loadVideo(reels[index]);
                      });
                    }
                    return RepaintBoundary(
                      key: ValueKey('reel-${reels[index].id}'),
                      child: _reelPage(reels[index], liveSavedIds),
                    );
                  },
                ),
              if (reels.isNotEmpty)
                Positioned(top: 0, left: 0, right: 0, child: _header()),
              if (reels.isNotEmpty && _needsUnmuteGesture)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: MediaQuery.paddingOf(context).bottom + 96,
                  child: Center(child: _soundHintPill()),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header() {
    return Container(
      padding: EdgeInsets.fromLTRB(
        16,
        MediaQuery.of(context).padding.top + 10,
        4,
        18,
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x99000000), Colors.transparent],
        ),
      ),
      child: Row(
        children: [
          const Text(
            'Reels',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.38),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: Colors.white24),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _feedTab('Following', ReelFeedType.following),
                _feedTab('For You', ReelFeedType.forYou),
                _feedTab('Trending', ReelFeedType.trending),
              ],
            ),
          ),
          IconButton(
            onPressed: _toggleMute,
            tooltip: _soundOff ? 'Unmute' : 'Mute',
            visualDensity: VisualDensity.compact,
            icon: Icon(
              _soundOff ? Icons.volume_off_rounded : Icons.volume_up_rounded,
              size: 21,
              color: Colors.white,
            ),
          ),
          IconButton(
            onPressed: () => _pushPaused(() async {
              await context.push('/reels/camera');
            }),
            tooltip: 'Create a reel',
            visualDensity: VisualDensity.compact,
            icon: const Icon(
              Icons.camera_alt_outlined,
              size: 23,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _soundHintPill() {
    return IgnorePointer(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Colors.white24),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.volume_off_rounded, size: 16, color: Colors.white),
            SizedBox(width: 7),
            Text(
              'Tap for sound',
              style: TextStyle(
                color: Colors.white,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _feedTab(String label, ReelFeedType type) => GestureDetector(
    onTap: () => _setFeedType(type),
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
      decoration: BoxDecoration(
        color: _feedType == type ? context.palette.surface : Colors.transparent,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: _feedType == type ? context.palette.textPrimary : Colors.white,
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  );

  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: context.palette.brand.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.videocam_off_outlined,
                color: context.palette.brand,
                size: 26,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'No reels yet',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: context.palette.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Public reels from creators across Postgram will show up here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                color: context.palette.textMuted,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 14),
            ElevatedButton(
              onPressed: () => _pushPaused(() async {
                await context.push('/reels/camera');
              }),
              style: ElevatedButton.styleFrom(
                backgroundColor: context.palette.brand,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text(
                'Create a reel',
                style: TextStyle(fontSize: 12.5),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _feedError() => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.cloud_off_outlined,
            color: context.palette.textMuted,
            size: 44,
          ),
          const SizedBox(height: 10),
          Text(
            'Could not load reels',
            style: TextStyle(
              color: context.palette.textPrimary,
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Check your connection and try again.',
            textAlign: TextAlign.center,
            style: TextStyle(color: context.palette.textMuted, fontSize: 12),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () => ref.read(reelFeedProvider.notifier).refresh(),
            child: const Text('Retry'),
          ),
        ],
      ),
    ),
  );

  // --- Playback -------------------------------------------------------------

  Future<void> _loadVideo(ReelModel reel) async {
    final url = reel.videoUrl;
    if (url.isEmpty) {
      return;
    }
    if (_controller?.dataSource == url &&
        _controller?.value.isInitialized == true) {
      return;
    }
    if (_loadingVideoUrl == url) {
      return;
    }
    final requestId = ++_videoRequestId;
    _loadingVideoUrl = url;
    _failedVideoUrl = null;
    _hasAutoAdvancedCurrentReel = false;
    _captionExpanded = false;
    final previous = _controller;
    previous?.removeListener(_handleVideoProgress);
    await previous?.pause();
    await _stopActiveReelAudio();
    _startWatchTimer(reel);
    if (!mounted || requestId != _videoRequestId) return;
    final preloaded = _preloadedControllers.remove(url);
    final next = (preloaded != null && preloaded.value.isInitialized)
        ? preloaded
        : VideoPlayerController.networkUrl(Uri.parse(url));
    _controller = next;
    try {
      if (preloaded != next) {
        await next.initialize();
        if (!mounted || requestId != _videoRequestId) {
          await next.dispose();
          return;
        }
      }
      await next.setLooping(false);
      await next.setPlaybackSpeed(_playbackSpeed);
      await next.setVolume(_soundOff || _hasExternalSound(reel) ? 0 : 1);
      next.addListener(_handleVideoProgress);
      if (!_paused && !_routeCovered) await _startPlayback(next);
      setState(() {});
      _countView(reel);
      unawaited(_ensureFollowState(reel.creatorId));
      unawaited(_syncReelAudio(reel, requestId));
      unawaited(_syncDuetSource(reel, requestId));
    } catch (_) {
      if (mounted && requestId == _videoRequestId) {
        _failedVideoUrl = url;
        setState(() {});
      }
    } finally {
      if (requestId == _videoRequestId) _loadingVideoUrl = null;
      await previous?.dispose();
    }
  }

  /// Starts playback, falling back to muted autoplay when the platform rejects
  /// an unmuted autoplay (browser autoplay policy) so a reel never sits paused.
  Future<void> _startPlayback(VideoPlayerController controller) async {
    try {
      await controller.play();
    } catch (_) {
      try {
        await controller.setVolume(0);
        await controller.play();
        if (mounted) {
          setState(() {
            _soundOff = true;
            _needsUnmuteGesture = true;
          });
        }
      } catch (_) {
        // The progress listener keeps retrying to play, so the reel still moves.
      }
    }
  }

  bool _hasExternalSound(ReelModel reel) {
    final id = reel.musicId?.trim() ?? '';
    if (id.isEmpty) return false;
    if (!ReelSound.isOriginalId(id)) return true;
    return ReelSound.sourceReelIdOf(id) != reel.id;
  }

  Future<AudioTrackModel?> _resolveReelAudio(ReelModel reel) async {
    final musicId = reel.musicId?.trim() ?? '';
    if (musicId.isEmpty) return null;

    if (ReelSound.isOriginalId(musicId)) {
      final sourceId = ReelSound.sourceReelIdOf(musicId);
      if (sourceId == null || sourceId == reel.id) return null;
      final source = await ref.read(reelRepositoryProvider).getReel(sourceId);
      if (source == null) return null;
      return AudioTrackModel(
        id: musicId,
        title: 'original sound',
        artist: reel.musicArtist?.trim().isNotEmpty == true
            ? reel.musicArtist!.trim()
            : source.creator?.displayName ?? source.creatorId,
        coverImageUrl: source.creator?.profileImageUrl ?? source.thumbnailUrl,
        audioUrl: source.videoUrl,
        duration: Duration(seconds: source.duration),
      );
    }

    return ref.read(audioLibraryRepositoryProvider).getTrackById(musicId);
  }

  Future<void> _syncReelAudio(ReelModel reel, int requestId) async {
    AudioTrackModel? track;
    try {
      track = await _resolveReelAudio(reel);
    } catch (_) {
      // If a library sound cannot resolve, keep the source video's audio.
    }
    if (!mounted || requestId != _videoRequestId) return;
    if (track == null || track.audioUrl.trim().isEmpty) {
      await _controller?.setVolume(_soundOff ? 0 : 1);
      return;
    }

    _activeReelSoundId = track.id;
    _activeReelAudioTrack = track;
    await _controller?.setVolume(0);
    try {
      await _audioPlayer.setVolume(_soundOff ? 0 : 1);
      if (_audioPlayer.currentTrack?.id == track.id) {
        if (!_audioPlayer.isPlaying && !_paused && !_routeCovered) {
          await _audioPlayer.togglePlayPause();
        }
      } else if (!_paused && !_routeCovered) {
        await _audioPlayer.playTrackFromStart(track);
      }
    } catch (_) {
      if (_activeReelSoundId == track.id) {
        _activeReelSoundId = null;
        _activeReelAudioTrack = null;
      }
      await _controller?.setVolume(_soundOff ? 0 : 1);
    }
  }

  Future<void> _pauseActiveReelAudio() async {
    if (_activeReelAudioTrack != null && _audioPlayer.isPlaying) {
      await _audioPlayer.pause();
    }
  }

  Future<void> _resumeActiveReelAudio({bool syncToVideo = false}) async {
    final track = _activeReelAudioTrack;
    if (track == null || _paused || _routeCovered) return;
    try {
      await _audioPlayer.setVolume(_soundOff ? 0 : 1);
      if (_audioPlayer.currentTrack?.id != track.id) {
        await _audioPlayer.playTrackFromStart(track);
        if (syncToVideo) {
          try {
            await _audioPlayer.seek(
              _controller?.value.position ?? Duration.zero,
            );
          } catch (_) {}
        }
      } else if (!_audioPlayer.isPlaying) {
        await _audioPlayer.togglePlayPause();
      }
    } catch (_) {
      // Keep the reel video usable if an external track becomes unavailable.
    }
  }

  Future<void> _restartActiveReelAudio() async {
    final track = _activeReelAudioTrack;
    if (track == null) return;
    try {
      await _audioPlayer.setVolume(_soundOff ? 0 : 1);
      await _audioPlayer.playTrackFromStart(track);
    } catch (_) {
      // Keep the video playable if a library sound has become unavailable.
    }
  }

  Future<void> _stopActiveReelAudio() async {
    final id = _activeReelSoundId;
    if (id != null && _audioPlayer.currentTrack?.id == id) {
      await _audioPlayer.stop();
    }
    _activeReelSoundId = null;
    _activeReelAudioTrack = null;
  }

  /// Counts one view per reel per session (the repository dedupes per day) and
  /// records the impression + view-start analytics events (spec §4).
  void _countView(ReelModel reel) {
    if (!_viewsCounted.add(reel.id)) return;
    unawaited(ref.read(reelRepositoryProvider).incrementViewCount(reel.id));
    final notifier = ref.read(reelFeedProvider.notifier);
    notifier.trackImpression(
      reel,
      feedMode: _feedType.name,
    );
    notifier.trackViewStart(reel);
  }

  // --- Duet source playback --------------------------------------------------

  /// Loads/plays the source reel alongside a duet, or tears it down when the
  /// current reel is a plain reel.
  Future<void> _syncDuetSource(ReelModel reel, int requestId) async {
    final duetId = reel.duetOfReelId?.trim() ?? '';
    if (duetId.isEmpty) {
      final old = _duetSourceController;
      _duetSourceController = null;
      _duetSourceReelId = null;
      await old?.dispose();
      if (mounted) setState(() {});
      return;
    }
    if (duetId == _duetSourceReelId) {
      final controller = _duetSourceController;
      if (controller != null && controller.value.isInitialized) {
        if (_paused || _routeCovered) {
          await controller.pause();
        } else if (!controller.value.isPlaying) {
          await controller.play();
        }
      }
      return;
    }

    var sourceUrl = _duetSourceUrlCache[duetId];
    if (sourceUrl == null) {
      try {
        final source = await ref.read(reelRepositoryProvider).getReel(duetId);
        if (source == null) return;
        sourceUrl = source.videoUrl;
        _duetSourceUrlCache[duetId] = sourceUrl;
      } catch (_) {
        return; // Render the duet as a solo video if the source is gone.
      }
    }
    if (!mounted ||
        requestId != _videoRequestId ||
        reel.duetOfReelId?.trim() != duetId) {
      return;
    }

    final old = _duetSourceController;
    _duetSourceController = null;
    _duetSourceReelId = null;
    await old?.dispose();
    try {
      final controller = VideoPlayerController.networkUrl(
        Uri.parse(sourceUrl),
      );
      await controller.initialize();
      await controller.setLooping(true);
      await controller.setVolume(1);
      if (!mounted || requestId != _videoRequestId) {
        await controller.dispose();
        return;
      }
      _duetSourceController = controller;
      _duetSourceReelId = duetId;
      if (!_paused && !_routeCovered) await controller.play();
      setState(() {});
    } catch (_) {
      // Fall back to the solo rendering.
    }
  }

  // --- Watch-time tracking (feeds the For You ranking) ----------------------

  void _startWatchTimer(ReelModel reel) {
    _flushWatchTime();
    _watchedReelId = reel.id;
    _watchedReelCreatorId = reel.creatorId;
    _watchedReelDuration = reel.duration;
    _watchStartedAt = DateTime.now();
  }

  void _flushWatchTime() {
    final reelId = _watchedReelId;
    final creatorId = _watchedReelCreatorId;
    final startedAt = _watchStartedAt;
    final duration = _watchedReelDuration;
    _watchedReelId = null;
    _watchedReelCreatorId = null;
    _watchedReelDuration = 0;
    _watchStartedAt = null;
    if (reelId == null || startedAt == null) return;
    final watched = DateTime.now().difference(startedAt);
    if (watched.inSeconds <= 0) return;
    unawaited(
      ref.read(reelRepositoryProvider).recordWatchTime(
            reelId,
            creatorId ?? '',
            watched,
          ),
    );
    // Analytics events (spec §4): measured foreground watch time, completion,
    // and an early skip. The tracker batches these; it never blocks playback.
    final tracker = ref.read(eventTrackerProvider);
    final completed = duration > 0 && watched.inSeconds >= duration;
    tracker.reelWatchDuration(
      reelId,
      watched.inSeconds,
      durationSeconds: duration,
      completed: completed,
    );
    if (completed) tracker.reelCompletion(reelId);
    // A very short foreground watch on a longer reel counts as a skip signal.
    if (duration > 0 && watched.inSeconds <= 2 && watched.inSeconds < duration) {
      ref
          .read(reelFeedProvider.notifier)
          .trackSkip(reelId, creatorId ?? '');
    }
  }

  // --- Video preloading ------------------------------------------------------

  /// Pre-initializes controllers for the next [_preloadWindow] reels so the
  /// swipe to them is instant (TikTok-style seamless feed).
  void _preloadNextVideos(int index, List<ReelModel> reels) {
    final currentUrl = _controller?.dataSource;
    final wanted = <String>[];
    for (final offset in List.generate(_preloadWindow, (i) => i + 1)) {
      final next = index + offset;
      if (next >= reels.length) break;
      final url = reels[next].videoUrl.trim();
      if (url.isEmpty || url == currentUrl) continue;
      wanted.add(url);
    }
    // Drop preloads that fell outside the window.
    _preloadedControllers.removeWhere((url, controller) {
      if (wanted.contains(url) || url == currentUrl) return false;
      controller.dispose();
      return true;
    });
    for (final url in wanted) {
      if (_preloadedControllers.containsKey(url)) continue;
      final controller = VideoPlayerController.networkUrl(Uri.parse(url));
      _preloadedControllers[url] = controller;
      unawaited(
        controller.initialize().then((_) async {
          // Park the preloaded video paused at zero, muted, ready to go.
          if (_preloadedControllers[url] != controller) return;
          await controller.pause();
          await controller.seekTo(Duration.zero);
        }).catchError((_) {
          final pending = _preloadedControllers.remove(url);
          if (pending == controller) {
            unawaited(controller.dispose());
          } else if (pending != null) {
            _preloadedControllers[url] = pending;
          }
        }),
      );
    }
  }

  void _togglePlay() {
    // On web after a muted autoplay, the first tap enables sound instead of
    // pausing, so the reel keeps playing and the user hears it.
    if (_needsUnmuteGesture) {
      _enableSound();
      return;
    }
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    final duetController = _duetSourceController;
    if (_paused) {
      // Resuming a reel that already ended is an intentional replay (distinct
      // from the auto-loop / auto-advance path) — spec §4.
      final v = controller.value;
      final atEnd = v.duration != Duration.zero &&
          v.position >= v.duration - const Duration(milliseconds: 300);
      if (atEnd) {
        unawaited(controller.seekTo(Duration.zero));
        final reelId = _watchedReelId;
        if (reelId != null) {
          ref
              .read(reelFeedProvider.notifier)
              .trackReplay(reelId, _watchedReelCreatorId ?? '');
        }
      }
    }
    setState(() {
      _paused = !_paused;
      if (_paused) {
        controller.pause();
        duetController?.pause();
        unawaited(_pauseActiveReelAudio());
      } else {
        controller.play();
        duetController?.play();
        unawaited(_resumeActiveReelAudio());
      }
    });
  }

  void _toggleMute() {
    setState(() {
      _soundOff = !_soundOff;
      if (!_soundOff) _needsUnmuteGesture = false;
    });
    _controller?.setVolume(_soundOff || _activeReelAudioTrack != null ? 0 : 1);
    if (_activeReelAudioTrack != null) {
      unawaited(_audioPlayer.setVolume(_soundOff ? 0 : 1));
    }
  }

  /// Enables sound after a web muted-autoplay, using the user's tap/swipe as the
  /// activation gesture (browsers only allow unmuting during user interaction).
  void _enableSound() {
    if (!_needsUnmuteGesture) return;
    _needsUnmuteGesture = false;
    if (_soundOff) setState(() => _soundOff = false);
    final controller = _controller;
    if (controller != null && controller.value.isInitialized) {
      unawaited(controller.setVolume(_activeReelAudioTrack != null ? 0 : 1));
      if (!_paused && !_routeCovered && !controller.value.isPlaying) {
        unawaited(controller.play());
      }
    }
    if (_activeReelAudioTrack != null) {
      unawaited(_audioPlayer.setVolume(1));
      unawaited(_resumeActiveReelAudio());
    }
  }

  void _onPageChanged(int index, List<ReelModel> reels) {
    // Swiping counts as a user gesture, so it also lifts the web muted-autoplay.
    if (_needsUnmuteGesture) _enableSound();
    setState(() {
      _paused = false;
      _hasAutoAdvancedCurrentReel = false;
      _captionExpanded = false;
    });
    if (index < reels.length) {
      _loadVideo(reels[index]);
      _precacheAround(index, reels);
      _preloadNextVideos(index, reels);
    }
    if (index >= reels.length - 2) {
      unawaited(ref.read(reelFeedProvider.notifier).loadMore());
    }
  }

  void _precacheAround(int index, List<ReelModel> reels) {
    for (final offset in const [1, 2]) {
      final next = index + offset;
      if (next >= reels.length) break;
      final url = reels[next].thumbnailUrl?.trim() ?? '';
      if (url.isEmpty) continue;
      unawaited(
        precacheImage(
        CachedNetworkImageProvider(url, maxWidth: 720),
          context,
        ).catchError((_) {}),
      );
    }
  }

  /// Scrolls to and auto-plays the reel requested via [reelFocusRequestProvider]
  /// (set right after publishing, or when a reel is opened from the home For
  /// You feed so it plays inside the Reels tab instead of a separate viewer).
  ///
  /// Retries until the PageController is attached and the feed has loaded; if
  /// the reel is missing from the (possibly cached) feed it refreshes once and
  /// retries, and finally falls back to the standalone reel viewer so the
  /// request is never silently dropped.
  void _consumeFocusRequest([int attempt = 0]) {
    if (!mounted) return;
    final targetId = ref.read(reelFocusRequestProvider);
    if (targetId == null) return;
    if (!_pageController.hasClients) {
      if (attempt < 5) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _consumeFocusRequest(attempt + 1),
        );
      } else {
        _abandonFocusRequest(targetId);
      }
      return;
    }
    final reelsAsync = ref.read(reelFeedProvider);
    final reels = reelsAsync.valueOrNull ?? const <ReelModel>[];
    final index = reels.indexWhere((r) => r.id == targetId);
    if (index < 0) {
      // Feed still loading / empty: wait for the network fetch to land.
      if (reelsAsync.isLoading || reels.isEmpty) {
        _retryFocusRequest(attempt, targetId);
        return;
      }
      // Not in the current (e.g. Following) feed: try the For You feed, which
      // is where reels opened from outside (home feed, publish) land.
      if (_feedType != ReelFeedType.forYou) {
        _setFeedType(ReelFeedType.forYou);
        _retryFocusRequest(attempt, targetId);
        return;
      }
      // For You feed loaded but the reel is missing: refresh once (the feed
      // may be a cached session that predates the reel) and wait for it.
      if (!_didRefreshForFocusRequest) {
        _didRefreshForFocusRequest = true;
        ref.read(reelFeedProvider.notifier).refresh();
        _retryFocusRequest(attempt, targetId);
        return;
      }
      _abandonFocusRequest(targetId);
      return;
    }
    _didRefreshForFocusRequest = false;
    ref.read(reelFocusRequestProvider.notifier).state = null;
    setState(() {
      _paused = false;
      _hasAutoAdvancedCurrentReel = false;
      _captionExpanded = false;
    });
    _pageController.jumpToPage(index);
    _loadVideo(reels[index]);
    _preloadNextVideos(index, reels);
  }

  /// Retries [_consumeFocusRequest] every 250ms for up to ~6 seconds while
  /// the feed is fetching, then gives up on the feed jump.
  void _retryFocusRequest(int attempt, String targetId) {
    if (attempt >= 24) {
      _abandonFocusRequest(targetId);
      return;
    }
    Future.delayed(const Duration(milliseconds: 250), () {
      if (!mounted) return;
      // A different (newer) request may have replaced this one.
      if (ref.read(reelFocusRequestProvider) != targetId) return;
      _consumeFocusRequest(attempt + 1);
    });
  }

  /// Clears the focus request and opens the reel in the standalone viewer
  /// (the reel is not in the reels feed at all).
  void _abandonFocusRequest(String targetId) {
    _didRefreshForFocusRequest = false;
    ref.read(reelFocusRequestProvider.notifier).state = null;
    unawaited(
      _pushPaused(() async {
        await context.push('/reels/${Uri.encodeComponent(targetId)}');
      }),
    );
  }

  Future<void> _goToPage(int delta) async {
    if (!_pageController.hasClients) return;
    final length = ref.read(reelFeedProvider).valueOrNull?.length ?? 0;
    if (length == 0) return;
    final current = (_pageController.page ?? 0).round();
    final target = (current + delta).clamp(0, length - 1);
    if (target == current) return;
    await _pageController.animateToPage(
      target,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  void _handleVideoProgress() {
    final controller = _controller;
    final value = controller?.value;
    if (value == null || !value.isInitialized) return;
    if (_paused || _routeCovered || _scrubbing) return;
    // Keep the reel in the play state by default: recover automatically if the
    // player stopped without the user pausing (lost play race, buffering stall).
    final atEnd = value.duration != Duration.zero &&
        value.position >= value.duration - const Duration(milliseconds: 180);
    if (!value.isPlaying && !atEnd) {
      unawaited(controller!.play());
    }
    if (_hasAutoAdvancedCurrentReel || _autoAdvanceInProgress) return;
    if (value.duration == Duration.zero) return;
    if (value.position >= value.duration - const Duration(milliseconds: 180)) {
      _hasAutoAdvancedCurrentReel = true;
      unawaited(_advanceToNextReel());
    }
  }

  Future<void> _advanceToNextReel() async {
    if (_autoAdvanceInProgress) return;
    _autoAdvanceInProgress = true;
    try {
      final currentPage = _pageController.hasClients
          ? (_pageController.page?.round() ?? 0)
          : 0;
      var reels = ref.read(reelFeedProvider).valueOrNull ?? const <ReelModel>[];
      if (currentPage + 1 >= reels.length) {
        await ref.read(reelFeedProvider.notifier).loadMore();
        if (!mounted) return;
        reels = ref.read(reelFeedProvider).valueOrNull ?? reels;
      }

      if (!_pageController.hasClients || reels.isEmpty) return;
      final nextPage = currentPage + 1 < reels.length
          ? currentPage + 1
          : currentPage;
      if (nextPage == currentPage) {
        await _controller?.seekTo(Duration.zero);
        if (!_paused) {
          await _restartActiveReelAudio();
          await _controller?.play();
        }
        _hasAutoAdvancedCurrentReel = false;
        return;
      }

      await _pageController.animateToPage(
        nextPage,
        duration: const Duration(milliseconds: 360),
        curve: Curves.easeOutCubic,
      );
    } finally {
      _autoAdvanceInProgress = false;
    }
  }

  Future<void> _setPlaybackSpeed(double speed) async {
    setState(() => _playbackSpeed = speed);
    await _controller?.setPlaybackSpeed(speed);
    _toast(speed == 1 ? 'Normal speed' : '${speed}x speed');
  }

  // --- Interactions ---------------------------------------------------------

  void _showHeartBurst(Offset position) {
    _heartBurstTimer?.cancel();
    setState(() {
      _heartBurstPosition = position;
      _heartBurstToken++;
    });
    _heartBurstTimer = Timer(const Duration(milliseconds: 760), () {
      if (!mounted) return;
      setState(() => _heartBurstPosition = null);
    });
  }

  /// Double-tap always *likes* (never unlikes), exactly like TikTok.
  void _doubleTapLike(ReelModel reel) {
    unawaited(HapticFeedback.lightImpact());
    final uid = ref.read(authRepositoryProvider).currentUser?.uid ?? '';
    if (uid.isEmpty) {
      _toast('Sign in to like reels.');
      return;
    }
    if (reel.isLiked) return;
    _toggleLike(reel);
  }

  void _toggleLike(ReelModel reel) {
    final uid = ref.read(authRepositoryProvider).currentUser?.uid ?? '';
    if (uid.isEmpty) {
      _toast('Sign in to like reels.');
      return;
    }
    if (!_pendingLikeIds.add(reel.id)) return;
    unawaited(() async {
      try {
        await ref.read(reelFeedProvider.notifier).toggleLike(reel);
      } catch (_) {
        _toast('Could not update like. Try again.');
      } finally {
        _pendingLikeIds.remove(reel.id);
      }
    }());
  }

  void _toggleSave(ReelModel reel) {
    final uid = ref.read(authRepositoryProvider).currentUser?.uid ?? '';
    if (uid.isEmpty) {
      _toast('Sign in to save reels.');
      return;
    }
    unawaited(() async {
      try {
        await ref.read(reelFeedProvider.notifier).toggleSave(reel);
      } catch (_) {
        _toast('Could not update saved reels.');
      }
    }());
  }

  /// Pauses playback while another page is on top, then resumes.
  Future<void> _pushPaused(Future<void> Function() navigate) async {
    final controller = _controller;
    final wasPlaying = controller?.value.isPlaying ?? false;
    _routeCovered = true;
    if (wasPlaying) await controller?.pause();
    if (_duetSourceController?.value.isPlaying ?? false) {
      await _duetSourceController?.pause();
    }
    await _pauseActiveReelAudio();
    try {
      await navigate();
    } finally {
      _routeCovered = false;
      if (mounted && wasPlaying && !_paused) {
        final current = _controller;
        if (current != null && current.value.isInitialized) {
          await current.play();
          if (_duetSourceController?.value.isInitialized ?? false) {
            unawaited(_duetSourceController!.play());
          }
          await _resumeActiveReelAudio(syncToVideo: true);
        }
      }
    }
  }

  Future<void> _openSound(ReelModel reel) async {
    final sound = ReelSound.fromReel(reel);
    await _pushPaused(() async {
      await context.push(
        '/reels/sound/${Uri.encodeComponent(sound.id)}',
        extra: sound,
      );
    });
    if (mounted) ref.read(reelFeedProvider.notifier).syncReel(reel.id);
  }

  Future<void> _openComments(ReelModel reel) async {
    await showReelCommentsSheet(
      context,
      reel.id,
      allowComments: reel.allowComments,
      onNavigate: (route) => _pushPaused(() async {
        await context.push(route);
      }),
    );
    if (mounted) ref.read(reelFeedProvider.notifier).syncReel(reel.id);
  }

  Future<void> _openProfile(ReelModel reel) async {
    final creatorId = reel.creatorId.trim();
    if (creatorId.isEmpty) return;
    ref.read(reelFeedProvider.notifier).trackProfileVisit(creatorId);
    await _pushPaused(() async {
      await context.push('/profile/${Uri.encodeComponent(creatorId)}');
    });
  }

  Future<void> _openHashtag(String tag) async {
    if (tag.isEmpty) return;
    await _pushPaused(() async {
      await context.push('/hashtag/${Uri.encodeComponent(tag)}');
    });
  }

  // --- Follow ---------------------------------------------------------------

  Future<void> _ensureFollowState(String creatorId) async {
    if (creatorId.isEmpty || _followStates.containsKey(creatorId)) return;
    final uid = ref.read(authRepositoryProvider).currentUser?.uid ?? '';
    if (uid.isEmpty || uid == creatorId) return;
    try {
      final repo = ref.read(followRepositoryProvider);
      final following = await repo.isFollowing(uid, creatorId);
      var state = following ? _FollowState.following : _FollowState.none;
      if (!following) {
        final requested = await repo
            .isFollowRequestedStream(uid, creatorId)
            .first;
        if (requested) state = _FollowState.requested;
      }
      if (mounted) setState(() => _followStates[creatorId] = state);
    } catch (_) {
      // Badge falls back to "follow".
    }
  }

  Future<void> _toggleFollow(ReelModel reel) async {
    final creatorId = reel.creatorId;
    final uid = ref.read(authRepositoryProvider).currentUser?.uid ?? '';
    if (creatorId.isEmpty || uid.isEmpty || uid == creatorId) return;
    if (!_followBusy.add(creatorId)) return;
    final state = _followStates[creatorId] ?? _FollowState.none;
    try {
      if (state == _FollowState.requested) {
        _toast('Follow request is pending.');
        return;
      }
      final repo = ref.read(followRepositoryProvider);
      if (state == _FollowState.following) {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(
              'Unfollow @${reel.creator?.username ?? 'this creator'}?',
            ),
            content: const Text(
              'Their reels will stop appearing in Following.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Unfollow'),
              ),
            ],
          ),
        );
        if (confirmed != true || !mounted) return;
        await repo.unfollowUser(currentUid: uid, targetUid: creatorId);
        if (!mounted) return;
        setState(() => _followStates[creatorId] = _FollowState.none);
        if (_feedType == ReelFeedType.following) {
          unawaited(ref.read(reelFeedProvider.notifier).refresh());
        }
        return;
      }
      final isPrivate = reel.creator?.isPrivate ?? false;
      await repo.followUser(
        currentUid: uid,
        targetUid: creatorId,
        isTargetPrivate: isPrivate,
      );
      if (!mounted) return;
      unawaited(HapticFeedback.mediumImpact());
      setState(
        () => _followStates[creatorId] = isPrivate
            ? _FollowState.requested
            : _FollowState.following,
      );
      if (isPrivate) _toast('Follow request sent');
    } catch (_) {
      _toast('Could not update follow. Try again.');
    } finally {
      _followBusy.remove(creatorId);
    }
  }

  // --- Long-press options ---------------------------------------------------

  Future<void> _showOptions(ReelModel reel) async {
    final liveSavedIds =
        ref.read(savedReelIdsProvider).valueOrNull ?? const <String>{};
    final isSaved = liveSavedIds.isEmpty
        ? reel.isSaved
        : liveSavedIds.contains(reel.id);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.palette.elevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) {
        final palette = context.palette;
        Widget speedChip(double speed) {
          final selected = _playbackSpeed == speed;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text('${speed == 1 ? '1' : speed}x'),
              selected: selected,
              onSelected: (_) {
                Navigator.of(sheetContext).pop();
                unawaited(_setPlaybackSpeed(speed));
              },
              selectedColor: palette.brand,
              labelStyle: TextStyle(
                color: selected ? Colors.white : palette.textPrimary,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
              side: BorderSide(color: palette.border),
              backgroundColor: palette.surface,
              showCheckmark: false,
            ),
          );
        }

        Widget tile({
          required IconData icon,
          required String label,
          required VoidCallback onTap,
          Color? color,
        }) {
          return ListTile(
            dense: true,
            leading: Icon(icon, size: 21, color: color ?? palette.textPrimary),
            title: Text(
              label,
              style: TextStyle(
                color: color ?? palette.textPrimary,
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
              ),
            ),
            onTap: onTap,
          );
        }

        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: palette.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Playback speed',
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (final speed in const [0.5, 1.0, 1.5, 2.0])
                      speedChip(speed),
                  ],
                ),
                const SizedBox(height: 6),
                Divider(height: 1, color: palette.border),
                tile(
                  icon: Icons.visibility_off_outlined,
                  label: 'Not interested',
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    ref.read(reelFeedProvider.notifier).removeReel(reel);
                    _toast('Got it — we will show fewer reels like this.');
                  },
                ),
                if (reel.allowDuet && !reel.isDuet)
                  tile(
                    icon: Icons.grid_view_rounded,
                    label: 'Duet with this reel',
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      unawaited(
                        _pushPaused(() async {
                          await context.push(
                            '/reels/camera',
                            extra: {
                              'duetOfReelId': reel.id,
                              'duetVideoUrl': reel.videoUrl,
                            },
                          );
                        }),
                      );
                    },
                  ),
                tile(
                  icon: isSaved
                      ? Icons.bookmark_remove_rounded
                      : Icons.bookmark_add_outlined,
                  label: isSaved ? 'Remove from saved' : 'Save this reel',
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _toggleSave(reel);
                  },
                ),
                tile(
                  icon: Icons.link_rounded,
                  label: 'Copy link',
                  onTap: () async {
                    Navigator.of(sheetContext).pop();
                    final link = reelShareLink(reel);
                    await Clipboard.setData(ClipboardData(text: link));
                    try {
                      await ref
                          .read(reelRepositoryProvider)
                          .incrementShareCount(reel.id);
                      ref.read(reelFeedProvider.notifier).syncReel(reel.id);
                    } catch (_) {}
                    _toast('Link copied to clipboard');
                  },
                ),
                tile(
                  icon: Icons.flag_outlined,
                  label: 'Report',
                  color: palette.negative,
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    unawaited(showReelReportDialog(context, ref, reel.id));
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // --- Page ----------------------------------------------------------------

  Widget _reelPage(ReelModel reel, Set<String> liveSavedIds) {
    // Prefer the live bookmark set; fall back to the reel's own flag while the
    // stream is still warming up so the icon is never wrong on first paint.
    final isSaved = liveSavedIds.isEmpty
        ? reel.isSaved
        : liveSavedIds.contains(reel.id);
    final controller = _controller;
    final ready =
        controller != null &&
        controller.value.isInitialized &&
        controller.dataSource == reel.videoUrl;
    final creator = reel.creator;
    final username = creator?.username.isNotEmpty == true
        ? creator!.username
        : reel.creatorId;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return GestureDetector(
      onTap: ready
          ? _togglePlay
          : _failedVideoUrl == reel.videoUrl
          ? () => _loadVideo(reel)
          : null,
      onDoubleTapDown: (details) => _showHeartBurst(details.localPosition),
      onDoubleTap: () => _doubleTapLike(reel),
      onLongPress: () => _showOptions(reel),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Container(color: _mediaInk),
          // Duet reels render side-by-side: source reel left, this reel right.
          if (ready)
            _videoStage(controller, reel)
          else if (_failedVideoUrl == reel.videoUrl)
            const Center(
              child: Text(
                'Video could not be played. Tap to retry.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontSize: 12),
              ),
            )
          else
            _thumbnail(reel),
          if (!ready && _failedVideoUrl != reel.videoUrl)
            const Center(
              child: SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white70,
                ),
              ),
            ),
          if (_paused && ready)
            Center(
              child: AnimatedScale(
                scale: 1,
                duration: const Duration(milliseconds: 180),
                child: Container(
                  width: 74,
                  height: 74,
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.32),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.play_arrow_rounded,
                    size: 46,
                    color: Colors.white70,
                  ),
                ),
              ),
            ),
          // Live buffering spinner (network stalls mid-reel).
          if (ready)
            AnimatedBuilder(
              animation: controller,
              builder: (context, _) => IgnorePointer(
                child: AnimatedOpacity(
                  opacity: controller.value.isBuffering && !_paused ? 1 : 0,
                  duration: const Duration(milliseconds: 160),
                  child: const Center(
                    child: SizedBox(
                      width: 34,
                      height: 34,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: Colors.white70,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.18),
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.72),
                  ],
                  stops: const [0, 0.45, 1],
                ),
              ),
            ),
          ),
          if (_heartBurstPosition case final position?)
            Positioned(
              left: (position.dx - 52).clamp(
                0.0,
                MediaQuery.sizeOf(context).width - 104,
              ),
              top: (position.dy - 52).clamp(
                MediaQuery.paddingOf(context).top,
                MediaQuery.sizeOf(context).height - 104,
              ),
              child: IgnorePointer(
                child: TweenAnimationBuilder<double>(
                  key: ValueKey(_heartBurstToken),
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 720),
                  curve: Curves.easeOutCubic,
                  builder: (context, progress, child) => Opacity(
                    opacity: 1 - progress,
                    child: Transform.translate(
                      offset: Offset(0, -42 * progress),
                      child: Transform.scale(
                        scale: 0.45 + math.sin(math.pi * progress) * 1.05,
                        child: child,
                      ),
                    ),
                  ),
                  child: const Icon(
                    Icons.favorite_rounded,
                    size: 92,
                    color: Color(0xFFFF3F74),
                    shadows: [Shadow(color: Color(0xAAFF2E72), blurRadius: 24)],
                  ),
                ),
              ),
            ),
          // Creator / caption / sound
          Positioned(
            left: 14,
            right: 82,
            bottom: bottomInset + 30,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(
                  onTap: () => _openProfile(reel),
                  child: Text(
                    '@$username',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      shadows: [Shadow(color: Colors.black54, blurRadius: 8)],
                    ),
                  ),
                ),
                if (reel.caption.trim().isNotEmpty) ...[
                  const SizedBox(height: 5),
                  _ExpandableCaption(
                    key: ValueKey('caption-${reel.id}'),
                    text: reel.caption.trim(),
                    expanded: _captionExpanded,
                    onToggle: () =>
                        setState(() => _captionExpanded = !_captionExpanded),
                    onOpenHashtag: (tag) => unawaited(_openHashtag(tag)),
                  ),
                ],
                const SizedBox(height: 9),
                SoundMarquee(
                  text: ReelSound.labelFor(reel),
                  playing: ready && !_paused,
                  onTap: () => unawaited(_openSound(reel)),
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Colors.white,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          // Action rail
          Positioned(
            right: 6,
            bottom: bottomInset + 34,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _railAvatar(reel, username),
                const SizedBox(height: 18),
                _railButton(
                  icon: reel.isLiked
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  color: reel.isLiked ? _likeRed : Colors.white,
                  label: formatReelCount(reel.likes),
                  bounceKey: ValueKey('like-${reel.id}-${reel.isLiked}'),
                  onTap: () => _toggleLike(reel),
                ),
                const SizedBox(height: 17),
                _railButton(
                  icon: Icons.chat_bubble_rounded,
                  color: Colors.white,
                  label: formatReelCount(reel.comments),
                  onTap: () => unawaited(_openComments(reel)),
                ),
                const SizedBox(height: 17),
                _railButton(
                  icon: isSaved
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                  color: isSaved ? _savedYellow : Colors.white,
                  label: formatReelCount(reel.saves),
                  bounceKey: ValueKey('save-${reel.id}-$isSaved'),
                  onTap: () => _toggleSave(reel),
                ),
                const SizedBox(height: 17),
                _railButton(
                  icon: Icons.share_rounded,
                  color: Colors.white,
                  label: formatReelCount(reel.shares),
                  onTap: () =>
                      unawaited(showReelShareSheet(context, ref, reel)),
                ),
                const SizedBox(height: 16),
                SpinningSoundDisc(
                  imageUrl: creator?.profileImageUrl ?? reel.thumbnailUrl,
                  spinning: ready && !_paused,
                  size: 44,
                  onTap: () => unawaited(_openSound(reel)),
                ),
              ],
            ),
          ),
          // Scrubber
          if (ready)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: SafeArea(
                top: false,
                bottom: true,
                child: ReelSeekBar(
                  controller: controller,
                  onScrubChanged: (scrubbing) => _scrubbing = scrubbing,
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Full-bleed solo video, or the TikTok-style side-by-side duet layout.
  Widget _videoStage(VideoPlayerController controller, ReelModel reel) {
    Widget solo = FittedBox(
      fit: BoxFit.cover,
      child: SizedBox(
        width: controller.value.size.width,
        height: controller.value.size.height,
        child: VideoPlayer(controller),
      ),
    );
    final duetController = _duetSourceController;
    final isDuetOnScreen = reel.isDuet &&
        duetController != null &&
        duetController.value.isInitialized &&
        _duetSourceReelId == reel.duetOfReelId;
    if (!isDuetOnScreen) return solo;

    Widget sourceSide = FittedBox(
      fit: BoxFit.cover,
      clipBehavior: Clip.hardEdge,
      child: SizedBox(
        width: duetController.value.size.width,
        height: duetController.value.size.height,
        child: VideoPlayer(duetController),
      ),
    );
    return Row(
      children: [
        Expanded(child: sourceSide),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(left: 2),
            child: solo,
          ),
        ),
      ],
    );
  }

  Widget _railAvatar(ReelModel reel, String username) {
    final creator = reel.creator;
    final uid = ref.read(authRepositoryProvider).currentUser?.uid ?? '';
    final isMine = uid.isNotEmpty && uid == reel.creatorId;
    final state = _followStates[reel.creatorId] ?? _FollowState.none;
    final busy = _followBusy.contains(reel.creatorId);

    return SizedBox(
      width: 52,
      height: 58,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          GestureDetector(
            onTap: () => _openProfile(reel),
            child: Container(
              padding: const EdgeInsets.all(1.5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 1.4),
              ),
              child: AvatarWidget(
                photoUrl: creator?.profileImageUrl,
                name: creator?.displayName ?? username,
                radius: 21,
              ),
            ),
          ),
          if (!isMine)
            Positioned(
              bottom: 0,
              child: GestureDetector(
                onTap: busy ? null : () => _toggleFollow(reel),
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: state == _FollowState.following
                        ? Colors.white
                        : _likeRed,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.black.withValues(alpha: 0.18),
                    ),
                  ),
                  child: busy
                      ? const Padding(
                          padding: EdgeInsets.all(5),
                          child: CircularProgressIndicator(
                            strokeWidth: 1.6,
                            color: Colors.white,
                          ),
                        )
                      : Icon(
                          state == _FollowState.following
                              ? Icons.check_rounded
                              : state == _FollowState.requested
                              ? Icons.schedule_rounded
                              : Icons.add_rounded,
                          size: 14,
                          color: state == _FollowState.following
                              ? Colors.black87
                              : Colors.white,
                        ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _railButton({
    required IconData icon,
    required Color color,
    required String label,
    required VoidCallback onTap,
    Key? bounceKey,
  }) {
    Widget iconWidget = Icon(
      icon,
      size: 27,
      color: color,
      shadows: const [Shadow(color: Colors.black45, blurRadius: 6)],
    );
    if (bounceKey != null) {
      iconWidget = TweenAnimationBuilder<double>(
        key: bounceKey,
        tween: Tween(begin: 0.7, end: 1.0),
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutBack,
        builder: (context, scale, child) =>
            Transform.scale(scale: scale, child: child),
        child: iconWidget,
      );
    }
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          iconWidget,
          const SizedBox(height: 5),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Colors.white,
              shadows: [Shadow(color: Colors.black54, blurRadius: 6)],
            ),
          ),
        ],
      ),
    );
  }

  Widget _thumbnail(ReelModel reel) {
    final url = reel.thumbnailUrl;
    if (url == null || url.isEmpty) {
      return const ColoredBox(color: _mediaInk);
    }
    return CachedNetworkImage(
      imageUrl: url,
      fit: BoxFit.cover,
      // Full-screen video stills: decode near display size, not full res.
      memCacheWidth: 720,
      maxWidthDiskCache: 1080,
      placeholder: (_, __) => const ColoredBox(color: _mediaInk),
      errorWidget: (_, __, ___) => const ColoredBox(color: _mediaInk),
    );
  }
}

/// Caption that expands on tap, keeps hashtags tappable and shows TikTok's
/// inline "… more" / "less" affordance.
class _ExpandableCaption extends StatefulWidget {
  const _ExpandableCaption({
    super.key,
    required this.text,
    required this.expanded,
    required this.onToggle,
    required this.onOpenHashtag,
  });

  final String text;
  final bool expanded;
  final VoidCallback onToggle;
  final ValueChanged<String> onOpenHashtag;

  @override
  State<_ExpandableCaption> createState() => _ExpandableCaptionState();
}

class _ExpandableCaptionState extends State<_ExpandableCaption> {
  static const TextStyle _style = TextStyle(
    fontSize: 13,
    height: 1.35,
    color: Colors.white,
    shadows: [Shadow(color: Colors.black54, blurRadius: 8)],
  );
  static const TextStyle _strong = TextStyle(
    fontSize: 13,
    height: 1.35,
    color: Colors.white,
    fontWeight: FontWeight.w800,
    shadows: [Shadow(color: Colors.black54, blurRadius: 8)],
  );

  final Map<String, TapGestureRecognizer> _tagRecognizers = {};
  late final TapGestureRecognizer _toggleRecognizer = TapGestureRecognizer()
    ..onTap = widget.onToggle;

  @override
  void dispose() {
    for (final recognizer in _tagRecognizers.values) {
      recognizer.dispose();
    }
    _toggleRecognizer.dispose();
    super.dispose();
  }

  List<InlineSpan> _spansFor(String text) {
    final spans = <InlineSpan>[];
    final pattern = RegExp(r'#[\w\u0900-\u097F]+');
    var last = 0;
    for (final match in pattern.allMatches(text)) {
      if (match.start > last) {
        spans.add(TextSpan(text: text.substring(last, match.start)));
      }
      final tag = match.group(0)!;
      final recognizer = _tagRecognizers.putIfAbsent(
        tag,
        () => TapGestureRecognizer(),
      )..onTap = () => widget.onOpenHashtag(tag.substring(1));
      spans.add(TextSpan(text: tag, style: _strong, recognizer: recognizer));
      last = match.end;
    }
    if (last < text.length) {
      spans.add(TextSpan(text: text.substring(last)));
    }
    return spans;
  }

  String _trimToFit(String text, double maxWidth) {
    var low = 0;
    var high = text.length;
    while (low < high) {
      final mid = (low + high + 1) ~/ 2;
      final candidate = '${text.substring(0, mid).trimRight()}… more';
      final painter = TextPainter(
        text: TextSpan(text: candidate, style: _style),
        maxLines: 2,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: maxWidth);
      if (painter.didExceedMaxLines) {
        high = mid - 1;
      } else {
        low = mid;
      }
    }
    return text.substring(0, low).trimRight();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        if (maxWidth <= 0 || widget.text.isEmpty) {
          return const SizedBox.shrink();
        }
        final measured = TextPainter(
          text: TextSpan(text: widget.text, style: _style),
          maxLines: 2,
          textDirection: Directionality.of(context),
        )..layout(maxWidth: maxWidth);
        final overflows = measured.didExceedMaxLines;

        if (!overflows) {
          return Text.rich(
            TextSpan(style: _style, children: _spansFor(widget.text)),
          );
        }

        if (widget.expanded) {
          return Text.rich(
            TextSpan(
              style: _style,
              children: [
                ..._spansFor(widget.text),
                TextSpan(
                  text: '  less',
                  style: _strong,
                  recognizer: _toggleRecognizer,
                ),
              ],
            ),
          );
        }

        final fitted = _trimToFit(widget.text, maxWidth);
        return GestureDetector(
          onTap: widget.onToggle,
          child: Text.rich(
            TextSpan(
              style: _style,
              children: [
                ..._spansFor(fitted),
                if (fitted.isEmpty) TextSpan(text: widget.text),
                const TextSpan(text: '… '),
                TextSpan(
                  text: 'more',
                  style: _strong,
                  recognizer: _toggleRecognizer,
                ),
              ],
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        );
      },
    );
  }
}
