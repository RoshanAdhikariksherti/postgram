import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/effects/floating_heart.dart';
import 'package:postgram/core/motion/motion.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/live/models/live_stream_model.dart';
import 'package:postgram/features/live/providers/live_stream_providers.dart';
import 'package:postgram/features/live/repositories/live_stream_repository.dart';
import 'package:postgram/features/live/services/live_webrtc_service.dart';
import 'package:postgram/features/live/widgets/live_effects.dart';
import 'package:postgram/features/live/widgets/live_emoji_rain.dart';
import 'package:postgram/features/live/widgets/live_gift_burst.dart';
import 'package:postgram/features/live/widgets/live_gift_catalog.dart';
import 'package:postgram/features/live/widgets/live_tiktok_chat.dart';
import 'package:postgram/features/live/widgets/live_tiktok_effect_picker.dart';
import 'package:postgram/features/live/widgets/live_tiktok_effects.dart';
import 'package:postgram/features/live/widgets/live_overlays.dart';
import 'package:postgram/features/followers/repositories/follow_repository.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';
import 'package:postgram/features/messaging/repositories/chat_repository.dart';
import 'package:postgram/shared/models/message_model.dart' as msg;
import 'package:postgram/shared/models/user_profile.dart';

const Color _bgDark = Color(0xFF0F0B1E);
const Color _accentViolet = Color(0xFF7C3AED);
const Color _liveRed = Color(0xFFEF4444);

class LiveStreamViewerScreen extends ConsumerStatefulWidget {
  final String? streamId;
  final String? hostUsername;
  final String? hostAvatar;
  final bool isActive;
  final bool isTabRoot;
  final VoidCallback? onNextLive;

  const LiveStreamViewerScreen({
    super.key,
    this.streamId,
    this.hostUsername,
    this.hostAvatar,
    this.isActive = true,
    this.isTabRoot = false,
    this.onNextLive,
  });

  @override
  ConsumerState<LiveStreamViewerScreen> createState() =>
      _LiveStreamViewerScreenState();
}

class _LiveStreamViewerScreenState extends ConsumerState<LiveStreamViewerScreen>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  final _rtc = LiveWebRTCService.instance;
  bool _isFollowing = false;
  bool _joined = false;
  bool _mediaReady = false;
  bool _streamEnded = false;
  bool _connecting = false;
  /// True when this account is the host of the stream being viewed. The
  /// viewer must not run WebRTC `watch()` in that case because the shared
  /// LiveWebRTCService singleton would tear down the ongoing host broadcast
  /// and the screen would stay on "Connecting…" forever.
  bool _isOwnStream = false;
  bool _followingBusy = false;
  bool _followRequested = false;
  /// Monotonic token for join/open attempts. Incremented whenever this page
  /// stops being the active viewer (swipe away, leave, dispose). A pending
  /// `_joinAndOpen`/`_openMedia` from a previous activation must bail once its
  /// token is stale — otherwise its late `LiveWebRTCService.watch()` would
  /// tear down the session of the page that is now on screen and that page
  /// would hang on "Connecting…" forever.
  int _joinGeneration = 0;
  /// Auto-retry budget: the first connect timeout gets one silent reconnect
  /// attempt before surfacing the "did not connect" error to the user.
  bool _autoRetriedConnect = false;
  int _likesCount = 0;
  LiveStreamRepository? _repo;
  StreamSubscription<void>? _remoteSub;
  StreamSubscription<String>? _endedSub;
  StreamSubscription<String>? _errorSub;
  Timer? _connectTimeout;
  String? _notice;
  final List<FloatingHeartData> _hearts = [];
  int _heartSeq = 0;

  // TikTok style features
  LiveTikTokEffect _currentEffect = LiveTikTokEffect.original;
  bool _showEffectPicker = false;
  late AnimationController _livePulseController;
  late AnimationController _viewerCountController;
  int _displayViewerCount = 0;
  int _peakViewerCount = 0;
  List<StreamOverlay> _activeOverlays = [];
  Timer? _viewerCountTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _repo = ref.read(liveStreamRepositoryProvider);

    // Initialize animation controllers
    _livePulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    // Only animate the LIVE pulse for the page that is actually on screen;
    // a PageView keeps neighbours mounted and a per-frame pulse on each one
    // saturates the raster thread on low-end devices during scroll.
    if (widget.isActive) _livePulseController.repeat(reverse: true);

    _viewerCountController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );

    final id = widget.streamId;
    if (id != null && widget.isActive) {
      unawaited(_joinAndOpen(id));
    }
  }

  @override
  void didUpdateWidget(covariant LiveStreamViewerScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final id = widget.streamId;
    if (id == null) return;
    if (!oldWidget.isActive && widget.isActive) {
      if (!_livePulseController.isAnimating) {
        _livePulseController.repeat(reverse: true);
      }
      unawaited(_joinAndOpen(id));
    } else if (oldWidget.isActive && !widget.isActive) {
      _livePulseController.stop();
      _leaveCurrentStream(id);
    }
  }

  void _leaveCurrentStream(String id) {
    // Invalidate any in-flight join for this page so a slow Firestore await
    // can no longer issue a stale watch() after this page went inactive.
    _joinGeneration++;
    _connectTimeout?.cancel();
    _remoteSub?.cancel();
    _endedSub?.cancel();
    _errorSub?.cancel();
    if (_joined) {
      _joined = false;
      unawaited(_repo?.leaveStream(id).catchError((_) {}) ?? Future.value());
    }
    if (!_isOwnStream) {
      unawaited(_rtc.leaveStream(streamId: id));
    }
    if (mounted) {
      setState(() {
        _mediaReady = false;
        _connecting = false;
      });
    }
  }

  Future<void> _joinAndOpen(String streamId) async {
    final generation = ++_joinGeneration;
    _autoRetriedConnect = false;
    try {
      // Stream lookup and the join write are independent — run them in
      // parallel so reconnecting doesn't pay two serial round-trips.
      final joinTask = _repo!.joinStream(streamId).catchError((_) {});
      final streamTask = _repo!.getFreshLiveStream(streamId);
      final stream = await streamTask;
      await joinTask;
      if (!mounted || generation != _joinGeneration) return;
      if (stream == null) {
        setState(() {
          _streamEnded = true;
          _notice = 'This live has ended or the host is offline.';
        });
        return;
      }
      // Track the highest concurrent viewer count for the stream summary.
      // Best-effort: a rules denial or offline write must never surface as an
      // unhandled async error in the logs.
      unawaited(
        _repo!.updatePeakViewers(
          streamId,
          stream.viewerCount + 1,
        ).catchError((_) {}),
      );
      _joined = true;
      unawaited(_loadFollowState(stream.hostUid));
      final me = ref.read(authRepositoryProvider).currentUser;
      if (me != null && me.uid == stream.hostUid) {
        // Viewing our own broadcast: reuse the host's local preview instead
        // of joining via WebRTC (watch() would kill the host session).
        _isOwnStream = true;
        if (mounted) {
          setState(() {
            _mediaReady = _rtc.hasLocalVideo;
            _connecting = false;
            _notice = _rtc.hasLocalVideo
                ? null
                : 'Your live video is broadcasting on another screen.';
          });
        } else {
          _mediaReady = _rtc.hasLocalVideo;
          _connecting = false;
        }
      } else {
        await _openMedia(streamId, generation: generation);
      }

      // Initialize overlays
      if (mounted && generation == _joinGeneration) {
        _initializeOverlays(stream);
      }
    } catch (error) {
      debugPrint('Could not join live room: $error');
      if (!mounted || generation != _joinGeneration) return;
      setState(() {
        _connecting = false;
        _notice = 'Could not join this live. Check your connection and retry.';
      });
    }
  }

  void _initializeOverlays(LiveStreamModel stream) {
    _activeOverlays = [
      StreamOverlay(
        id: 'liveBadge',
        type: 'liveBadge',
        position: OverlayPosition.topLeft,
        data: {'viewerCount': stream.viewerCount},
      ),
      StreamOverlay(
        id: 'viewerCounter',
        type: 'viewerCounter',
        position: OverlayPosition.topCenter,
        data: ViewerCounterData(
          count: stream.viewerCount,
          animated: true,
        ).toMap(),
      ),
      StreamOverlay(
        id: 'lowerThird',
        type: 'lowerThird',
        position: OverlayPosition.bottomLeft,
        data: LowerThirdData(
          name: stream.hostUsername,
          displayName: stream.hostDisplayName,
          title: 'Live now',
          verified: false,
          vipLevel: 0,
        ).toMap(),
      ),
    ];
  }

  Future<void> _loadFollowState(String hostUid) async {
    final me = ref.read(authRepositoryProvider).currentUser;
    if (me == null || hostUid.isEmpty || me.uid == hostUid) return;
    try {
      final following = await ref
          .read(followRepositoryProvider)
          .isFollowing(me.uid, hostUid);
      if (mounted) setState(() => _isFollowing = following);
    } catch (_) {}
  }

  Future<void> _toggleFollow(LiveStreamModel? stream) async {
    final me = ref.read(authRepositoryProvider).currentUser;
    final hostUid = stream?.hostUid ?? '';
    if (me == null || hostUid.isEmpty || me.uid == hostUid || _followingBusy) {
      return;
    }
    setState(() => _followingBusy = true);
    try {
      final repository = ref.read(followRepositoryProvider);
      if (_isFollowing) {
        await repository.unfollowUser(currentUid: me.uid, targetUid: hostUid);
        if (mounted) setState(() => _isFollowing = false);
      } else {
        final profile = await ref
            .read(profileRepositoryProvider)
            .getUserProfile(hostUid);
        await repository.followUser(
          currentUid: me.uid,
          targetUid: hostUid,
          isTargetPrivate: profile?.isPrivate ?? false,
        );
        if (mounted) {
          setState(() {
            _isFollowing = !(profile?.isPrivate ?? false);
            _followRequested = profile?.isPrivate ?? false;
          });
        }
        if (widget.streamId != null) {
          await _repo?.sendChatMessage(
            streamId: widget.streamId!,
            userId: me.uid,
            username: me.displayName ?? me.email?.split('@').first ?? 'Viewer',
            photoUrl: me.photoURL,
            text: 'started following the host',
            kind: 'follow',
          );
        }
      }
    } catch (error) {
      debugPrint('Live follow action failed: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not update your follow.')),
        );
      }
    } finally {
      if (mounted) setState(() => _followingBusy = false);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _joined &&
        !_streamEnded &&
        !_isOwnStream) {
      final id = widget.streamId;
      if (id != null) unawaited(_retryMedia(id));
    }
  }

  /// Real WebRTC media: answers the host's offer and renders the live video.
  Future<void> _openMedia(String streamId, {int? generation}) async {
    await _remoteSub?.cancel();
    await _endedSub?.cancel();
    await _errorSub?.cancel();
    _connectTimeout?.cancel();
    if (generation != null && generation != _joinGeneration) return;
    if (mounted) {
      setState(() {
        _connecting = true;
        _mediaReady = false;
        _streamEnded = false;
        _notice = null;
      });
    }
    try {
      await _rtc.ensureRenderers();
      _remoteSub = _rtc.remoteReady.listen((_) {
        _connectTimeout?.cancel();
        if (mounted) {
          setState(() {
            _mediaReady = true;
            _connecting = false;
            _notice = null;
          });
        }
      });
      _endedSub = _rtc.ended.listen((_) {
        _connectTimeout?.cancel();
        if (mounted) {
          setState(() {
            _streamEnded = true;
            _mediaReady = false;
            _connecting = false;
            _notice = 'This live stream has ended.';
          });
        }
      });
      _errorSub = _rtc.errors.listen((message) {
        _connectTimeout?.cancel();
        if (mounted) {
          setState(() {
            _notice = message;
            _connecting = false;
          });
        }
      });
      // Start the connect budget BEFORE awaiting watch(): the shared
      // singleton serializes sessions, and a queued/hanging watch() (e.g.
      // blocked on a slow Firestore delete or peer close inside the service)
      // must never leave this page stuck on an infinite "Connecting…"
      // spinner. The timer covers renderer init + session queue + handshake.
      _connectTimeout = Timer(const Duration(seconds: 20), () {
        if (!mounted || _mediaReady || _streamEnded) return;
        if (generation != null && generation != _joinGeneration) return;
        debugPrint(
          'Live connect timed out for $streamId (mediaReady=$_mediaReady)',
        );
        // One silent auto-reconnect before giving up — slow ICE (first
        // TURN allocation, cellular NAT) often succeeds on the second try.
        if (!_autoRetriedConnect) {
          _autoRetriedConnect = true;
          debugPrint('Auto-retrying live connect for $streamId');
          // _retryMedia bails while a connect is in flight — clear it first.
          setState(() => _connecting = false);
          unawaited(_retryMedia(streamId));
          return;
        }
        setState(() {
          _connecting = false;
          _notice = 'The host video did not connect. Try reconnecting.';
        });
      });
      // The shared singleton service serializes sessions; re-check staleness
      // after the await because a queued watch() from this page must never
      // run once another page took over the session.
      if (generation != null && generation != _joinGeneration) return;
      await _rtc.watch(streamId);
      if (generation != null && generation != _joinGeneration) {
        // We went inactive while waiting for the session lock — hand the
        // service back so it does not stay joined to an off-screen stream.
        // (leaveStream ignores ids that no longer match the active session.)
        unawaited(_rtc.leaveStream(streamId: streamId));
        return;
      }
    } catch (error) {
      debugPrint('Live media open failed for $streamId: $error');
      if (!mounted) return;
      if (generation != null && generation != _joinGeneration) return;
      setState(() {
        _connecting = false;
        _notice =
            'Live video is unavailable. Check your connection and retry.';
      });
    }
  }

  Future<void> _retryMedia(String streamId) async {
    if (_connecting || !mounted) return;
    setState(() {
      _connecting = true;
      _notice = null;
    });
    try {
      final stream = await _repo?.getFreshLiveStream(streamId);
      if (!mounted) return;
      if (stream == null) {
        setState(() {
          _connecting = false;
          _streamEnded = true;
          _notice = 'This live has ended or the host is offline.';
        });
        return;
      }
      await _openMedia(streamId, generation: _joinGeneration);
    } catch (error) {
      debugPrint('Live reconnect failed: $error');
      if (mounted) {
        setState(() {
          _connecting = false;
          _notice = 'Could not reconnect. Try again in a moment.';
        });
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // Invalidate in-flight joins: a disposed page must never enqueue a
    // watch() after its leaveStream().
    _joinGeneration++;
    _connectTimeout?.cancel();
    _viewerCountTimer?.cancel();
    _livePulseController.dispose();
    _viewerCountController.dispose();
    final id = widget.streamId;
    if (_joined && id != null) {
      unawaited(_repo?.leaveStream(id).catchError((_) {}) ?? Future.value());
    }
    // Leaving our own broadcast must not tear down the host session that is
    // still running in LiveWebRTCService on this device.
    if (!_isOwnStream) {
      unawaited(_rtc.leaveStream(streamId: id));
    }
    _remoteSub?.cancel();
    _endedSub?.cancel();
    _errorSub?.cancel();
    super.dispose();
  }

  String _fmtCount(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return '$n';
  }

  /// One-tap emoji reaction: posts the emoji to live chat for everyone.
  void _sendQuickReaction(String emoji) {
    final id = widget.streamId;
    if (id == null) return;
    final user = ref.read(authRepositoryProvider).currentUser;
    _repo?.sendChatMessage(
      streamId: id,
      userId: user?.uid ?? '',
      username: user?.displayName ?? user?.email ?? 'you',
      text: emoji,
      kind: 'emoji',
    );
  }

  /// Double-tap: counts a like and, unless reduced motion is on, floats hearts.
  void _burstHearts() {
    final rnd = math.Random();
    final showHeart = !Motion.reduced(context);
    setState(() {
      _likesCount++;
      if (!showHeart) return;
      _hearts.add(
        FloatingHeartData(
          id: _heartSeq++,
          left: rnd.nextDouble(),
          color: const [
            Color(0xFFF43F5E),
            Color(0xFFEC4899),
            Color(0xFFA855F7),
            Color(0xFF38BDF8),
          ][rnd.nextInt(4)],
        ),
      );
    });
  }

  void _sendLike() {
    _burstHearts();
    _sendQuickReaction('❤️');
  }

  void _removeHeart(int id) {
    if (!mounted) return;
    setState(() => _hearts.removeWhere((h) => h.id == id));
  }

  /// Swipe up/down moves to another live stream so viewers keep watching.
  void _onVerticalSwipe(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    if (velocity.abs() < 350) return;
    final id = widget.streamId;
    final streams = ref.read(liveNowProvider).valueOrNull ?? const [];
    final others = streams.where((s) => s.id != id).toList();
    if (others.isEmpty) return;
    final next = velocity < 0 ? others.first : others.last;
    context.pushReplacement('/live/${next.id}');
  }

  Future<void> _shareStream(LiveStreamModel? stream) async {
    final id = widget.streamId;
    if (id == null) return;
    final title = stream?.title ?? 'Live on Postgram';
    final text = 'Watch "$title" live on Postgram! Stream ID: $id';
    final me = ref.read(authRepositoryProvider).currentUser;
    if (me == null) return;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF1A162B),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.6,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Text(
                    'Share live',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: _accentViolet,
                    child: Icon(Icons.link_rounded, color: Colors.white),
                  ),
                  title: const Text(
                    'Copy link',
                    style: TextStyle(color: Colors.white),
                  ),
                  onTap: () async {
                    await Clipboard.setData(ClipboardData(text: text));
                    if (ctx.mounted) Navigator.pop(ctx);
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Live link copied to clipboard!'),
                        ),
                      );
                    }
                  },
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Text(
                    'Send to followers',
                    style: TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ),
                Expanded(
                  child: FutureBuilder<List<UserProfile>>(
                    future: ref
                        .read(followRepositoryProvider)
                        .getFollowing(me.uid, limit: 50),
                    builder: (ctx, snap) {
                      if (snap.connectionState != ConnectionState.done) {
                        return const Center(
                          child: CircularProgressIndicator(
                            color: _accentViolet,
                          ),
                        );
                      }
                      final people = snap.data ?? const <UserProfile>[];
                      if (people.isEmpty) {
                        return const Center(
                          child: Text(
                            'Follow people to share lives with them.',
                            style: TextStyle(color: Colors.white54),
                          ),
                        );
                      }
                      return ListView.builder(
                        itemCount: people.length,
                        itemBuilder: (_, i) {
                          final person = people[i];
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundImage: person.photoUrl != null
                                  ? NetworkImage(person.photoUrl!)
                                  : null,
                              child: person.photoUrl == null
                                  ? Text(
                                      person.displayName.isNotEmpty
                                          ? person.displayName[0].toUpperCase()
                                          : '?',
                                    )
                                  : null,
                            ),
                            title: Text(
                              person.displayName,
                              style: const TextStyle(color: Colors.white),
                            ),
                            trailing: FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: _accentViolet,
                              ),
                              onPressed: () async {
                                final repo = ref.read(chatRepositoryProvider);
                                final convId = await repo
                                    .ensureDirectConversation(
                                      firstUid: me.uid,
                                      secondUid: person.uid,
                                    );
                                await repo.sendMessage(
                                  conversationId: convId,
                                  recipientUid: person.uid,
                                  message: msg.MessageModel(
                                    id: '',
                                    conversationId: convId,
                                    senderUid: me.uid,
                                    senderUsername:
                                        me.email?.split('@').first ?? me.uid,
                                    senderDisplayName: me.displayName ?? 'User',
                                    senderPhotoUrl: me.photoURL,
                                    content: text,
                                    type: msg.MessageType.text,
                                    createdAt: DateTime.now(),
                                  ),
                                );
                                if (ctx.mounted) {
                                  ScaffoldMessenger.of(ctx).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Shared with ${person.displayName}',
                                      ),
                                    ),
                                  );
                                }
                              },
                              child: const Text('Send'),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _openGiftSheet() async {
    final id = widget.streamId;
    if (id == null) return;
    if (ref.read(liveStreamByIdProvider(id)).valueOrNull?.allowGifts == false) {
      return;
    }
    final gift = await showLiveGiftPicker(context);
    if (gift == null || !mounted) return;
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null) return;
    try {
      await _repo?.sendGift(
        streamId: id,
        giftId: gift.id,
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gift could not be sent: $error')),
        );
      }
    }
  }

  void _onEffectSelected(LiveTikTokEffect effect) {
    setState(() => _currentEffect = effect);
    // Only the host may publish the room's visual effect — viewer choices are
    // local-only so rules never deny the write (it would surface as an error).
    final id = widget.streamId;
    if (id != null && _isOwnStream) {
      unawaited(
        _repo?.updateVisualEffect(id, effect.cameraEffect.id).catchError(
          (_) {},
        ) ?? Future<void>.value(),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Inactive pages (PageView pre-builds neighbors) must not open any
    // Firestore listeners; only the visible stream subscribes.
    final active = widget.isActive && widget.streamId != null;
    final streamAsync = !active
        ? const AsyncValue<LiveStreamModel?>.data(null)
        : ref.watch(liveStreamByIdProvider(widget.streamId!));
    final stream = streamAsync.valueOrNull;
    final chatAsync = !active
        ? const AsyncValue<List<LiveChatMessage>>.data([])
        : ref.watch(liveChatProvider(widget.streamId!));
    final messages = chatAsync.valueOrNull ?? <LiveChatMessage>[];
    final giftsAsync = !active
        ? const AsyncValue<List<LiveGiftEvent>>.data([])
        : ref.watch(liveGiftEventsProvider(widget.streamId!));
    final gifts = giftsAsync.valueOrNull ?? const <LiveGiftEvent>[];
    final visualEffect = LiveVisualEffect.fromId(stream?.visualEffectId);

    // Update viewer count animation
    if (stream != null && stream.viewerCount != _displayViewerCount) {
      _displayViewerCount = stream.viewerCount;
      _peakViewerCount = math.max(_peakViewerCount, stream.viewerCount);
      _viewerCountController.forward(from: 0);
    }

    return Scaffold(
      backgroundColor: _bgDark,
      body: Stack(
        children: [
          // Live stream video background (always keep RTCVideoView mounted)
          Positioned.fill(
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Video layer with effect
                LiveEffectLayer(
                  effect: _currentEffect == LiveTikTokEffect.original
                      ? visualEffect
                      : _currentEffect.cameraEffect,
                  child: RTCVideoView(
                    key: ValueKey(
                      'live-remote-${(_isOwnStream ? _rtc.localRenderer.srcObject : _rtc.remoteRenderer.srcObject)?.id}-$_mediaReady',
                    ),
                    _isOwnStream ? _rtc.localRenderer : _rtc.remoteRenderer,
                    objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                  ),
                ),
                // TikTok style overlays
                if (_activeOverlays.isNotEmpty)
                  LiveOverlayStack(
                    overlays: _activeOverlays,
                    child: const SizedBox.expand(),
                  ),
                // Loading/Error state
                if (!_mediaReady)
                  Container(
                    decoration: BoxDecoration(
                      color: _bgDark,
                      image: stream?.thumbnailUrl != null
                          ? DecorationImage(
                              image: NetworkImage(stream!.thumbnailUrl!),
                              fit: BoxFit.cover,
                            )
                          : null,
                    ),
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_connecting)
                              const CircularProgressIndicator(
                                color: _accentViolet,
                              )
                            else
                              Icon(
                                _streamEnded
                                    ? Icons.videocam_off_rounded
                                    : Icons.wifi_tethering_error_rounded,
                                color: Colors.white70,
                                size: 42,
                              ),
                            const SizedBox(height: 14),
                            Text(
                              _notice ?? 'Connecting to live video…',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                height: 1.4,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (!_connecting && !_streamEnded && !_isOwnStream) ...[
                              const SizedBox(height: 14),
                              FilledButton.icon(
                                onPressed: widget.streamId == null
                                    ? null
                                    : () => _retryMedia(widget.streamId!),
                                style: FilledButton.styleFrom(
                                  backgroundColor: _accentViolet,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 18,
                                    vertical: 11,
                                  ),
                                  shape: const StadiumBorder(),
                                ),
                                icon: const Icon(Icons.refresh_rounded),
                                label: const Text('Reconnect'),
                              ),
                            ],
                            if (_streamEnded && widget.onNextLive != null) ...[
                              const SizedBox(height: 14),
                              FilledButton.icon(
                                onPressed: widget.onNextLive,
                                style: FilledButton.styleFrom(
                                  backgroundColor: _accentViolet,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 18,
                                    vertical: 11,
                                  ),
                                  shape: const StadiumBorder(),
                                ),
                                icon: const Icon(Icons.skip_next_rounded),
                                label: const Text('Next Live'),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                // Gradient overlay for readability
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.5),
                        Colors.transparent,
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.7),
                      ],
                      stops: const [0.0, 0.2, 0.6, 1.0],
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Gift burst animation
          Positioned.fill(
            child: LiveGiftBurst(gift: gifts.isEmpty ? null : gifts.first),
          ),
          // Emoji rain
          Positioned.fill(child: LiveEmojiRain(messages: messages)),

          // Gesture layer: double-tap hearts, swipe to next live when standalone.
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onDoubleTap: _sendLike,
              onVerticalDragEnd:
                  widget.onNextLive != null ? null : _onVerticalSwipe,
              child: IgnorePointer(
                child: Stack(
                  children: [
                    for (final h in _hearts)
                      FloatingHeart(
                        key: ValueKey(h.id),
                        heart: h,
                        onDone: () => _removeHeart(h.id),
                      ),
                  ],
                ),
              ),
            ),
          ),

          // Safe Area Content
          SafeArea(
            child: Column(
              children: [
                // Top Header Row
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        // Back arrow (top-left) for easy exit.
                        IconButton(
                          onPressed: () {
                            if (widget.isTabRoot) {
                              context.go('/home');
                            } else if (context.canPop()) {
                              context.pop();
                            } else {
                              context.go('/live');
                            }
                          },
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.black.withValues(
                              alpha: 0.35,
                            ),
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.arrow_back_rounded, size: 24),
                        ),
                        const SizedBox(width: 6),

                        // Host Info Capsule
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 210),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.4),
                                borderRadius: BorderRadius.circular(24),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  CircleAvatar(
                                    radius: 15,
                                    backgroundImage:
                                        (stream?.hostPhotoUrl ??
                                                widget.hostAvatar) !=
                                            null
                                        ? NetworkImage(
                                            stream?.hostPhotoUrl ??
                                                widget.hostAvatar!,
                                          )
                                        : null,
                                    child:
                                        (stream?.hostPhotoUrl ??
                                                widget.hostAvatar) ==
                                            null
                                        ? const Icon(Icons.person, size: 15)
                                        : null,
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      stream?.hostDisplayName.isNotEmpty == true
                                          ? stream!.hostDisplayName
                                          : (widget.hostUsername ??
                                                'Live host'),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  GestureDetector(
                                    onTap: _followingBusy
                                        ? null
                                        : () => _toggleFollow(stream),
                                    child: AnimatedContainer(
                                      duration: const Duration(
                                        milliseconds: 180,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color:
                                            (_isFollowing || _followRequested)
                                            ? Colors.white24
                                            : _accentViolet,
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: _followingBusy
                                          ? const SizedBox(
                                              width: 13,
                                              height: 13,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: Colors.white,
                                              ),
                                            )
                                          : Text(
                                              _followRequested
                                                  ? 'Requested'
                                                  : _isFollowing
                                                  ? 'Following'
                                                  : 'Follow',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),

                        // LIVE Tag with pulsing animation
                        AnimatedBuilder(
                          animation: _livePulseController,
                          builder: (context, _) {
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: _streamEnded ? Colors.grey : _liveRed,
                                borderRadius: BorderRadius.circular(12),
                                boxShadow: [
                                  BoxShadow(
                                    color:
                                        (_streamEnded ? Colors.grey : _liveRed)
                                            .withValues(
                                              alpha:
                                                  _livePulseController.value *
                                                  0.5,
                                            ),
                                    blurRadius: 12,
                                    spreadRadius: 2,
                                  ),
                                ],
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  AnimatedContainer(
                                    duration: const Duration(milliseconds: 500),
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: _livePulseController.value,
                                      ),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    _streamEnded ? 'ENDED' : 'LIVE',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                        const SizedBox(width: 8),

                        // Viewer Counter with animation
                        AnimatedBuilder(
                          animation: _viewerCountController,
                          builder: (context, _) {
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.5),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.person,
                                    color: Colors.white,
                                    size: 13,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    stream != null
                                        ? _fmtCount(stream.viewerCount)
                                        : '—',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                        const SizedBox(width: 8),

                        if (widget.isTabRoot) ...[
                          GestureDetector(
                            onTap: () => context.push('/live/go'),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: _liveRed,
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.podcasts_rounded,
                                    color: Colors.white,
                                    size: 14,
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    'Go live',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 8),

                // TikTok Live Chat with all features + viewer action rail
                Expanded(
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Padding(
                          padding: EdgeInsets.only(
                            right: _isOwnStream ? 0 : 68,
                          ),
                          child: TikTokLiveChat(
                          streamId: widget.streamId ?? '',
                          allowComments: stream?.allowComments ?? true,
                          allowGifts: stream?.allowGifts ?? true,
                          onCommentSent: (String text) {
                            final user = ref
                                .read(authRepositoryProvider)
                                .currentUser;
                            final id = widget.streamId;
                            if (text.isEmpty || id == null || user == null) {
                              return;
                            }
                            ref
                                .read(liveStreamRepositoryProvider)
                                .sendChatMessage(
                                  streamId: id,
                                  userId: user.uid,
                                  username:
                                      user.displayName ??
                                      user.email?.split('@').first ??
                                      'you',
                                  photoUrl: user.photoURL,
                                  text: text,
                                );
                          },
                          onEmojiSent: _sendQuickReaction,
                          onGiftSent: (TikTokGiftOption gift) async {
                            final user = ref
                                .read(authRepositoryProvider)
                                .currentUser;
                            if (user == null) return;
                            await _repo?.sendGift(
                              streamId: widget.streamId!,
                              giftId: gift.id,
                            );
                          },
                          messages: messages
                              .where((message) => message.kind != 'emoji')
                              .toList(growable: false),
                          gifts: gifts,
                          viewerCount: stream?.viewerCount ?? 0,
                          likesCount: _likesCount,
                        ),
                        ),
                      ),
                      // Viewer action rail: love, comment, gift, share
                      if (!_isOwnStream)
                        Positioned(
                          right: 8,
                          bottom: 12,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _viewerRailBtn(
                                icon: Icons.favorite_rounded,
                                color: Colors.pinkAccent,
                                label: '$_likesCount',
                                onTap: _sendLike,
                              ),
                              const SizedBox(height: 12),
                              _viewerRailBtn(
                                icon: Icons.mode_comment_rounded,
                                color: Colors.white,
                                label: 'Comment',
                                onTap: () {
                                  final id = widget.streamId;
                                  if (id == null) return;
                                  showTikTokLiveChatSheet(
                                    context: context,
                                    ref: ref,
                                    streamId: id,
                                    allowComments:
                                        stream?.allowComments ?? true,
                                    initialMessages: messages,
                                    onCommentSent: (text) {
                                      final user = ref
                                          .read(authRepositoryProvider)
                                          .currentUser;
                                      if (user == null) return;
                                      ref
                                          .read(liveStreamRepositoryProvider)
                                          .sendChatMessage(
                                            streamId: id,
                                            userId: user.uid,
                                            username:
                                                user.displayName ??
                                                user.email?.split('@').first ??
                                                'you',
                                            photoUrl: user.photoURL,
                                            text: text,
                                          );
                                    },
                                  );
                                },
                              ),
                              if (stream?.allowGifts ?? true) ...[
                                const SizedBox(height: 12),
                                _viewerRailBtn(
                                  icon: Icons.card_giftcard_rounded,
                                  color: Colors.amberAccent,
                                  label: 'Gift',
                                  onTap: _openGiftSheet,
                                ),
                              ],
                              const SizedBox(height: 12),
                              _viewerRailBtn(
                                icon: Icons.ios_share_rounded,
                                color: Colors.white,
                                label: 'Share',
                                onTap: () => _shareStream(stream),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Effect Picker Overlay
          if (_showEffectPicker)
            Positioned.fill(
              child: Container(
                color: Colors.black.withValues(alpha: 0.5),
                child: Center(
                  child: TikTokQuickEffectPicker(
                    selected: _currentEffect,
                    onEffectSelected: (effect) {
                      _onEffectSelected(effect);
                      setState(() => _showEffectPicker = false);
                    },
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _viewerRailBtn({
    required IconData icon,
    required Color color,
    required String label,
    required VoidCallback onTap,
  }) => GestureDetector(
    onTap: onTap,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.5),
            shape: BoxShape.circle,
            border: Border.all(color: color.withValues(alpha: 0.4)),
          ),
          child: Icon(icon, color: color, size: 22),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}
