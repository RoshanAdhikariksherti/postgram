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

  const LiveStreamViewerScreen({
    super.key,
    this.streamId,
    this.hostUsername,
    this.hostAvatar,
  });

  @override
  ConsumerState<LiveStreamViewerScreen> createState() =>
      _LiveStreamViewerScreenState();
}

class _LiveStreamViewerScreenState extends ConsumerState<LiveStreamViewerScreen>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  final TextEditingController _commentController = TextEditingController();
  final _rtc = LiveWebRTCService.instance;
  bool _isFollowing = false;
  bool _joined = false;
  bool _mediaReady = false;
  bool _streamEnded = false;
  bool _connecting = false;
  bool _followingBusy = false;
  bool _followRequested = false;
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
    )..repeat(reverse: true);

    _viewerCountController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );

    final id = widget.streamId;
    if (id != null) {
      unawaited(_joinAndOpen(id));
    }
  }

  Future<void> _joinAndOpen(String streamId) async {
    try {
      final stream = await _repo!.getFreshLiveStream(streamId);
      if (!mounted) return;
      if (stream == null) {
        setState(() {
          _streamEnded = true;
          _notice = 'This live has ended or the host is offline.';
        });
        return;
      }
      await _repo!.joinStream(streamId);
      _joined = true;
      unawaited(_loadFollowState(stream.hostUid));
      await _openMedia(streamId);

      // Initialize overlays
      _initializeOverlays(stream);
    } catch (error) {
      debugPrint('Could not join live room: $error');
      if (!mounted) return;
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
    if (state == AppLifecycleState.resumed && _joined && !_streamEnded) {
      final id = widget.streamId;
      if (id != null) unawaited(_retryMedia(id));
    }
  }

  /// Real WebRTC media: answers the host's offer and renders the live video.
  Future<void> _openMedia(String streamId) async {
    await _remoteSub?.cancel();
    await _endedSub?.cancel();
    await _errorSub?.cancel();
    _connectTimeout?.cancel();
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
      await _rtc.watch(streamId);
      _connectTimeout = Timer(const Duration(seconds: 18), () {
        if (!mounted || _mediaReady || _streamEnded) return;
        setState(() {
          _connecting = false;
          _notice = 'The host video did not connect. Try reconnecting.';
        });
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _connecting = false;
          _notice =
              'Live video is unavailable. Check your connection and retry.';
        });
      }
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
      await _openMedia(streamId);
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
    _connectTimeout?.cancel();
    _viewerCountTimer?.cancel();
    _livePulseController.dispose();
    _viewerCountController.dispose();
    final id = widget.streamId;
    if (_joined && id != null) {
      unawaited(_repo?.leaveStream(id).catchError((_) {}) ?? Future.value());
    }
    unawaited(_rtc.leaveStream());
    _remoteSub?.cancel();
    _endedSub?.cancel();
    _errorSub?.cancel();
    _commentController.dispose();
    super.dispose();
  }

  String _fmtCount(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return '$n';
  }

  void _addComment() {
    final text = _commentController.text.trim();
    final id = widget.streamId;
    if (text.isEmpty || id == null) return;
    final user = ref.read(authRepositoryProvider).currentUser;
    _repo?.sendChatMessage(
      streamId: id,
      userId: user?.uid ?? '',
      username: user?.displayName ?? user?.email ?? 'you',
      text: text,
    );
    _commentController.clear();
    ref.invalidate(liveChatProvider(id));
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
        userId: user.uid,
        username: user.displayName ?? user.email?.split('@').first ?? 'you',
        photoUrl: user.photoURL,
        giftName: gift.name,
        emoji: gift.emoji,
        points: gift.points,
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gift could not be sent: $error')),
        );
      }
    }
  }

  void _openEffectPicker() {
    setState(() => _showEffectPicker = true);
  }

  void _openBeautyPanel() {
    _openEffectPicker();
  }

  void _onEffectSelected(LiveTikTokEffect effect) {
    setState(() => _currentEffect = effect);
    final id = widget.streamId;
    if (id != null) {
      _repo?.updateVisualEffect(id, effect.cameraEffect.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final streamAsync = widget.streamId == null
        ? const AsyncValue<LiveStreamModel?>.data(null)
        : ref.watch(liveStreamByIdProvider(widget.streamId!));
    final stream = streamAsync.valueOrNull;
    final chatAsync = widget.streamId == null
        ? const AsyncValue<List<LiveChatMessage>>.data([])
        : ref.watch(liveChatProvider(widget.streamId!));
    final messages = chatAsync.valueOrNull ?? <LiveChatMessage>[];
    final giftsAsync = widget.streamId == null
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
                    _rtc.remoteRenderer,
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
                            if (!_connecting && !_streamEnded) ...[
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

          // Gesture layer: double-tap hearts, swipe to next live.
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onDoubleTap: _sendLike,
              onVerticalDragEnd: _onVerticalSwipe,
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
                        // Host Info Capsule
                        SizedBox(
                          width: 154,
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

                        // Effects button
                        _liveCircleBtn(
                          icon: Icons.auto_awesome_rounded,
                          color: _accentViolet,
                          tooltip: 'Effects',
                          onTap: _openEffectPicker,
                        ),
                        const SizedBox(width: 6),

                        // Beauty/Camera button
                        _liveCircleBtn(
                          icon: Icons.face_retouching_natural_rounded,
                          color: Colors.pinkAccent,
                          tooltip: 'Beauty & Filters',
                          onTap: _openBeautyPanel,
                        ),
                        const SizedBox(width: 6),

                        // Close Button
                        IconButton(
                          onPressed: () => context.canPop()
                              ? context.pop()
                              : context.go('/live'),
                          icon: const Icon(
                            Icons.close,
                            color: Colors.white,
                            size: 24,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 8),

                // TikTok Live Chat with all features
                Expanded(
                  child: TikTokLiveChat(
                    streamId: widget.streamId ?? '',
                    allowComments: stream?.allowGifts ?? true,
                    onCommentSent: (String text) {
                      final user = ref.read(authRepositoryProvider).currentUser;
                      final id = widget.streamId;
                      if (text.isEmpty || id == null || user == null) return;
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
                      final user = ref.read(authRepositoryProvider).currentUser;
                      if (user == null) return;
                      await _repo?.sendGift(
                        streamId: widget.streamId!,
                        userId: user.uid,
                        username:
                            user.displayName ??
                            user.email?.split('@').first ??
                            'you',
                        photoUrl: user.photoURL,
                        giftName: gift.name,
                        emoji: gift.emoji,
                        points: gift.points,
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

  Widget _liveCircleBtn({
    required IconData icon,
    required VoidCallback onTap,
    String? tooltip,
    Color color = Colors.white,
    Color? bgColor,
  }) => Tooltip(
    message: tooltip ?? '',
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: bgColor ?? Colors.black.withValues(alpha: 0.45),
          shape: BoxShape.circle,
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Icon(icon, color: color, size: 19),
      ),
    ),
  );
}
