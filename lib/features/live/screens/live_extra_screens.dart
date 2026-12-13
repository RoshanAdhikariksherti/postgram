import 'dart:async';

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:go_router/go_router.dart';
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
import 'package:postgram/core/theme/design_tokens.dart';

/// Live feature matching UIUX `x (12).png` (Go Live),
/// `x (48).png` (Live Schedule).

const _violet = Color(0xFF6425ED);
const _accentViolet = Color(0xFF7C3AED);

/// Go Live matching UIUX `x (12).png`.
class GoLiveScreen extends ConsumerStatefulWidget {
  const GoLiveScreen({super.key});

  @override
  ConsumerState<GoLiveScreen> createState() => _GoLiveScreenState();
}

class _GoLiveScreenState extends ConsumerState<GoLiveScreen>
    with TickerProviderStateMixin {
  final _rtc = LiveWebRTCService.instance;
  final _titleController = TextEditingController();
  final _commentController = TextEditingController();
  String _category = 'Lifestyle';
  String _audience = 'Public';
  bool _allowComments = true;
  bool _saveReplay = true;
  bool _allowGifts = true;
  bool _allowGuests = true;
  bool _starting = false;
  bool _ending = false;
  bool _live = false;
  bool _isFrontCamera = true;
  bool _micMuted = false;
  String? _streamId;
  MediaStream? _preview;
  int _viewers = 0;
  int _likesCount = 0;
  int _elapsedSeconds = 0;
  Timer? _durationTimer;
  LiveVisualEffect _visualEffect = LiveVisualEffect.original;
  StreamSubscription<void>? _liveEvents;
  StreamSubscription<String>? _errorEvents;

  // TikTok style features
  LiveTikTokEffect _currentEffect = LiveTikTokEffect.original;
  bool _showEffectPicker = false;
  late AnimationController _livePulseController;
  late AnimationController _viewerCountController;
  int _displayViewerCount = 0;
  int _peakViewerCount = 0;
  List<StreamOverlay> _activeOverlays = [];
  LiveStreamRepository? _repo;

  /// Camera preview before going live; the actual stream opens on Start Live.
  Future<void> _openPreview() async {
    if (_preview != null || _live) return;
    try {
      final media = await navigator.mediaDevices.getUserMedia({
        'audio': false,
        'video': {'facingMode': _isFrontCamera ? 'user' : 'environment'},
      });
      _preview = media;
      await _rtc.ensureRenderers();
      _rtc.localRenderer.srcObject = media;
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Camera unavailable — check permissions'),
          ),
        );
      }
    }
  }

  /// Releases the preview camera before the broadcast opens its own capture;
  /// two simultaneous getUserMedia calls on the same camera fail on mobile.
  Future<void> _stopPreview() async {
    final media = _preview;
    _preview = null;
    if (media == null) return;
    for (final track in media.getTracks()) {
      track.stop();
    }
    if (identical(_rtc.localRenderer.srcObject, media)) {
      _rtc.localRenderer.srcObject = null;
    }
    await media.dispose();
  }

  void _startDurationTimer({DateTime? startedAt}) {
    _durationTimer?.cancel();
    _elapsedSeconds = startedAt != null
        ? math.max(0, DateTime.now().difference(startedAt).inSeconds)
        : 0;
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !_live) return;
      setState(() => _elapsedSeconds++);
    });
  }

  void _stopDurationTimer() {
    _durationTimer?.cancel();
    _durationTimer = null;
    _elapsedSeconds = 0;
  }

  String _formatDuration(int totalSeconds) {
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');
    if (hours > 0) {
      return '$hours:$mm:$ss';
    }
    return '$mm:$ss';
  }

  Future<void> _confirmEndLive() async {
    if (_ending) return;
    final shouldEnd = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF1D1A2E),
        title: const Text(
          'End Live Stream?',
          style: TextStyle(color: Colors.white),
        ),
        content: const Text(
          'Are you sure you want to end your live broadcast?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep Live'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
            ),
            child: const Text('End Live'),
          ),
        ],
      ),
    );
    if (shouldEnd == true && mounted) {
      await _endLive();
    }
  }

  void _listenToHostEvents() {
    _liveEvents?.cancel();
    _liveEvents = _rtc.viewerCount.listen((count) {
      if (!mounted) return;
      setState(() {
        _viewers = count;
        _displayViewerCount = count;
        _peakViewerCount = math.max(_peakViewerCount, count);
        _activeOverlays = _activeOverlays
            .map((overlay) {
              if (overlay.id == 'viewerCounter') {
                return StreamOverlay(
                  id: overlay.id,
                  type: overlay.type,
                  position: overlay.position,
                  data: ViewerCounterData(count: count, animated: true).toMap(),
                );
              }
              if (overlay.id == 'liveBadge') {
                return StreamOverlay(
                  id: overlay.id,
                  type: overlay.type,
                  position: overlay.position,
                  data: {'viewerCount': count},
                );
              }
              return overlay;
            })
            .toList(growable: false);
      });
      _viewerCountController.forward(from: 0);
    });

    _errorEvents?.cancel();
    _errorEvents = _rtc.errors.listen((message) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Live is still running. A viewer may reconnect: $message',
          ),
        ),
      );
    });
  }

  Future<void> _restoreActiveBroadcast(String streamId) async {
    try {
      final repository = ref.read(liveStreamRepositoryProvider);
      final stream = await repository.getStream(streamId);
      if (!mounted) return;
      if (stream == null || !stream.isLive) {
        await _rtc.endBroadcast();
        if (!mounted) return;
        setState(() {
          _live = false;
          _streamId = null;
          _viewers = 0;
          _activeOverlays = [];
        });
        unawaited(_openPreview());
        return;
      }

      final viewers = _rtc.viewers;
      _repo = repository;
      _titleController.text = stream.title;
      _visualEffect = LiveVisualEffect.fromId(stream.visualEffectId);
      _currentEffect = LiveTikTokEffect.values.firstWhere(
        (effect) => effect.cameraEffect == _visualEffect,
        orElse: () => LiveTikTokEffect.original,
      );
      _isFrontCamera = _rtc.isFrontCamera;
      _micMuted = _rtc.isMicMuted;
      _activeOverlays = [
        StreamOverlay(
          id: 'liveBadge',
          type: 'liveBadge',
          position: OverlayPosition.topLeft,
          data: {'viewerCount': viewers},
        ),
        StreamOverlay(
          id: 'viewerCounter',
          type: 'viewerCounter',
          position: OverlayPosition.topCenter,
          data: ViewerCounterData(count: viewers, animated: true).toMap(),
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
      _listenToHostEvents();
      _startDurationTimer(startedAt: stream.startedAt);
      setState(() {
        _live = true;
        _streamId = streamId;
        _viewers = viewers;
        _displayViewerCount = viewers;
        _peakViewerCount = math.max(_peakViewerCount, viewers);
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not restore live controls: $error')),
      );
    }
  }

  LiveStreamCategory _mapCategory(String label) {
    switch (label.toLowerCase()) {
      case 'gaming':
        return LiveStreamCategory.gaming;
      case 'music':
        return LiveStreamCategory.music;
      case 'lifestyle':
        return LiveStreamCategory.lifestyle;
      case 'sports':
        return LiveStreamCategory.sports;
      case 'education':
        return LiveStreamCategory.education;
      default:
        return LiveStreamCategory.forYou;
    }
  }

  Future<void> _startLive() async {
    if (_starting || _live) return;
    setState(() => _starting = true);
    _repo = ref.read(liveStreamRepositoryProvider);
    String? createdId;
    try {
      final user = ref.read(authRepositoryProvider).currentUser;
      if (user == null) throw StateError('Sign in to go live.');
      final stream = await _repo!.createStream(
        hostUid: user.uid,
        hostUsername: user.email?.split('@').first ?? 'user',
        hostDisplayName: user.displayName ?? 'User',
        hostPhotoUrl: user.photoURL,
        title: _titleController.text.trim().isEmpty
            ? 'Live'
            : _titleController.text.trim(),
        description: '$_audience · $_category',
        category: _mapCategory(_category),
        allowGifts: _allowGifts,
        visualEffectId:
            (_currentEffect == LiveTikTokEffect.original
                    ? _visualEffect
                    : _currentEffect.cameraEffect)
                .id,
      );
      createdId = stream.id;
      await _repo!.goLive(stream.id);
      await _stopPreview();
      await _rtc.startBroadcast(
        streamId: stream.id,
        title: stream.title,
        withCamera: true,
        isFrontCamera: _isFrontCamera,
      );

      // Initialize overlays
      _activeOverlays = [
        StreamOverlay(
          id: 'liveBadge',
          type: 'liveBadge',
          position: OverlayPosition.topLeft,
          data: {'viewerCount': 0},
        ),
        StreamOverlay(
          id: 'viewerCounter',
          type: 'viewerCounter',
          position: OverlayPosition.topCenter,
          data: ViewerCounterData(count: 0, animated: true).toMap(),
        ),
        StreamOverlay(
          id: 'lowerThird',
          type: 'lowerThird',
          position: OverlayPosition.bottomLeft,
          data: LowerThirdData(
            name: user.email?.split('@').first ?? 'user',
            displayName: user.displayName ?? 'User',
            title: 'Live now',
            verified: false,
            vipLevel: 0,
          ).toMap(),
        ),
      ];

      _listenToHostEvents();
      if (mounted) {
        _startDurationTimer();
        setState(() {
          _live = true;
          _streamId = stream.id;
          _viewers = 0;
        });
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('You are now LIVE!')));
      }
    } catch (e) {
      // Never leave a "live" document behind when the media layer failed.
      if (createdId != null) {
        try {
          await ref.read(liveStreamRepositoryProvider).endStream(createdId);
        } catch (_) {}
      }
      unawaited(_openPreview());
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not go live: $e')));
      }
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  Future<void> _endLive() async {
    if (_ending) return;
    setState(() => _ending = true);
    final id = _streamId;
    await _rtc.endBroadcast();
    if (id != null) {
      try {
        await ref.read(liveStreamRepositoryProvider).endStream(id);
      } catch (_) {}
    }
    _liveEvents?.cancel();
    _errorEvents?.cancel();
    _stopDurationTimer();
    if (mounted) {
      setState(() {
        _live = false;
        _ending = false;
        _streamId = null;
        _viewers = 0;
      });
      if (id == null) {
        context.pop();
      } else {
        context.pushReplacement(
          '/live-summary?streamId=${Uri.encodeQueryComponent(id)}',
        );
      }
    }
  }

  @override
  void initState() {
    super.initState();
    // Initialize animation controllers
    _livePulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);

    _viewerCountController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );

    final activeStreamId = _rtc.isHost ? _rtc.streamId : null;
    if (activeStreamId != null) {
      _live = true;
      _streamId = activeStreamId;
      _isFrontCamera = _rtc.isFrontCamera;
      _micMuted = _rtc.isMicMuted;
      _viewers = _rtc.viewers;
      _displayViewerCount = _rtc.viewers;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_restoreActiveBroadcast(activeStreamId));
      });
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_openPreview());
      });
    }
  }

  @override
  void dispose() {
    _durationTimer?.cancel();
    _livePulseController.dispose();
    _viewerCountController.dispose();
    if (!_rtc.isHost) {
      final src = _rtc.localRenderer.srcObject;
      src?.getTracks().forEach((t) => t.stop());
      _rtc.localRenderer.srcObject = null;
      if (src != null) unawaited(src.dispose());
      _preview = null;
    }
    _liveEvents?.cancel();
    _errorEvents?.cancel();
    _titleController.dispose();
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _sendLike() async {
    setState(() => _likesCount++);
    final id = _streamId;
    final user = ref.read(authRepositoryProvider).currentUser;
    if (id == null || user == null) return;
    await ref
        .read(liveStreamRepositoryProvider)
        .sendChatMessage(
          streamId: id,
          userId: user.uid,
          username: user.displayName ?? user.email?.split('@').first ?? 'host',
          photoUrl: user.photoURL,
          text: '❤️',
          kind: 'emoji',
        );
  }

  Future<void> _chooseVisualEffect() async {
    final effect = await showTikTokLiveEffectPicker(
      context,
      selected: _currentEffect,
    );
    if (effect == null || !mounted) return;
    setState(() => _currentEffect = effect);
    final id = _streamId;
    if (!_live || id == null) return;
    try {
      await ref
          .read(liveStreamRepositoryProvider)
          .updateVisualEffect(id, effect.cameraEffect.id);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not update the live effect.')),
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
    final id = _streamId;
    if (id != null) {
      _repo?.updateVisualEffect(id, effect.cameraEffect.id);
    }
  }

  Future<void> _shareStream() async {
    final id = _streamId;
    if (id == null) return;
    final title = _titleController.text.trim().isEmpty
        ? 'Live on Postgram'
        : _titleController.text.trim();
    await Clipboard.setData(
      ClipboardData(text: 'Watch "$title" live on Postgram! Stream ID: $id'),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Live link copied to clipboard!')),
    );
  }

  Future<void> _openGiftSheet() async {
    final id = _streamId;
    if (id == null) return;
    final gift = await showLiveGiftPicker(context);
    if (gift == null || !mounted) return;
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null) return;
    try {
      await ref
          .read(liveStreamRepositoryProvider)
          .sendGift(
            streamId: id,
            userId: user.uid,
            username:
                user.displayName ?? user.email?.split('@').first ?? 'host',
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

  @override
  Widget build(BuildContext context) {
    if (_live) {
      return _buildLiveBroadcastView(context);
    }
    return Scaffold(
      backgroundColor: const Color(0xFF12101F),
      appBar: AppBar(
        backgroundColor: const Color(0xFF12101F),
        elevation: 0,
        leading: IconButton(
          onPressed: () => context.pop(),
          icon: const Icon(Icons.close_rounded, color: Colors.white),
        ),
        title: const AppBarTitleWithLogo(
          child: Text(
            'Go Live',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
          ),
        ),
        actions: [
          if (_live && _streamId != null)
            IconButton(
              tooltip: 'Invite guests',
              onPressed: () => context.push(
                '/live-invite-guests?streamId=${Uri.encodeQueryComponent(_streamId!)}',
              ),
              icon: const Icon(
                Icons.person_add_alt_1_rounded,
                color: Colors.white,
              ),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: AspectRatio(
              aspectRatio: 16 / 10,
              child: Container(
                color: const Color(0xFF241E42),
                child: _rtc.localRenderer.srcObject == null
                    ? const Center(
                        child: Icon(
                          Icons.videocam_rounded,
                          color: Colors.white54,
                          size: 60,
                        ),
                      )
                    : LiveEffectLayer(
                        effect: _currentEffect == LiveTikTokEffect.original
                            ? _visualEffect
                            : _currentEffect.cameraEffect,
                        child: RTCVideoView(
                          key: ValueKey('preview-${_rtc.localRenderer.srcObject?.id}'),
                          _rtc.localRenderer,
                          mirror: true,
                          objectFit:
                              RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                        ),
                      ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Material(
            color: const Color(0xFF1D1A2E),
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: _chooseVisualEffect,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.auto_awesome_rounded,
                      color: Color(0xFFB89AFF),
                      size: 20,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        'Camera effect · ${_visualEffect.label}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: Colors.white60,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (_live) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFEF4444),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.circle, color: Colors.white, size: 10),
                  const SizedBox(width: 6),
                  Text(
                    'LIVE · $_viewers '
                    '${_viewers == 1 ? 'viewer' : 'viewers'}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ] else
            TextField(
              controller: _titleController,
              enabled: !_live,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Give your live stream a title',
                hintStyle: TextStyle(
                  color: context.palette.textSecondary,
                  fontSize: 13,
                ),
                filled: true,
                fillColor: const Color(0xFF1D1A2E),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(13),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          const SizedBox(height: 18),
          const Text(
            'Category',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in [
                'Lifestyle',
                'Gaming',
                'Music',
                'Sports',
                'Education',
                'Other',
              ])
                _chip(c, _category == c, () => setState(() => _category = c)),
            ],
          ),
          const SizedBox(height: 18),
          const Text(
            'Audience',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [
              for (final a in ['Public', 'Followers', 'Close Friends'])
                _chip(a, _audience == a, () => setState(() => _audience = a)),
            ],
          ),
          const SizedBox(height: 18),
          const Text(
            'Live Settings',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 8),
          _switch(
            'Allow comments',
            _allowComments,
            (v) => setState(() => _allowComments = v),
          ),
          _switch(
            'Save live replay',
            _saveReplay,
            (v) => setState(() => _saveReplay = v),
          ),
          _switch(
            'Allow gifts',
            _allowGifts,
            (v) => setState(() => _allowGifts = v),
          ),
          _switch(
            'Allow guest requests',
            _allowGuests,
            (v) => setState(() => _allowGuests = v),
          ),
          const SizedBox(height: 20),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _live ? _endLive : (_starting ? null : _startLive),
              style: ElevatedButton.styleFrom(
                backgroundColor: _live ? const Color(0xFFEF4444) : _violet,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: _starting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Icon(_live ? Icons.stop_rounded : Icons.podcasts_rounded),
              label: Text(
                _live ? 'End Live' : 'Start Live',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLiveBroadcastView(BuildContext context) {
    final user = ref.read(authRepositoryProvider).currentUser;
    final streamId = _streamId;
    final chatAsync = streamId == null
        ? const AsyncValue<List<LiveChatMessage>>.data([])
        : ref.watch(liveChatProvider(streamId));
    final messages = chatAsync.valueOrNull ?? const <LiveChatMessage>[];
    final giftsAsync = streamId == null
        ? const AsyncValue<List<LiveGiftEvent>>.data([])
        : ref.watch(liveGiftEventsProvider(streamId));
    final gifts = giftsAsync.valueOrNull ?? const <LiveGiftEvent>[];
    final titleText = _titleController.text.trim().isEmpty
        ? 'Live'
        : _titleController.text.trim();
    final activeEffect = _currentEffect == LiveTikTokEffect.original
        ? _visualEffect
        : _currentEffect.cameraEffect;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          unawaited(_confirmEndLive());
        }
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            // 1. Fullscreen live camera feed with visual effect
            Positioned.fill(
              child: ValueListenableBuilder<RTCVideoValue>(
                valueListenable: _rtc.localRenderer,
                builder: (context, videoValue, _) {
                  final hasStream = _rtc.localRenderer.srcObject != null;
                  if (!hasStream) {
                    return Container(
                      color: const Color(0xFF12101F),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.videocam_off_rounded,
                              color: Colors.white54,
                              size: 56,
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'Camera feed initializing...',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              onPressed: () async {
                                final id = _streamId;
                                if (id == null) return;
                                final messenger = ScaffoldMessenger.of(context);
                                try {
                                  await _rtc.startBroadcast(
                                    streamId: id,
                                    title: titleText,
                                    withCamera: true,
                                    isFrontCamera: _isFrontCamera,
                                  );
                                  if (mounted) setState(() {});
                                } catch (e) {
                                  messenger.showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Camera retry failed: $e',
                                      ),
                                    ),
                                  );
                                }
                              },
                              icon: const Icon(
                                Icons.refresh_rounded,
                                color: Colors.white,
                              ),
                              label: const Text(
                                'Retry Camera',
                                style: TextStyle(color: Colors.white),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                  return LiveEffectLayer(
                    effect: activeEffect,
                    child: RTCVideoView(
                      key: ValueKey('live-${_rtc.localRenderer.srcObject?.id}'),
                      _rtc.localRenderer,
                      mirror: _isFrontCamera,
                      objectFit:
                          RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                    ),
                  );
                },
              ),
            ),

            // 2. Top & bottom gradient scrims for readability
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.58),
                        Colors.transparent,
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.78),
                      ],
                      stops: const [0.0, 0.22, 0.54, 1.0],
                    ),
                  ),
                ),
              ),
            ),

            // 3. Non-interactive gift burst & emoji rain layers
            Positioned.fill(
              child: IgnorePointer(
                child: LiveGiftBurst(gift: gifts.isEmpty ? null : gifts.first),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(child: LiveEmojiRain(messages: messages)),
            ),

            // 4. Interactive broadcast HUD (header, live chat, right action rail)
            SafeArea(
              child: Column(
                children: [
                  // Top broadcast header: host info + LIVE badge + pinned End Live button
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.52),
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 15,
                                  backgroundImage: user?.photoURL != null
                                      ? NetworkImage(user!.photoURL!)
                                      : null,
                                  child: user?.photoURL == null
                                      ? const Icon(Icons.person, size: 16)
                                      : null,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        titleText,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        '$_displayViewerCount watching · $_likesCount likes · ${_formatDuration(_elapsedSeconds)}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 10.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                AnimatedBuilder(
                                  animation: _livePulseController,
                                  builder: (context, _) {
                                    return Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFEF4444),
                                        borderRadius: BorderRadius.circular(10),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.red.withValues(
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
                                            duration: const Duration(
                                              milliseconds: 500,
                                            ),
                                            width: 7,
                                            height: 7,
                                            decoration: BoxDecoration(
                                              color: Colors.white.withValues(
                                                alpha:
                                                    _livePulseController.value,
                                              ),
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          const Text(
                                            'LIVE',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 10,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Always-visible pinned End Live button
                        Material(
                          color: const Color(0xFFEF4444),
                          borderRadius: BorderRadius.circular(20),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: _ending ? null : _confirmEndLive,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 9,
                              ),
                              child: _ending
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.stop_circle_rounded,
                                          color: Colors.white,
                                          size: 16,
                                        ),
                                        SizedBox(width: 5),
                                        Text(
                                          'End Live',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Main live area: bounded-height chat on left + action rail on right
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: TikTokLiveChat(
                            streamId: streamId ?? '',
                            allowComments: _allowComments,
                            onCommentSent: (String text) {
                              final currentUser = ref
                                  .read(authRepositoryProvider)
                                  .currentUser;
                              final id = streamId;
                              if (text.isEmpty ||
                                  id == null ||
                                  currentUser == null) {
                                return;
                              }
                              ref
                                  .read(liveStreamRepositoryProvider)
                                  .sendChatMessage(
                                    streamId: id,
                                    userId: currentUser.uid,
                                    username:
                                        currentUser.displayName ??
                                        currentUser.email?.split('@').first ??
                                        'host',
                                    photoUrl: currentUser.photoURL,
                                    text: text,
                                  );
                            },
                            onEmojiSent: (String emoji) {
                              final currentUser = ref
                                  .read(authRepositoryProvider)
                                  .currentUser;
                              if (currentUser == null || streamId == null) {
                                return;
                              }
                              ref
                                  .read(liveStreamRepositoryProvider)
                                  .sendChatMessage(
                                    streamId: streamId,
                                    userId: currentUser.uid,
                                    username:
                                        currentUser.displayName ??
                                        currentUser.email?.split('@').first ??
                                        'host',
                                    photoUrl: currentUser.photoURL,
                                    text: emoji,
                                    kind: 'emoji',
                                  );
                            },
                            onGiftSent: (TikTokGiftOption gift) async {
                              final currentUser = ref
                                  .read(authRepositoryProvider)
                                  .currentUser;
                              if (currentUser == null || streamId == null) {
                                return;
                              }
                              await ref
                                  .read(liveStreamRepositoryProvider)
                                  .sendGift(
                                    streamId: streamId,
                                    userId: currentUser.uid,
                                    username:
                                        currentUser.displayName ??
                                        currentUser.email?.split('@').first ??
                                        'host',
                                    photoUrl: currentUser.photoURL,
                                    giftName: gift.name,
                                    emoji: gift.emoji,
                                    points: gift.points,
                                  );
                            },
                            messages: messages
                                .where((message) => message.kind != 'emoji')
                                .toList(growable: false),
                            gifts: gifts,
                            viewerCount: _viewers,
                            likesCount: _likesCount,
                          ),
                        ),
                        // Right-side vertical broadcast controls
                        Padding(
                          padding: const EdgeInsets.only(right: 10, bottom: 72),
                          child: SingleChildScrollView(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _liveActionColumnBtn(
                                  icon: Icons.auto_awesome_rounded,
                                  color: _accentViolet,
                                  label: 'Effects',
                                  onTap: _openEffectPicker,
                                ),
                                const SizedBox(height: 12),
                                _liveActionColumnBtn(
                                  icon: Icons.face_retouching_natural_rounded,
                                  color: Colors.pinkAccent,
                                  label: 'Beauty',
                                  onTap: _openBeautyPanel,
                                ),
                                const SizedBox(height: 12),
                                _liveActionColumnBtn(
                                  icon: Icons.cameraswitch_rounded,
                                  color: Colors.white,
                                  label: 'Flip',
                                  onTap: () async {
                                    final switched = await _rtc.switchCamera();
                                    if (mounted && switched) {
                                      setState(
                                        () => _isFrontCamera = !_isFrontCamera,
                                      );
                                    }
                                  },
                                ),
                                const SizedBox(height: 12),
                                _liveActionColumnBtn(
                                  icon: _micMuted
                                      ? Icons.mic_off_rounded
                                      : Icons.mic_rounded,
                                  color: _micMuted
                                      ? const Color(0xFFEF4444)
                                      : Colors.white,
                                  label: _micMuted ? 'Muted' : 'Mic',
                                  onTap: () {
                                    final muted = _rtc.toggleMic();
                                    setState(() => _micMuted = muted);
                                  },
                                ),
                                if (_allowGuests && streamId != null) ...[
                                  const SizedBox(height: 12),
                                  _liveActionColumnBtn(
                                    icon: Icons.person_add_alt_1_rounded,
                                    color: Colors.white,
                                    label: 'Guests',
                                    onTap: () => context.push(
                                      '/live-invite-guests?streamId=${Uri.encodeQueryComponent(streamId)}',
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 12),
                                _liveActionColumnBtn(
                                  icon: Icons.share_rounded,
                                  color: Colors.white,
                                  label: 'Share',
                                  onTap: _shareStream,
                                ),
                                if (_allowGifts) ...[
                                  const SizedBox(height: 12),
                                  _liveActionColumnBtn(
                                    icon: Icons.card_giftcard_rounded,
                                    color: Colors.amberAccent,
                                    label: 'Gifts',
                                    onTap: _openGiftSheet,
                                  ),
                                ],
                                const SizedBox(height: 12),
                                _liveActionColumnBtn(
                                  icon: Icons.favorite_rounded,
                                  color: Colors.pinkAccent,
                                  label: '$_likesCount',
                                  onTap: _sendLike,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // 5. Effect Picker Overlay (tap outside to dismiss)
            if (_showEffectPicker)
              Positioned.fill(
                child: GestureDetector(
                  onTap: () => setState(() => _showEffectPicker = false),
                  child: Container(
                    color: Colors.black.withValues(alpha: 0.5),
                    child: Center(
                      child: GestureDetector(
                        onTap: () {},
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
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _liveActionColumnBtn({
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
            color: Colors.black.withValues(alpha: 0.45),
            shape: BoxShape.circle,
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

  Widget _chip(String label, bool selected, VoidCallback onTap) =>
      GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? _violet : const Color(0xFF1D1A2E),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? _violet : const Color(0xFF2E2750),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : context.palette.textSecondary,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );

  Widget _switch(String label, bool value, ValueChanged<bool> onChanged) =>
      SwitchListTile(
        title: Text(
          label,
          style: const TextStyle(color: Colors.white, fontSize: 13.5),
        ),
        value: value,
        activeThumbColor: _violet,
        contentPadding: EdgeInsets.zero,
        onChanged: onChanged,
      );
}

/// Live schedule: real upcoming streams from Firestore, and scheduling a new
/// one through [LiveStreamRepository.createStream].
class LiveScheduleScreen extends ConsumerWidget {
  const LiveScheduleScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final upcoming = ref.watch(scheduledStreamsProvider);
    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.surface,
        elevation: 0,
        leading: IconButton(
          onPressed: () => context.pop(),
          icon: Icon(
            Icons.arrow_back_rounded,
            color: context.palette.textPrimary,
          ),
        ),
        title: AppBarTitleWithLogo(
          child: Text(
            'Live Schedule',
            style: TextStyle(
              color: context.palette.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Schedule a live',
            onPressed: () => _scheduleNew(context, ref),
            icon: const Icon(Icons.add_rounded, color: _violet),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF6425ED), Color(0xFF8B5CF6)],
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Plan your next live session',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'Schedule streams and notify your community in real time.',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Upcoming Events',
            style: TextStyle(
              color: context.palette.textPrimary,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 10),
          upcoming.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (_, __) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'Could not load scheduled lives. Please try again.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.palette.textSecondary,
                  fontSize: 13,
                ),
              ),
            ),
            data: (streams) => streams.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      'No live sessions scheduled yet.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: context.palette.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [for (final s in streams) _eventTile(context, s)],
                  ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => _scheduleNew(context, ref),
              style: ElevatedButton.styleFrom(
                backgroundColor: _violet,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.schedule_rounded),
              label: const Text(
                'Schedule New Live',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _scheduleNew(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Sign in to schedule a live.')),
      );
      return;
    }
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: now.add(const Duration(days: 1)),
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (date == null || !context.mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 18, minute: 0),
    );
    if (time == null || !context.mounted) return;
    final start = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    if (!start.isAfter(DateTime.now())) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Choose a time in the future.')),
      );
      return;
    }
    final title = await _askTitle(context);
    if (title == null) return;
    try {
      await ref
          .read(liveStreamRepositoryProvider)
          .createStream(
            hostUid: user.uid,
            hostUsername: user.email?.split('@').first ?? 'user',
            hostDisplayName: user.displayName ?? 'User',
            hostPhotoUrl: user.photoURL,
            title: title.isEmpty ? 'Scheduled live' : title,
            scheduledStart: start,
          );
      messenger.showSnackBar(
        const SnackBar(content: Text('Live session scheduled.')),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not schedule live: $e')),
      );
    }
  }

  Future<String?> _askTitle(BuildContext context) {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Name your live'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 80,
          decoration: const InputDecoration(hintText: 'e.g. Morning Q&A'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('Schedule'),
          ),
        ],
      ),
    );
  }

  Widget _eventTile(BuildContext context, LiveStreamModel s) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(15),
      border: Border.all(color: const Color(0xFFE8E2F6)),
    ),
    child: Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0xFFF1ECFC),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.videocam_rounded, color: _violet, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: context.palette.textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                s.formattedStartTime,
                style: TextStyle(
                  color: context.palette.textSecondary,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFFF1ECFC),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Text(
            s.categoryDisplayName,
            style: const TextStyle(
              color: _violet,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
}
