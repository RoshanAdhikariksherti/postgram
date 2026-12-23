import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/calls/models/call_model.dart';
import 'package:postgram/features/calls/repositories/call_repository.dart';
import 'package:postgram/features/calls/repositories/call_settings_repository.dart';
import 'package:postgram/features/calls/services/group_webrtc_service.dart';
import 'package:postgram/features/calls/widgets/call_video_preview_effect.dart';
import 'package:postgram/features/groups/repositories/group_repository.dart';
import 'package:postgram/features/voice_calling/services/signaling_client.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Active group call styled after UIUX `x (63).png` / `x (76).png`.
class GroupCallScreen extends ConsumerStatefulWidget {
  const GroupCallScreen({
    super.key,
    this.groupName,
    this.memberCount,
    this.isVideo,
    this.roomId = 'default_group_room',
  });

  final String? groupName;
  final int? memberCount;
  final bool? isVideo;
  final String roomId;

  @override
  ConsumerState<GroupCallScreen> createState() => _GroupCallScreenState();
}

class _GroupCallScreenState extends ConsumerState<GroupCallScreen> {
  late final bool _isVideo;
  final _rtc = GroupWebRTCService();
  final _signal = SignalingClient.instance;
  final List<String> _participants = [];
  final Map<String, String> _peerNames = {};
  Timer? _timer;
  int _seconds = 0;
  bool _muted = false;
  bool _cameraOn = true;
  bool _speaker = true;
  bool _joining = true;
  bool _ending = false;
  String? _error;
  String? _callId;
  String _groupName = 'Group call';
  CallModel? _callModel;
  bool _usingFirestoreSignaling = false;
  bool _cameraFront = true;
  String _backgroundEffect = 'none';
  String _groupGridCamera = 'fill';
  final List<StreamSubscription<dynamic>> _fsSubs = [];
  final Map<String, StreamSubscription<dynamic>> _fsPairSubs = {};
  final Set<String> _fsOfferedPeers = {};
  final Set<String> _fsAnsweredPeers = {};
  final Set<String> _fsOfferHandled = {};
  final Map<String, String> _fsHandledOfferSdp = {};
  final Map<String, String> _fsHandledAnswerSdp = {};
  final Map<String, DateTime> _peerRetryAt = {};
  bool _signalingReconnecting = false;

  @override
  void initState() {
    super.initState();
    _isVideo = widget.isVideo ?? true;
    _cameraOn = _isVideo;
    _setupGroupCall();
  }

  Future<void> _setupGroupCall() async {
    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) throw StateError('Sign in to call your group.');
      final isGroupRoom = widget.roomId.startsWith('group_');
      final isCallRoom = widget.roomId.startsWith('call_');
      if (!isGroupRoom && !isCallRoom) {
        throw StateError('Open a group or active call to join.');
      }

      // Join an existing ongoing call for this roomId if one is already active
      // so all peers share the exact same Firestore active_peers/group_signals room.
      String? existingCallId;
      CallModel? existingCallModel;
      try {
        final existingSnap = await FirebaseFirestore.instance
            .collection('calls')
            .where('participantUids', arrayContains: currentUser.uid)
            .where('status', isEqualTo: 'ongoing')
            .limit(15)
            .get();
        for (final doc in existingSnap.docs) {
          final data = doc.data();
          if (data['roomId'] == widget.roomId &&
              data['isGroupCall'] == true) {
            existingCallId = doc.id;
            existingCallModel = CallModel.fromMap(data, doc.id);
            break;
          }
        }
      } catch (_) {}

      late final String callId;
      if (existingCallId != null && existingCallModel != null) {
        callId = existingCallId;
        _groupName =
            widget.groupName ?? existingCallModel.groupName ?? 'Group call';
        _callId = callId;
        _callModel = existingCallModel;
      } else if (isGroupRoom) {
        final groupId = widget.roomId.substring('group_'.length);
        final group = await ref.read(groupRepositoryProvider).getGroup(groupId);
        if (group == null || !group.memberUids.contains(currentUser.uid)) {
          throw StateError('Only group members can join this call.');
        }
        if (group.memberUids.length > 8) {
          throw StateError(
            'This version supports up to 8 people per group call.',
          );
        }

        _groupName = widget.groupName ?? group.name;
        final participants = group.memberUids
            .map(
              (uid) => CallParticipant(
                uid: uid,
                name: uid == currentUser.uid
                    ? (currentUser.displayName ?? 'You')
                    : 'Group member',
              ),
            )
            .toList();
        callId = await ref
            .read(callRepositoryProvider)
            .startGroupCall(
              roomId: widget.roomId,
              groupName: _groupName,
              type: _isVideo ? CallType.video : CallType.voice,
              participants: participants,
            );
        _callId = callId;
        _callModel = CallModel(
          id: callId,
          callerUid: currentUser.uid,
          callerName: currentUser.displayName ?? 'You',
          callerPhoto: currentUser.photoURL,
          calleeUid: group.memberUids.firstWhere(
            (uid) => uid != currentUser.uid,
            orElse: () => '',
          ),
          calleeName: _groupName,
          participantUids: group.memberUids,
          participants: participants,
          type: _isVideo ? CallType.video : CallType.voice,
          status: CallStatus.ongoing,
          direction: CallDirection.outgoing,
          startedAt: DateTime.now(),
          isGroupCall: true,
          groupName: _groupName,
          roomId: widget.roomId,
        );
      } else {
        throw StateError('This group call has ended or is no longer active.');
      }

      _signal
        ..onGroupPeerJoined = _peerJoined
        ..onGroupPeerLeft = _peerLeft
        ..onGroupOfferReceived = _offerReceived
        ..onGroupAnswerReceived = _answerReceived
        ..onGroupIceCandidateReceived = _iceReceived;
      // A socket drop must not tear the mesh down: media flows peer-to-peer.
      // Just reconnect the socket quietly and re-join the room so future
      // join/leave events keep flowing.
      _signal.onDisconnected = () {
        if (_ending || _usingFirestoreSignaling) return;
        unawaited(_rejoinSignaling());
      };
      _rtc
        ..onRemoteStreamsChanged = _refresh
        ..onPeerError = _peerError;

      bool socketReady = false;
      try {
        await _signal.connect().timeout(const Duration(seconds: 3));
        socketReady = _signal.socket?.connected == true;
      } catch (_) {
        socketReady = false;
      }
      _usingFirestoreSignaling = !socketReady;

      await _rtc.initializeRenderers();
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
          (selectedSpeaker == 'automatic' && _isVideo);
      _cameraFront = (callOptions['cameraSelection'] ?? 'front') != 'back';
      _backgroundEffect = callOptions['backgroundEffect'] ?? 'none';
      _groupGridCamera = callOptions['groupGridCamera'] ?? 'fill';
      await _rtc.createLocalStream(
        isVideo: _isVideo,
        noiseCancellation: callPreferences['noiseCancellation'] ?? true,
        echoCancellation: callPreferences['echoCancellation'] ?? true,
        videoQuality: callOptions['videoQuality'] ?? 'standard',
        cameraSelection: _cameraFront ? 'front' : 'back',
      );
      _rtc.toggleSpeaker(_speaker);

      if (_usingFirestoreSignaling) {
        await _startFirestoreGroupSignaling(callId, currentUser);
      } else {
        final result = await _signal.joinGroup(widget.roomId);
        final error = result['error'];
        if (error != null) throw StateError(error.toString());

        final peerUids = List<String>.from(result['peerUids'] ?? []);
        _participants
          ..clear()
          ..addAll(peerUids);
        for (final uid in peerUids) {
          unawaited(_connectToPeer(uid));
        }
      }
      if (!mounted) return;
      setState(() => _joining = false);
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => _seconds++);
      });
    } catch (error) {
      if (_callId != null) {
        try {
          await ref.read(callRepositoryProvider).markMissed(_callId!);
        } catch (_) {}
      }
      await _rtc.dispose();
      if (mounted) {
        setState(() {
          _error = error.toString().replaceFirst('Bad state: ', '');
          _joining = false;
        });
      }
    }
  }

  String _pairId(String a, String b) =>
      a.compareTo(b) < 0 ? '${a}_$b' : '${b}_$a';

  Future<void> _startFirestoreGroupSignaling(
    String callId,
    User currentUser,
  ) async {
    final myUid = currentUser.uid;
    final callDoc = FirebaseFirestore.instance.collection('calls').doc(callId);
    final peersRef = callDoc.collection('active_peers');
    final signalsRef = callDoc.collection('group_signals');

    _rtc.onSendOffer = (peerUid, sdp) {
      unawaited(
        signalsRef
            .doc(_pairId(myUid, peerUid))
            .set({
              'fromUid': myUid,
              'toUid': peerUid,
              'offer': sdp,
              'updatedAt': FieldValue.serverTimestamp(),
            }, SetOptions(merge: true))
            .catchError((_) {}),
      );
    };
    _rtc.onSendAnswer = (peerUid, sdp) {
      unawaited(
        signalsRef
            .doc(_pairId(myUid, peerUid))
            .set({
              'answer': sdp,
              'updatedAt': FieldValue.serverTimestamp(),
            }, SetOptions(merge: true))
            .catchError((_) {}),
      );
    };
    _rtc.onSendIce = (peerUid, candidate) {
      unawaited(
        signalsRef
            .doc(_pairId(myUid, peerUid))
            .collection('candidates')
            .add({'senderUid': myUid, ...candidate})
            .then<void>((_) {})
            .catchError((_) {}),
      );
    };

    await peersRef.doc(myUid).set({
      'uid': myUid,
      'name': currentUser.displayName ?? 'You',
      'isVideo': _isVideo,
      'joinedAt': FieldValue.serverTimestamp(),
    });

    _fsSubs.add(
      peersRef.snapshots().listen((snap) {
        if (_ending || !mounted) return;
        for (final d in snap.docs) {
          final n = d.data()["name"];
          if (n is String && n.trim().isNotEmpty) _peerNames[d.id] = n.trim();
        }
        final activeUids = snap.docs
            .map((d) => d.id)
            .where((id) => id.isNotEmpty && id != myUid)
            .toSet();

        for (final existing in _participants.toList()) {
          if (!activeUids.contains(existing)) {
            _peerLeft(existing);
            unawaited(_fsPairSubs.remove('sig_$existing')?.cancel());
            unawaited(_fsPairSubs.remove('ice_$existing')?.cancel());
          }
        }

        for (final peerUid in activeUids) {
          if (!_participants.contains(peerUid)) {
            _peerJoined(peerUid);
          }
          final pairId = _pairId(myUid, peerUid);
          final pairDoc = signalsRef.doc(pairId);

          _fsPairSubs.putIfAbsent('sig_$peerUid', () {
            return pairDoc.snapshots().listen((pairSnap) {
              if (_ending || !mounted) return;
              final data = pairSnap.data();
              if (data == null) return;
              if (myUid.compareTo(peerUid) < 0) {
                if (data['answer'] is Map) {
                  final sdp = (data['answer'] as Map)['sdp']?.toString() ?? '';
                  if (sdp.isNotEmpty && sdp != _fsHandledAnswerSdp[peerUid]) {
                    // Compare SDP (not a bool flag) so an ICE-restart
                    // renegotiation is also handled.
                    _fsHandledAnswerSdp[peerUid] = sdp;
                    _fsAnsweredPeers.add(peerUid);
                    _answerReceived(
                      peerUid,
                      Map<String, dynamic>.from(data['answer'] as Map),
                    );
                  }
                }
              } else {
                if (data['offer'] is Map) {
                  final sdp = (data['offer'] as Map)['sdp']?.toString() ?? '';
                  if (sdp.isNotEmpty && sdp != _fsHandledOfferSdp[peerUid]) {
                    _fsHandledOfferSdp[peerUid] = sdp;
                    _fsOfferHandled.add(peerUid);
                    _offerReceived(
                      peerUid,
                      Map<String, dynamic>.from(data['offer'] as Map),
                    );
                  }
                }
              }
            });
          });

          _fsPairSubs.putIfAbsent('ice_$peerUid', () {
            return pairDoc.collection('candidates').snapshots().listen((
              iceSnap,
            ) {
              for (final change in iceSnap.docChanges) {
                if (change.type == DocumentChangeType.added) {
                  final d = change.doc.data();
                  if (d != null && d['senderUid'] != myUid) {
                    _iceReceived(peerUid, d);
                  }
                }
              }
            });
          });

          if (myUid.compareTo(peerUid) < 0 &&
              !_fsOfferedPeers.contains(peerUid)) {
            _fsOfferedPeers.add(peerUid);
            unawaited(_connectToPeer(peerUid));
          }
        }
      }),
    );
  }

  Future<void> _connectToPeer(String uid) async {
    if (!_participants.contains(uid)) _peerJoined(uid);
    try {
      await _rtc.connectToPeer(
        roomId: widget.roomId,
        uid: uid,
        signaling: _signal,
      );
    } catch (error) {
      _peerError(uid, error);
    }
  }

  void _peerJoined(String uid) {
    if (!mounted ||
        uid.isEmpty ||
        uid == FirebaseAuth.instance.currentUser?.uid) {
      return;
    }
    setState(() {
      if (!_participants.contains(uid)) _participants.add(uid);
    });
  }

  void _peerLeft(String uid) {
    if (mounted) {
      setState(() => _participants.remove(uid));
    }
    unawaited(_rtc.removePeer(uid));
  }

  void _offerReceived(String uid, Map<String, dynamic> sdp) {
    _peerJoined(uid);
    unawaited(
      _rtc
          .acceptOffer(
            roomId: widget.roomId,
            uid: uid,
            sdp: sdp,
            signaling: _signal,
          )
          .catchError((Object error) => _peerError(uid, error)),
    );
  }

  void _answerReceived(String uid, Map<String, dynamic> sdp) {
    unawaited(
      _rtc
          .acceptAnswer(
            uid: uid,
            sdp: sdp,
            roomId: widget.roomId,
            signaling: _signal,
          )
          .catchError((Object error) => _peerError(uid, error)),
    );
  }

  void _iceReceived(String uid, Map<String, dynamic> candidate) {
    unawaited(
      _rtc
          .addRemoteCandidate(
            roomId: widget.roomId,
            uid: uid,
            candidateData: candidate,
            signaling: _signal,
          )
          .catchError((Object error) => _peerError(uid, error)),
    );
  }

  void _peerError(String uid, Object error) {
    if (!mounted || _ending) return;
    _retryPeer(uid);
  }

  /// Rebuilds a failed mesh connection once every 10s per peer instead of
  /// leaving a permanently black tile ("connection failed" snackbars did not
  /// recover anything before).
  void _retryPeer(String uid) {
    if (!mounted || _ending || uid.isEmpty) return;
    final lastTry = _peerRetryAt[uid];
    final now = DateTime.now();
    if (lastTry != null && now.difference(lastTry) < const Duration(seconds: 10)) {
      return;
    }
    _peerRetryAt[uid] = now;
    unawaited(
      _rtc.resetPeer(uid).then((_) async {
        if (_ending || !mounted) return;
        // Allow the Firestore peers-list loop to re-offer for this peer.
        _fsOfferedPeers.remove(uid);
        _fsAnsweredPeers.remove(uid);
        _fsHandledOfferSdp.remove(uid);
        _fsHandledAnswerSdp.remove(uid);
        // Deterministic offerer (lower uid) drives the retry to avoid
        // simultaneous offer glare; the other side waits for the new offer.
        if (myUidLessThan(uid)) {
          await _connectToPeer(uid);
        }
      }).catchError((_) {}),
    );
  }

  bool myUidLessThan(String peerUid) {
    final myUid = FirebaseAuth.instance.currentUser?.uid;
    if (myUid == null || myUid.isEmpty) return false;
    return myUid.compareTo(peerUid) < 0;
  }

  /// Reconnects the socket and re-joins the room after a signaling drop.
  Future<void> _rejoinSignaling() async {
    if (_ending || _signalingReconnecting) return;
    _signalingReconnecting = true;
    try {
      for (var attempt = 0; attempt < 3 && !_ending; attempt++) {
        await Future<void>.delayed(Duration(seconds: 2 * (attempt + 1)));
        if (_ending) return;
        try {
          await _signal.connect().timeout(const Duration(seconds: 8));
        } catch (_) {
          continue;
        }
        if (_signal.socket?.connected != true) continue;
        try {
          final result = await _signal.joinGroup(widget.roomId);
          final error = result['error'];
          if (error == null) {
            final peerUids = List<String>.from(result['peerUids'] ?? []);
            for (final uid in peerUids) {
              if (!_participants.contains(uid)) _peerJoined(uid);
              if (_rtc.participantUids.contains(uid)) continue;
              unawaited(_connectToPeer(uid));
            }
            return;
          }
        } catch (_) {
          // Room may have been cleaned up; retry loop handles it.
        }
      }
    } finally {
      _signalingReconnecting = false;
    }
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  String get _duration =>
      '${(_seconds ~/ 60).toString().padLeft(2, '0')}:${(_seconds % 60).toString().padLeft(2, '0')}';

  Future<void> _cleanupFirestoreGroupSignaling() async {
    for (final sub in _fsSubs) {
      await sub.cancel();
    }
    _fsSubs.clear();
    for (final sub in _fsPairSubs.values) {
      await sub.cancel();
    }
    _fsPairSubs.clear();
    final callId = _callId;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (_usingFirestoreSignaling && callId != null && uid != null) {
      unawaited(
        FirebaseFirestore.instance
            .collection('calls')
            .doc(callId)
            .collection('active_peers')
            .doc(uid)
            .delete()
            .catchError((_) {}),
      );
    }
  }

  Future<void> _endCall() async {
    if (_ending) return;
    _ending = true;
    _timer?.cancel();
    await _cleanupFirestoreGroupSignaling();
    _signal
      ..onDisconnected = null
      ..leaveGroup(widget.roomId)
      ..clearGroupCallHandlers();
    if (_callId != null) {
      try {
        await ref
            .read(callRepositoryProvider)
            .endCall(_callId!, durationSeconds: _seconds);
      } catch (_) {}
    }
    await _rtc.dispose();
    if (mounted) context.pop();
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (!_ending) {
      unawaited(_cleanupFirestoreGroupSignaling());
      _signal
        ..onDisconnected = null
        ..leaveGroup(widget.roomId)
        ..clearGroupCallHandlers();
      final callId = _callId;
      if (callId != null) {
        unawaited(
          ref
              .read(callRepositoryProvider)
              .endCall(callId, durationSeconds: _seconds)
              .catchError((_) {}),
        );
      }
    }
    unawaited(_rtc.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = _participants.length + 1;
    return Scaffold(
      backgroundColor: context.palette.background,
      body: SafeArea(
        child: _error != null
            ? _errorView()
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                    child: Row(
                      children: [
                        IconButton(
                          onPressed: _endCall,
                          icon: Icon(
                            Icons.keyboard_arrow_down_rounded,
                            color: context.palette.onMedia,
                            size: 28,
                          ),
                        ),
                        Expanded(
                          child: Column(
                            children: [
                              Text(
                                _groupName,
                                style: TextStyle(
                                  color: context.palette.onMedia,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _joining
                                    ? 'Connecting to group…'
                                    : '$count participants · $_duration',
                                style: TextStyle(
                                  color: context.palette.textMuted,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: _callModel == null
                              ? null
                              : () => context.push(
                                  '/calls/participants',
                                  extra: _callModel,
                                ),
                          icon: Icon(
                            Icons.people_outline_rounded,
                            color: context.palette.onMedia,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_joining) const LinearProgressIndicator(minHeight: 2),
                  Expanded(
                    child: _participants.isEmpty && !_joining
                        ? _waitingForPeople()
                        : GridView.builder(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 2,
                                  mainAxisSpacing: 10,
                                  crossAxisSpacing: 10,
                                  childAspectRatio: 0.82,
                                ),
                            itemCount: count,
                            itemBuilder: (context, index) {
                              if (index == 0) {
                                return _tile(
                                  uid: 'local',
                                  name:
                                      FirebaseAuth
                                          .instance
                                          .currentUser
                                          ?.displayName ??
                                      'You',
                                  renderer: _rtc.localRenderer,
                                  cameraOff: !_isVideo || !_cameraOn,
                                  muted: _muted,
                                  host: true,
                                );
                              }
                              final uid = _participants[index - 1];
                              return _tile(
                                uid: uid,
                                name: _peerNames[uid] ?? 'Group member',
                                renderer: _rtc.remoteRenderers[uid],
                                cameraOff: !_isVideo,
                              );
                            },
                          ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    child: Row(
                      children: [
                        _typeChip(
                          'Group Voice Call',
                          !_isVideo,
                          Icons.mic_rounded,
                        ),
                        const SizedBox(width: 10),
                        _typeChip(
                          'Group Video Call',
                          _isVideo,
                          Icons.videocam_rounded,
                        ),
                      ],
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 8,
                    ),
                    decoration: BoxDecoration(
                      color: context.palette.card,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _control(
                          _muted ? Icons.mic_off_rounded : Icons.mic_rounded,
                          'Mute',
                          active: _muted,
                          onTap: _joining
                              ? null
                              : () {
                                  _rtc.toggleMicrophone();
                                  setState(() => _muted = !_muted);
                                },
                        ),
                        if (_isVideo)
                          _control(
                            _cameraOn
                                ? Icons.videocam_rounded
                                : Icons.videocam_off_rounded,
                            'Camera',
                            active: !_cameraOn,
                            onTap: _joining
                                ? null
                                : () {
                                    _rtc.toggleCamera();
                                    setState(() => _cameraOn = !_cameraOn);
                                  },
                          ),
                        if (_isVideo)
                          _control(
                            Icons.flip_camera_ios_rounded,
                            'Flip',
                            onTap: _joining
                                ? null
                                : () => unawaited(_switchCamera()),
                          ),
                        _control(
                          _speaker
                              ? Icons.volume_up_rounded
                              : Icons.hearing_rounded,
                          'Speaker',
                          active: _speaker,
                          onTap: () {
                            _rtc.toggleSpeaker(!_speaker);
                            setState(() => _speaker = !_speaker);
                          },
                        ),
                        _control(
                          Icons.person_add_alt_rounded,
                          'Add',
                          onTap: () => context.push(
                            '/calls/invite',
                            extra: {'roomId': widget.roomId},
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: GestureDetector(
                      onTap: _endCall,
                      child: Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: context.palette.negative,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.call_end_rounded,
                          color: context.palette.onMedia,
                          size: 30,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _errorView() => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.groups_rounded, color: context.palette.brand, size: 48),
          const SizedBox(height: 14),
          Text(
            'Could not join the group call',
            style: TextStyle(
              color: context.palette.onMedia,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _error!,
            textAlign: TextAlign.center,
            style: TextStyle(color: context.palette.textMuted),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: () => context.pop(),
            icon: const Icon(Icons.arrow_back_rounded),
            label: const Text('Back to group'),
          ),
        ],
      ),
    ),
  );

  Widget _waitingForPeople() => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.people_alt_outlined,
            color: context.palette.brand,
            size: 48,
          ),
          const SizedBox(height: 12),
          Text(
            'Waiting for others to join',
            style: TextStyle(
              color: context.palette.onMedia,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Invite a group member to start talking.',
            style: TextStyle(color: context.palette.textMuted, fontSize: 12),
          ),
        ],
      ),
    ),
  );

  Widget _typeChip(String label, bool selected, IconData icon) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: BoxDecoration(
        color: selected ? context.palette.brand : context.palette.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: selected ? context.palette.brand : context.palette.border,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            color: selected
                ? context.palette.onMedia
                : context.palette.textMuted,
            size: 17,
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: selected
                  ? context.palette.onMedia
                  : context.palette.textMuted,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _control(
    IconData icon,
    String label, {
    bool active = false,
    VoidCallback? onTap,
  }) => GestureDetector(
    onTap: onTap,
    child: Column(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: active ? context.palette.brand : context.palette.border,
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            color: active
                ? context.palette.onMedia
                : context.palette.textSecondary,
            size: 21,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          label,
          style: TextStyle(color: context.palette.textMuted, fontSize: 9),
        ),
      ],
    ),
  );

  Widget _tile({
    required String uid,
    required String name,
    RTCVideoRenderer? renderer,
    bool host = false,
    bool muted = false,
    bool cameraOff = false,
  }) {
    final showVideo = _isVideo && !cameraOff && renderer?.srcObject != null;
    return Container(
      decoration: BoxDecoration(
        color: context.palette.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.palette.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (showVideo)
            host
                ? applyCallPreviewEffect(
                    RTCVideoView(
                      renderer!,
                      mirror: _cameraFront,
                      objectFit: _groupGridCamera == 'fit'
                          ? RTCVideoViewObjectFit.RTCVideoViewObjectFitContain
                          : RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                    ),
                    _backgroundEffect,
                  )
                : RTCVideoView(
                    renderer!,
                    objectFit: _groupGridCamera == 'fit'
                        ? RTCVideoViewObjectFit.RTCVideoViewObjectFitContain
                        : RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                  )
          else
            ColoredBox(
              color: context.palette.elevated,
              child: Center(
                child: CircleAvatar(
                  radius: 36,
                  backgroundColor: context.palette.brand.withValues(alpha: 0.3),
                  child: Text(
                    name.isEmpty ? '?' : name.substring(0, 1).toUpperCase(),
                    style: TextStyle(
                      color: context.palette.onMedia,
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          Positioned(
            left: 8,
            right: 8,
            bottom: 8,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.palette.onMedia,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
                if (muted)
                  Icon(
                    Icons.mic_off_rounded,
                    color: context.palette.onMedia,
                    size: 16,
                  ),
                if (host)
                  Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: Icon(
                      Icons.person_pin_circle_rounded,
                      color: context.palette.onMedia,
                      size: 16,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _switchCamera() async {
    try {
      await _rtc.switchCamera();
      if (mounted) setState(() => _cameraFront = !_cameraFront);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not switch cameras.')),
        );
      }
    }
  }
}
