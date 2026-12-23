import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/services/permissions/app_permissions_service.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/avatar_widget.dart';
import 'package:postgram/features/calls/models/call_model.dart';
import 'package:postgram/features/calls/repositories/call_repository.dart';
import 'package:postgram/features/calls/repositories/call_settings_repository.dart';
import 'package:postgram/features/calls/widgets/call_video_preview_effect.dart';
import 'package:postgram/features/messaging/repositories/chat_repository.dart';
import 'package:postgram/features/voice_calling/services/call_ringtone_service.dart';
import 'package:postgram/features/voice_calling/services/signaling_client.dart';
import 'package:postgram/features/voice_calling/services/webrtc_service.dart';

class OneToOneCallScreen extends ConsumerStatefulWidget {
  const OneToOneCallScreen({
    super.key,
    required this.callId,
    required this.targetUid,
    required this.targetName,
    this.targetPhotoUrl,
    this.isVideo = true,
    this.isIncoming = false,
  });
  final String callId, targetUid, targetName;
  final String? targetPhotoUrl;
  final bool isVideo, isIncoming;
  @override
  ConsumerState<OneToOneCallScreen> createState() => _OneToOneCallScreenState();
}

class _OneToOneCallScreenState extends ConsumerState<OneToOneCallScreen> {
  final _rtc = WebRTCService();
  final _signal = SignalingClient.instance;
  String _status = 'Preparing…';
  bool _muted = false,
      _video = true,
      _speaker = false,
      _ended = false,
      _ready = false;
  DateTime? _connectedAt;
  Timer? _timer;
  int _seconds = 0;
  bool _initializing = true;
  bool _usingFirestoreSignaling = false;
  String _backgroundEffect = 'none';
  String _fsOfferSent = '';
  String _fsOfferHandled = '';
  String _fsAnswerHandled = '';
  bool _iceRestarted = false;
  Timer? _iceWatchdog;
  Timer? _reconnectRetry;
  final List<StreamSubscription<dynamic>> _fsSubs = [];

  @override
  void initState() {
    super.initState();
    _video = widget.isVideo;
    _setup();
  }

  Future<void> _setup() async {
    try {
      if (widget.targetUid.isEmpty || widget.callId.isEmpty) {
        throw StateError('Missing call recipient.');
      }
      final permitted = await AppPermissionsService.ensureCallPermissions(
        isVideo: widget.isVideo,
      );
      if (!permitted) {
        _finish(
          widget.isVideo
              ? 'Camera & microphone permissions are required.'
              : 'Microphone permission is required.',
          notify: widget.isIncoming,
          finalStatus: CallStatus.declined,
        );
        return;
      }
      if (widget.isIncoming) {
        final currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';
        final callerAllowed = await ref
            .read(callSettingsRepositoryProvider)
            .isCallerAllowed(
              calleeUid: currentUid,
              callerUid: widget.targetUid,
            );
        if (!callerAllowed) {
          _signal.rejectCall(widget.callId);
          try {
            await FirebaseFirestore.instance
                .collection('calls')
                .doc(widget.callId)
                .collection('signals')
                .doc('session')
                .set({'status': 'declined'}, SetOptions(merge: true));
          } catch (_) {}
          _finish(
            'This caller is not allowed to call you.',
            notify: false,
            finalStatus: CallStatus.declined,
          );
          return;
        }
      }
      _signal.onCallRinging = (id) {
        if (id == widget.callId && mounted) {
          setState(() => _status = 'Ringing…');
        }
      };
      _signal.onCallAccepted = (id) {
        if (id == widget.callId) unawaited(_offer());
      };
      _signal.onOfferReceived = (id, sdp) {
        if (id == widget.callId) unawaited(_answer(sdp));
      };
      _signal.onAnswerReceived = (id, sdp) {
        if (id == widget.callId) unawaited(_remoteAnswer(sdp));
      };
      _signal.onIceCandidateReceived = (id, c) {
        if (id == widget.callId && c['candidate'] is String) {
          unawaited(
            _rtc
                .addCandidate(c['candidate'], c['sdpMid'], c['sdpMLineIndex'])
                .catchError(_fail),
          );
        }
      };
      _signal.onCallRejected = (id) {
        if (id == widget.callId) {
          _finish(
            'Call declined',
            notify: false,
            finalStatus: CallStatus.declined,
          );
        }
      };
      _signal.onCallEnded = (id) {
        if (id == widget.callId) {
          _finish(
            'Call ended',
            notify: false,
            finalStatus: CallStatus.completed,
          );
        }
      };
      _signal.onCallMissed = (id) {
        if (id == widget.callId) {
          _finish('Call missed', notify: false, finalStatus: CallStatus.missed);
        }
      };
      _signal.onCallBusy = (id) {
        if (id == widget.callId) {
          _finish(
            'User is busy',
            notify: false,
            finalStatus: CallStatus.declined,
          );
        }
      };
      _signal.onCallFailed = (id, reason) {
        if (id == widget.callId) _finish(reason, notify: false);
      };
      // A signaling-socket drop must NEVER end an established call: WebRTC
      // media flows peer-to-peer and does not need the socket. Only tear down
      // when the call never got connected; otherwise quietly reconnect.
      _signal.onDisconnected = () {
        if (_ended) return;
        if (_connectedAt == null) {
          _finish('Signaling disconnected', notify: false);
          return;
        }
        if (mounted) setState(() => _status = 'Connection interrupted…');
        unawaited(_reconnectSignaling());
      };
      _signal.onReconnected = () {
        if (_ended || _connectedAt == null) return;
        if (mounted && _rtc.peerConnection != null) {
          setState(() => _status = 'Connected');
        }
      };
      _rtc.onIceCandidate = (c) {
        if (!_ended && c.candidate != null && c.candidate!.isNotEmpty) {
          if (_usingFirestoreSignaling) {
            final subCol = widget.isIncoming
                ? 'calleeCandidates'
                : 'callerCandidates';
            unawaited(
              _sessionSignalDoc()
                  .collection(subCol)
                  .add(c.toMap())
                  .then<void>((_) {})
                  .catchError((_) {}),
            );
          } else {
            _signal.sendIceCandidate(
              callId: widget.callId,
              candidate: c.toMap(),
            );
          }
        }
      };
      _rtc.onAddRemoteStream = (_) {
        if (!mounted || _ended) return;
        unawaited(CallRingtoneService.instance.stop());
        if (_connectedAt == null) {
          _connectedAt = DateTime.now();
          _timer?.cancel();
          _timer = Timer.periodic(const Duration(seconds: 1), (_) {
            if (mounted) {
              setState(
                () => _seconds = DateTime.now()
                    .difference(_connectedAt!)
                    .inSeconds,
              );
            }
          });
        }
        setState(() => _status = 'Connected');
      };
      _rtc.onConnectionStateChange = (state) {
        if (!mounted || _ended) return;
        if (state == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
          unawaited(CallRingtoneService.instance.stop());
          _iceWatchdog?.cancel();
          _iceRestarted = false;
          if (_connectedAt == null) {
            _connectedAt = DateTime.now();
            _timer = Timer.periodic(const Duration(seconds: 1), (_) {
              if (mounted) {
                setState(
                  () => _seconds = DateTime.now()
                      .difference(_connectedAt!)
                      .inSeconds,
                );
              }
            });
          }
          setState(() => _status = 'Connected');
        } else if (state ==
            RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
          // Transient ICE failure: try an ICE restart before giving up so a
          // network switch (wifi↔mobile) does not hang up the call.
          unawaited(_recoverConnection());
        } else if (state ==
            RTCPeerConnectionState.RTCPeerConnectionStateDisconnected) {
          setState(() => _status = 'Connection interrupted…');
          _scheduleIceWatchdog();
        }
      };

      bool socketReady = false;
      try {
        await _signal.connect().timeout(const Duration(seconds: 3));
        socketReady = _signal.socket?.connected == true;
      } catch (_) {
        socketReady = false;
      }
      _usingFirestoreSignaling = !socketReady;

      if (!mounted || _ended) return;
      await _rtc.initializeRenderers();
      if (!mounted || _ended) return;
      var callPreferences = CallSettingsRepository.defaults;
      var callOptions = CallSettingsRepository.optionDefaults;
      try {
        final settings = ref.read(callSettingsRepositoryProvider);
        callPreferences = await settings.load();
        callOptions = await settings.loadOptions();
      } catch (_) {}
      final speakerOutput = callOptions['speakerOutput'] ?? 'automatic';
      final defaultSpeaker = callOptions['defaultSpeaker'] ?? 'automatic';
      final selectedSpeaker = speakerOutput == 'automatic'
          ? defaultSpeaker
          : speakerOutput;
      _speaker =
          selectedSpeaker == 'speaker' ||
          (selectedSpeaker == 'automatic' && widget.isVideo);
      _backgroundEffect = callOptions['backgroundEffect'] ?? 'none';
      try {
        await _rtc.createLocalStream(
          isVideo: widget.isVideo,
          noiseCancellation: callPreferences['noiseCancellation'] ?? true,
          echoCancellation: callPreferences['echoCancellation'] ?? true,
          videoQuality: callOptions['videoQuality'] ?? 'standard',
          cameraSelection: callOptions['cameraSelection'] ?? 'front',
        );
        _rtc.setSpeaker(_speaker);
      } catch (_) {
        if (widget.isVideo) {
          await _rtc.createLocalStream(
            isVideo: false,
            noiseCancellation: callPreferences['noiseCancellation'] ?? true,
            echoCancellation: callPreferences['echoCancellation'] ?? true,
            videoQuality: callOptions['videoQuality'] ?? 'standard',
            cameraSelection: callOptions['cameraSelection'] ?? 'front',
          );
          _rtc.setSpeaker(_speaker);
          _video = false;
        } else {
          rethrow;
        }
      }
      if (!mounted || _ended) return;
      setState(() {
        _ready = true;
        _status = widget.isIncoming ? 'Connecting…' : 'Ringing…';
      });
      if (!widget.isIncoming) {
        unawaited(CallRingtoneService.instance.startOutgoingRingback());
      }
      if (_usingFirestoreSignaling) {
        await _startFirestoreCallSignaling();
      } else if (widget.isIncoming) {
        _signal.acceptCall(widget.callId);
      } else {
        _signal.initiateCall(
          callId: widget.callId,
          receiverUid: widget.targetUid,
          isVideo: widget.isVideo,
        );
      }
    } catch (e) {
      _fail(e);
    } finally {
      _initializing = false;
      if (_ended || !mounted) await _rtc.dispose();
    }
  }

  DocumentReference<Map<String, dynamic>> _sessionSignalDoc() =>
      FirebaseFirestore.instance
          .collection('calls')
          .doc(widget.callId)
          .collection('signals')
          .doc('session');

  Future<void> _startFirestoreCallSignaling() async {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final doc = _sessionSignalDoc();
    if (widget.isIncoming) {
      await doc.set({
        'status': 'accepted',
        'calleeUid': uid,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } else {
      final existing = await doc.get();
      final existingStatus = existing.data()?['status']?.toString();
      await doc.set({
        'callerUid': uid,
        'calleeUid': widget.targetUid,
        'isVideo': widget.isVideo,
        if (existingStatus == null || existingStatus.isEmpty)
          'status': 'ringing',
        'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }

    _fsSubs.add(
      doc.snapshots().listen((snap) {
        if (_ended || !mounted) return;
        final data = snap.data();
        if (data == null) return;
        final upgradeRoom = data['upgradeToGroupRoom']?.toString();
        if (upgradeRoom != null && upgradeRoom.isNotEmpty) {
          _ended = true;
          unawaited(CallRingtoneService.instance.stop());
          for (final sub in _fsSubs) {
            unawaited(sub.cancel());
          }
          _fsSubs.clear();
          _timer?.cancel();
          unawaited(_rtc.dispose());
          if (mounted) {
            context.pushReplacement(
              '/calls/group',
              extra: {
                'roomId': upgradeRoom,
                'name': 'Group Call',
                'video': _video || widget.isVideo,
              },
            );
          }
          return;
        }
        final status = data['status']?.toString();
        if (status == 'declined') {
          _finish(
            'Call declined',
            notify: false,
            finalStatus: CallStatus.declined,
          );
          return;
        }
        if (status == 'ended') {
          _finish(
            'Call ended',
            notify: false,
            finalStatus: CallStatus.completed,
          );
          return;
        }

        if (!widget.isIncoming && status == 'accepted' && _fsOfferSent.isEmpty) {
          _fsOfferSent = 'sent';
          unawaited(_offer());
        }
        if (widget.isIncoming && data['offer'] is Map) {
          final offerSdp = (data['offer'] as Map)['sdp']?.toString() ?? '';
          if (offerSdp.isNotEmpty && offerSdp != _fsOfferHandled) {
            // Track the exact SDP (not a bool) so a renegotiated offer after
            // an ICE restart is handled too.
            _fsOfferHandled = offerSdp;
            unawaited(_answer(Map<String, dynamic>.from(data['offer'] as Map)));
          }
        }
        if (!widget.isIncoming && data['answer'] is Map) {
          final answerSdp = (data['answer'] as Map)['sdp']?.toString() ?? '';
          if (answerSdp.isNotEmpty && answerSdp != _fsAnswerHandled) {
            _fsAnswerHandled = answerSdp;
            unawaited(
              _remoteAnswer(Map<String, dynamic>.from(data['answer'] as Map)),
            );
          }
        }
      }),
    );

    final remoteCandCol = widget.isIncoming
        ? 'callerCandidates'
        : 'calleeCandidates';
    _fsSubs.add(
      doc.collection(remoteCandCol).snapshots().listen((snap) {
        if (_ended) return;
        for (final change in snap.docChanges) {
          if (change.type == DocumentChangeType.added) {
            final c = change.doc.data();
            if (c != null && c['candidate'] is String) {
              unawaited(
                _rtc
                    .addCandidate(
                      c['candidate'] as String,
                      c['sdpMid'] as String?,
                      (c['sdpMLineIndex'] as num?)?.toInt(),
                    )
                    .catchError((_) {}),
              );
            }
          }
        }
      }),
    );
  }

  Future<void> _offer({bool iceRestart = false}) async {
    try {
      final offer = await _rtc.createOffer(iceRestart: iceRestart);
      if (!_ended) {
        final sdp = {'sdp': offer.sdp, 'type': offer.type};
        if (_usingFirestoreSignaling) {
          await _sessionSignalDoc().set({
            'offer': sdp,
          }, SetOptions(merge: true));
        } else {
          _signal.sendOffer(callId: widget.callId, sdp: sdp);
        }
      }
    } catch (e) {
      _fail(e);
    }
  }

  /// Tries to recover a broken peer connection with an ICE restart instead of
  /// hanging up. Only the offerer renegotiates; the answerer just restarts
  /// ICE and waits for the new offer.
  Future<void> _recoverConnection() async {
    if (_ended || _rtc.peerConnection == null) return;
    if (_connectedAt == null) {
      // Never connected: no media to preserve, fail normally.
      _finish('Connection failed. Check your network and TURN configuration.');
      return;
    }
    if (_iceRestarted) {
      _finish('Connection lost.');
      return;
    }
    _iceRestarted = true;
    _iceWatchdog?.cancel();
    if (mounted) setState(() => _status = 'Reconnecting…');
    await _rtc.restartIce();
    if (_ended) return;
    if (!widget.isIncoming) {
      // We created the original offer: drive the renegotiation.
      await _offer(iceRestart: true);
    }
    // Give the restart up to 20s to re-establish media before giving up.
    _scheduleIceWatchdog(timeout: const Duration(seconds: 20), giveUp: true);
  }

  /// If the peer connection stays interrupted for [timeout], attempt
  /// recovery; with [giveUp] set, end the call when recovery already failed.
  void _scheduleIceWatchdog({
    Duration timeout = const Duration(seconds: 12),
    bool giveUp = false,
  }) {
    _iceWatchdog?.cancel();
    _iceWatchdog = Timer(timeout, () {
      if (_ended || !mounted) return;
      final state = _rtc.peerConnection?.connectionState;
      if (state == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
        return;
      }
      if (giveUp) {
        _finish('Connection lost.');
      } else {
        unawaited(_recoverConnection());
      }
    });
  }

  /// Reconnects the signaling socket in the background. The P2P media keeps
  /// flowing meanwhile, so the call itself is not affected.
  Future<void> _reconnectSignaling() async {
    if (_ended || _usingFirestoreSignaling) return;
    _reconnectRetry?.cancel();
    for (var attempt = 0; attempt < 3 && !_ended; attempt++) {
      await Future<void>.delayed(Duration(seconds: 2 * (attempt + 1)));
      if (_ended) return;
      try {
        await _signal.connect().timeout(const Duration(seconds: 8));
        if (_signal.socket?.connected == true) return;
      } catch (_) {
        // Try again; the call continues over the existing P2P media.
      }
    }
  }

  Future<void> _answer(Map<String, dynamic> sdp) async {
    try {
      await _rtc.setRemoteDescription(sdp['sdp'], sdp['type']);
      final answer = await _rtc.createAnswer();
      if (!_ended) {
        final ans = {'sdp': answer.sdp, 'type': answer.type};
        if (_usingFirestoreSignaling) {
          await _sessionSignalDoc().set({
            'answer': ans,
          }, SetOptions(merge: true));
        } else {
          _signal.sendAnswer(callId: widget.callId, sdp: ans);
        }
      }
    } catch (e) {
      _fail(e);
    }
  }

  Future<void> _remoteAnswer(Map<String, dynamic> sdp) async {
    try {
      await _rtc.setRemoteDescription(sdp['sdp'], sdp['type']);
    } catch (e) {
      _fail(e);
    }
  }

  void _fail(Object error) {
    _finish('Call failed: $error');
  }

  void _finish(String message, {bool notify = true, CallStatus? finalStatus}) {
    if (_ended) return;
    _ended = true;
    unawaited(CallRingtoneService.instance.stop());
    for (final sub in _fsSubs) {
      unawaited(sub.cancel());
    }
    _fsSubs.clear();
    if (notify) {
      if (_usingFirestoreSignaling) {
        unawaited(
          _sessionSignalDoc()
              .set({'status': 'ended'}, SetOptions(merge: true))
              .catchError((_) {}),
        );
      } else {
        _signal.endCall(widget.callId);
      }
    }
    unawaited(
      _persistCallEnd(
        finalStatus ??
            (_connectedAt == null ? CallStatus.missed : CallStatus.completed),
      ),
    );
    _signal.clearCallHandlers();
    _timer?.cancel();
    _iceWatchdog?.cancel();
    _reconnectRetry?.cancel();
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/messaging');
      }
    }
  }

  Future<void> _persistCallEnd(CallStatus status) async {
    try {
      final repository = ref.read(callRepositoryProvider);
      if (status == CallStatus.missed) {
        await repository.markMissed(widget.callId);
      } else if (status == CallStatus.declined) {
        await repository.markDeclined(widget.callId);
      } else {
        await repository.endCall(widget.callId, durationSeconds: _seconds);
      }
      final currentUid = FirebaseAuth.instance.currentUser?.uid;
      if (currentUid != null &&
          currentUid.isNotEmpty &&
          widget.targetUid.isNotEmpty) {
        final convId = await ref
            .read(chatRepositoryProvider)
            .ensureDirectConversation(
              firstUid: currentUid,
              secondUid: widget.targetUid,
            );
        final icon = (_video || widget.isVideo)
            ? '📹 Video call'
            : '📞 Voice call';
        final summary = status == CallStatus.missed
            ? '$icon · Missed'
            : (status == CallStatus.declined
                  ? '$icon · Declined'
                  : '$icon · $_duration');
        await FirebaseFirestore.instance
            .collection('conversations')
            .doc(convId)
            .set({
              'lastMessage': summary,
              'lastMessageTime': DateTime.now().toIso8601String(),
              'lastCallType': (_video || widget.isVideo) ? 'video' : 'audio',
              'lastCallDurationSeconds': _seconds,
              'updatedAt': FieldValue.serverTimestamp(),
            }, SetOptions(merge: true));
      }
    } catch (error) {
      debugPrint('Could not update call history: $error');
    }
  }

  @override
  void dispose() {
    unawaited(CallRingtoneService.instance.stop());
    for (final sub in _fsSubs) {
      unawaited(sub.cancel());
    }
    _fsSubs.clear();
    if (!_ended) {
      if (_usingFirestoreSignaling) {
        unawaited(
          _sessionSignalDoc()
              .set({'status': 'ended'}, SetOptions(merge: true))
              .catchError((_) {}),
        );
      } else {
        _signal.endCall(widget.callId);
      }
      unawaited(
        _persistCallEnd(
          _connectedAt == null ? CallStatus.missed : CallStatus.completed,
        ),
      );
    }
    _ended = true;
    _signal.clearCallHandlers();
    _timer?.cancel();
    _iceWatchdog?.cancel();
    _reconnectRetry?.cancel();
    if (!_initializing) unawaited(_rtc.dispose());
    super.dispose();
  }

  Future<void> _toggleVideoMode() async {
    if (_video) {
      _rtc.toggleCamera();
      if (mounted) setState(() => _video = false);
      return;
    }
    final enabled = await _rtc.enableVideo();
    if (!enabled) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Camera unavailable for video switch')),
        );
      }
      return;
    }
    if (mounted) setState(() => _video = true);
    // Renegotiate if peer connection is already active so remote receives video.
    if (_rtc.peerConnection != null && _connectedAt != null) {
      await _offer();
    }
  }

  Future<void> _inviteParticipant(String targetUid, String targetName) async {
    final currentUser = FirebaseAuth.instance.currentUser;
    final currentUid = currentUser?.uid ?? '';
    if (currentUid.isEmpty) return;
    try {
      final groupRoomId = 'call_${widget.callId}';
      await ref.read(callRepositoryProvider).startGroupCall(
        roomId: groupRoomId,
        groupName: 'Group Call',
        type: (_video || widget.isVideo) ? CallType.video : CallType.voice,
        participants: [
          CallParticipant(
            uid: currentUid,
            name: currentUser?.displayName ?? 'You',
            photoUrl: currentUser?.photoURL,
          ),
          CallParticipant(
            uid: widget.targetUid,
            name: widget.targetName,
            photoUrl: widget.targetPhotoUrl,
          ),
          CallParticipant(uid: targetUid, name: targetName),
        ],
      );
      await _sessionSignalDoc().set({
        'upgradeToGroupRoom': groupRoomId,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      final convId = await ref
          .read(chatRepositoryProvider)
          .ensureDirectConversation(firstUid: currentUid, secondUid: targetUid);
      await FirebaseFirestore.instance
          .collection('conversations')
          .doc(convId)
          .collection('messages')
          .add({
            'senderUid': currentUid,
            'conversationId': convId,
            'text':
                '${_video ? '📹' : '📞'} Invited you to join a ${_video ? 'video' : 'voice'} call',
            'type': 'text',
            'createdAt': DateTime.now().toIso8601String(),
          });
      if (!mounted) return;
      _ended = true;
      unawaited(CallRingtoneService.instance.stop());
      for (final sub in _fsSubs) {
        unawaited(sub.cancel());
      }
      _fsSubs.clear();
      _timer?.cancel();
      await _rtc.dispose();
      if (!mounted) return;
      context.pushReplacement(
        '/calls/group',
        extra: {
          'roomId': groupRoomId,
          'name': 'Group Call',
          'video': _video || widget.isVideo,
        },
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not invite $targetName: $e')),
      );
    }
  }

  void _openInviteSheet() {
    final currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final palette = context.palette;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.overlay,
      constraints: const BoxConstraints(maxWidth: 540),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final sheetPalette = ctx.palette;
        final h = MediaQuery.sizeOf(ctx).height;
        return SafeArea(
          child: SizedBox(
            height: (h * 0.45).clamp(300.0, 440.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
                  child: Text(
                    'Invite to Call',
                    style: TextStyle(
                      color: sheetPalette.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Divider(color: sheetPalette.border, height: 1),
                Expanded(
                  child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: FirebaseFirestore.instance
                        .collection('users')
                        .limit(30)
                        .snapshots(),
                    builder: (context, snap) {
                      if (snap.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final docs = (snap.data?.docs ?? const [])
                          .where(
                            (d) =>
                                d.id != currentUid && d.id != widget.targetUid,
                          )
                          .toList();
                      if (docs.isEmpty) {
                        return Center(
                          child: Text(
                            'No other users available to invite',
                            style: TextStyle(color: sheetPalette.textSecondary),
                          ),
                        );
                      }
                      return ListView.builder(
                        itemCount: docs.length,
                        itemBuilder: (_, index) {
                          final doc = docs[index];
                          final data = doc.data();
                          final name =
                              (data['displayName'] as String?)
                                      ?.trim()
                                      .isNotEmpty ==
                                  true
                              ? data['displayName'] as String
                              : (data['username'] as String? ?? 'User');
                          final photo = data['photoUrl'] as String?;
                          return ListTile(
                            leading: AvatarWidget(
                              photoUrl: photo,
                              name: name,
                              radius: 20,
                            ),
                            title: Text(
                              name,
                              style: TextStyle(color: sheetPalette.textPrimary),
                            ),
                            subtitle: Text(
                              'Postgram account',
                              style: TextStyle(
                                color: sheetPalette.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                            trailing: ElevatedButton(
                              onPressed: () {
                                Navigator.pop(ctx);
                                unawaited(_inviteParticipant(doc.id, name));
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: sheetPalette.brand,
                                foregroundColor: sheetPalette.onBrand,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 6,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(18),
                                ),
                              ),
                              child: const Text('Invite'),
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

  String get _duration =>
      '${(_seconds ~/ 60).toString().padLeft(2, '0')}:${(_seconds % 60).toString().padLeft(2, '0')}';
  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final remoteStream = _rtc.remoteRenderer.srcObject;
    final hasRemoteVideo =
        remoteStream != null && remoteStream.getVideoTracks().isNotEmpty;
    final showRemoteVideo =
        _ready && hasRemoteVideo && (_video || widget.isVideo);

    // Keep dark video-call chrome while remote video is visible so media stays
    // clear and readable; adapt to the active Postgram theme when showing the
    // avatar / audio-call view.
    final overlayTextColor =
        showRemoteVideo ? palette.onMedia : palette.textPrimary;
    final overlaySubtextColor = showRemoteVideo
        ? palette.onMedia.withValues(alpha: 0.78)
        : palette.textSecondary;
    final controlSurface = showRemoteVideo
        ? Colors.black.withValues(alpha: 0.48)
        : palette.elevated;
    final controlForeground =
        showRemoteVideo ? palette.onMedia : palette.textPrimary;
    final controlBorder = showRemoteVideo
        ? Border.all(color: palette.onMedia.withValues(alpha: 0.18))
        : Border.all(color: palette.border);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _finish('Call ended');
      },
      child: Scaffold(
        backgroundColor: showRemoteVideo ? Colors.black : palette.background,
        body: LayoutBuilder(
          builder: (context, constraints) {
            final isCompact = constraints.maxWidth < 360;
            final isWide = constraints.maxWidth >= 600;
            final pipWidth = (constraints.maxWidth * (isWide ? 0.18 : 0.28))
                .clamp(92.0, 200.0);
            final pipHeight = pipWidth * 1.38;
            final avatarRadius = isWide ? 72.0 : (isCompact ? 48.0 : 60.0);
            final controlRadius = isCompact ? 22.0 : 26.0;

            return Stack(
              fit: StackFit.expand,
              children: [
                if (showRemoteVideo) ...[
                  RTCVideoView(
                    _rtc.remoteRenderer,
                    objectFit:
                        RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                  ),
                  // Top scrim keeps caller title and menu readable over video.
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: 120,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withValues(alpha: 0.65),
                              Colors.black.withValues(alpha: 0.0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Bottom scrim keeps call controls readable over bright video.
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    height: 160,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(gradient: palette.mediaInk),
                      ),
                    ),
                  ),
                ] else
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AvatarWidget(
                            photoUrl: widget.targetPhotoUrl,
                            name: widget.targetName,
                            radius: avatarRadius,
                          ),
                          const SizedBox(height: 20),
                          Text(
                            widget.targetName,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: overlayTextColor,
                              fontSize: isCompact ? 20 : 24,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _connectedAt == null
                                ? _status
                                : 'Connected · $_duration',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: overlaySubtextColor,
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                SafeArea(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (_ready && _video)
                        Positioned(
                          top: 56,
                          right: 16,
                          width: pipWidth,
                          height: pipHeight,
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: showRemoteVideo
                                    ? palette.onMedia.withValues(alpha: 0.28)
                                    : palette.border,
                                width: 1.5,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: palette.shadow,
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12.5),
                              child: applyCallPreviewEffect(
                                RTCVideoView(
                                  _rtc.localRenderer,
                                  mirror: _rtc.isFrontCamera,
                                  objectFit: RTCVideoViewObjectFit
                                      .RTCVideoViewObjectFitCover,
                                ),
                                _backgroundEffect,
                              ),
                            ),
                          ),
                        ),
                      Positioned(
                        top: 8,
                        left: 16,
                        right: 12,
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${widget.targetName} · ${_connectedAt == null ? _status : _duration}',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: overlayTextColor,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  shadows: showRemoteVideo
                                      ? const [
                                          Shadow(
                                            blurRadius: 6,
                                            color: Colors.black54,
                                          ),
                                        ]
                                      : null,
                                ),
                              ),
                            ),
                            PopupMenuButton<String>(
                              tooltip: 'Call options',
                              color: palette.overlay,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                                side: BorderSide(color: palette.border),
                              ),
                              icon: Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: controlSurface,
                                  shape: BoxShape.circle,
                                  border: controlBorder,
                                ),
                                child: Icon(
                                  Icons.more_vert_rounded,
                                  color: controlForeground,
                                  size: 20,
                                ),
                              ),
                              onSelected: (value) {
                                if (value == 'invite') {
                                  _openInviteSheet();
                                }
                              },
                              itemBuilder: (_) => [
                                PopupMenuItem<String>(
                                  value: 'invite',
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.person_add_alt_1_rounded,
                                        color: palette.textPrimary,
                                        size: 20,
                                      ),
                                      const SizedBox(width: 10),
                                      Text(
                                        'Invite',
                                        style: TextStyle(
                                          color: palette.textPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Positioned(
                        bottom: isCompact ? 16 : 24,
                        left: 16,
                        right: 16,
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 460),
                            child: Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: isCompact ? 8 : 14,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: showRemoteVideo
                                    ? Colors.black.withValues(alpha: 0.42)
                                    : palette.surface,
                                borderRadius: BorderRadius.circular(32),
                                border: showRemoteVideo
                                    ? Border.all(
                                        color: palette.onMedia
                                            .withValues(alpha: 0.14),
                                      )
                                    : Border.all(color: palette.border),
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceEvenly,
                                children: [
                                  _button(
                                    icon: _muted ? Icons.mic_off : Icons.mic,
                                    tooltip:
                                        _muted ? 'Unmute microphone' : 'Mute microphone',
                                    tap: () {
                                      _rtc.toggleMicrophone();
                                      setState(() => _muted = !_muted);
                                    },
                                    radius: controlRadius,
                                    backgroundColor: _muted
                                        ? (showRemoteVideo
                                              ? palette.onMedia
                                              : palette.textPrimary)
                                        : controlSurface,
                                    iconColor: _muted
                                        ? (showRemoteVideo
                                              ? DesignTokens.lightTextPrimary
                                              : palette.background)
                                        : controlForeground,
                                    border: _muted ? null : controlBorder,
                                  ),
                                  _button(
                                    icon: _video
                                        ? Icons.videocam
                                        : Icons.videocam_off,
                                    tooltip: _video
                                        ? 'Turn camera off'
                                        : 'Turn camera on',
                                    tap: () => unawaited(_toggleVideoMode()),
                                    radius: controlRadius,
                                    backgroundColor: !_video
                                        ? (showRemoteVideo
                                              ? palette.onMedia
                                              : palette.textPrimary)
                                        : controlSurface,
                                    iconColor: !_video
                                        ? (showRemoteVideo
                                              ? DesignTokens.lightTextPrimary
                                              : palette.background)
                                        : controlForeground,
                                    border: !_video ? null : controlBorder,
                                  ),
                                  if (_video)
                                    _button(
                                      icon: Icons.flip_camera_ios,
                                      tooltip: 'Switch camera',
                                      tap: () => unawaited(_switchCamera()),
                                      radius: controlRadius,
                                      backgroundColor: controlSurface,
                                      iconColor: controlForeground,
                                      border: controlBorder,
                                    ),
                                  _button(
                                    icon: _speaker
                                        ? Icons.volume_up
                                        : Icons.volume_down,
                                    tooltip: _speaker
                                        ? 'Disable speaker'
                                        : 'Enable speaker',
                                    tap: () {
                                      _rtc.toggleSpeaker();
                                      setState(() => _speaker = !_speaker);
                                    },
                                    radius: controlRadius,
                                    backgroundColor: _speaker
                                        ? palette.brand
                                        : controlSurface,
                                    iconColor: _speaker
                                        ? palette.onBrand
                                        : controlForeground,
                                    border: _speaker ? null : controlBorder,
                                  ),
                                  _button(
                                    icon: Icons.call_end,
                                    tooltip: 'End call',
                                    tap: () => _finish('Call ended'),
                                    radius: controlRadius,
                                    backgroundColor: palette.negative,
                                    iconColor: palette.onBrand,
                                    enabledWhenNotReady: true,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _button({
    required IconData icon,
    required String tooltip,
    required VoidCallback tap,
    required double radius,
    required Color backgroundColor,
    required Color iconColor,
    Border? border,
    bool enabledWhenNotReady = false,
  }) => Container(
    width: radius * 2,
    height: radius * 2,
    decoration: BoxDecoration(
      color: backgroundColor,
      shape: BoxShape.circle,
      border: border,
    ),
    child: IconButton(
      tooltip: tooltip,
      onPressed: _ready || enabledWhenNotReady ? tap : null,
      icon: Icon(icon, color: iconColor, size: radius * 0.88),
      padding: EdgeInsets.zero,
    ),
  );

  Future<void> _switchCamera() async {
    try {
      await _rtc.switchCamera();
      if (mounted) setState(() {});
    } catch (error) {
      _fail(error);
    }
  }
}
