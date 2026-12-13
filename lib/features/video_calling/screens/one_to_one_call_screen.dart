import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/services/permissions/app_permissions_service.dart';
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
  bool _fsOfferSent = false;
  bool _fsOfferHandled = false;
  bool _fsAnswerHandled = false;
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
      _signal.onDisconnected = () =>
          _finish('Signaling disconnected', notify: false);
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
        if (mounted && !_ended) setState(() {});
      };
      _rtc.onConnectionStateChange = (state) {
        if (!mounted || _ended) return;
        if (state == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
          unawaited(CallRingtoneService.instance.stop());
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
          _finish(
            'Connection failed. Check your network and TURN configuration.',
          );
        } else if (state ==
            RTCPeerConnectionState.RTCPeerConnectionStateDisconnected) {
          setState(() => _status = 'Connection interrupted…');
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
      await doc.set({
        'callerUid': uid,
        'calleeUid': widget.targetUid,
        'isVideo': widget.isVideo,
        'status': 'ringing',
        'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }

    _fsSubs.add(
      doc.snapshots().listen((snap) {
        if (_ended || !mounted) return;
        final data = snap.data();
        if (data == null) return;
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

        if (!widget.isIncoming && status == 'accepted' && !_fsOfferSent) {
          _fsOfferSent = true;
          unawaited(_offer());
        }
        if (widget.isIncoming && data['offer'] is Map && !_fsOfferHandled) {
          _fsOfferHandled = true;
          unawaited(_answer(Map<String, dynamic>.from(data['offer'] as Map)));
        }
        if (!widget.isIncoming && data['answer'] is Map && !_fsAnswerHandled) {
          _fsAnswerHandled = true;
          unawaited(
            _remoteAnswer(Map<String, dynamic>.from(data['answer'] as Map)),
          );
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

  Future<void> _offer() async {
    try {
      final offer = await _rtc.createOffer();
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
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    if (currentUid == null || currentUid.isEmpty) return;
    try {
      final inviteCallId =
          '${widget.callId}_inv_${DateTime.now().millisecondsSinceEpoch}';
      await FirebaseFirestore.instance
          .collection('calls')
          .doc(inviteCallId)
          .set({
            'callId': inviteCallId,
            'callerUid': currentUid,
            'calleeUid': targetUid,
            'receiverUid': targetUid,
            'participantUids': [currentUid, targetUid],
            'type': _video ? 'video' : 'audio',
            'status': 'ongoing',
            'roomId': widget.callId,
            'startedAt': FieldValue.serverTimestamp(),
            'createdAt': FieldValue.serverTimestamp(),
          });
      await FirebaseFirestore.instance
          .collection('calls')
          .doc(inviteCallId)
          .collection('signals')
          .doc('session')
          .set({
            'callId': inviteCallId,
            'callerUid': currentUid,
            'calleeUid': targetUid,
            'type': _video ? 'video' : 'audio',
            'status': 'ringing',
            'roomId': widget.callId,
            'createdAt': FieldValue.serverTimestamp(),
          });
      final convId = await ref
          .read(chatRepositoryProvider)
          .ensureDirectConversation(firstUid: currentUid, secondUid: targetUid);
      await FirebaseFirestore.instance
          .collection('conversations')
          .doc(convId)
          .collection('messages')
          .add({
            'senderUid': currentUid,
            'text':
                '${_video ? '📹' : '📞'} Invited you to join a ${_video ? 'video' : 'voice'} call (Room: ${widget.callId})',
            'type': 'text',
            'createdAt': FieldValue.serverTimestamp(),
          });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Invited $targetName to the call')),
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
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF1A162B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final h = MediaQuery.sizeOf(ctx).height;
        return SafeArea(
          child: SizedBox(
            height: (h * 0.45).clamp(300.0, 440.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 16, 16, 10),
                  child: Text(
                    'Invite to Call',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const Divider(color: Colors.white12, height: 1),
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
                        return const Center(
                          child: Text(
                            'No other users available to invite',
                            style: TextStyle(color: Colors.white60),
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
                              style: const TextStyle(color: Colors.white),
                            ),
                            subtitle: Text(
                              'Postgram account',
                              style: const TextStyle(
                                color: Colors.white54,
                                fontSize: 12,
                              ),
                            ),
                            trailing: ElevatedButton(
                              onPressed: () {
                                Navigator.pop(ctx);
                                unawaited(_inviteParticipant(doc.id, name));
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF7C3AED),
                                foregroundColor: Colors.white,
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
    final remoteStream = _rtc.remoteRenderer.srcObject;
    final hasRemoteVideo =
        remoteStream != null && remoteStream.getVideoTracks().isNotEmpty;
    final showRemoteVideo =
        _ready && hasRemoteVideo && (_video || widget.isVideo);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _finish('Call ended');
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            if (showRemoteVideo)
              RTCVideoView(
                _rtc.remoteRenderer,
                objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
              )
            else
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AvatarWidget(
                      photoUrl: widget.targetPhotoUrl,
                      name: widget.targetName,
                      radius: 60,
                    ),
                    const SizedBox(height: 20),
                    Text(
                      widget.targetName,
                      style: const TextStyle(color: Colors.white, fontSize: 24),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _connectedAt == null ? _status : 'Connected · $_duration',
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              ),
            if (_ready && _video)
              Positioned(
                top: 90,
                right: 16,
                width: 110,
                height: 155,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: applyCallPreviewEffect(
                    RTCVideoView(
                      _rtc.localRenderer,
                      mirror: _rtc.isFrontCamera,
                      objectFit:
                          RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                    ),
                    _backgroundEffect,
                  ),
                ),
              ),
            Positioned(
              top: 45,
              left: 18,
              right: 64,
              child: Text(
                '${widget.targetName} · ${_connectedAt == null ? _status : _duration}',
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 16),
              ),
            ),
            Positioned(
              top: 38,
              right: 12,
              child: PopupMenuButton<String>(
                tooltip: 'Call options',
                color: const Color(0xFF1F1B33),
                icon: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.45),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.more_vert_rounded,
                    color: Colors.white,
                  ),
                ),
                onSelected: (value) {
                  if (value == 'invite') {
                    _openInviteSheet();
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem<String>(
                    value: 'invite',
                    child: Row(
                      children: [
                        Icon(
                          Icons.person_add_alt_1_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                        SizedBox(width: 10),
                        Text('Invite', style: TextStyle(color: Colors.white)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              bottom: 42,
              left: 0,
              right: 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _button(_muted ? Icons.mic_off : Icons.mic, () {
                    _rtc.toggleMicrophone();
                    setState(() => _muted = !_muted);
                  }),
                  _button(
                    _video ? Icons.videocam : Icons.videocam_off,
                    () => unawaited(_toggleVideoMode()),
                  ),
                  if (_video)
                    _button(
                      Icons.flip_camera_ios,
                      () => unawaited(_switchCamera()),
                    ),
                  _button(_speaker ? Icons.volume_up : Icons.volume_down, () {
                    _rtc.toggleSpeaker();
                    setState(() => _speaker = !_speaker);
                  }),
                  _button(
                    Icons.call_end,
                    () => _finish('Call ended'),
                    color: Colors.red,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _button(
    IconData icon,
    VoidCallback tap, {
    Color color = Colors.white24,
  }) => CircleAvatar(
    radius: 25,
    backgroundColor: color,
    child: IconButton(
      onPressed: _ready || icon == Icons.call_end ? tap : null,
      icon: Icon(icon, color: Colors.white),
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
