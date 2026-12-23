import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:postgram/core/config/app_constants.dart';
import 'package:postgram/features/voice_calling/services/signaling_client.dart';

/// Live streaming with WebRTC: tries the Socket.IO relay first and
/// automatically falls back to Firebase Firestore WebRTC signaling when no
/// standalone signaling server is reachable.
class LiveWebRTCService {
  LiveWebRTCService._();
  static final instance = LiveWebRTCService._();

  static const _viewerKey = '__viewer__';

  final _signal = SignalingClient.instance;
  final localRenderer = RTCVideoRenderer();
  final remoteRenderer = RTCVideoRenderer();

  MediaStream? _localStream;
  String? _streamId;
  bool _isHost = false;
  bool _closed = true;
  bool _renderersInitialized = false;
  bool _usingFirestoreSignaling = false;
  Future<void> _sessionOperations = Future<void>.value();
  Timer? _hostHeartbeatTimer;
  bool _isFrontCamera = true;

  /// Host side: one peer per viewer uid plus that viewer's socket id.
  final Map<String, RTCPeerConnection> _viewerPeers = {};
  final Map<String, String> _viewerSockets = {};
  final Set<String> _viewerRemoteSet = {};

  /// Firestore signaling subscriptions
  final List<StreamSubscription<dynamic>> _fsSubs = [];
  final Map<String, StreamSubscription<dynamic>> _fsPeerSubs = {};
  final Set<String> _fsOfferedViewers = {};
  final Set<String> _fsAnsweredViewers = {};
  final Map<String, String> _fsViewerSessions = {};
  String? _fsViewerOfferAcceptedSessionId;
  String? _activeViewerSessionId;

  /// Viewer side: the single peer connected to the host.
  RTCPeerConnection? _hostPeer;
  bool _hostRemoteSet = false;

  /// Viewer side media gating: a remote track has been negotiated AND the peer
  /// connection actually carries media. `remoteReady` is only emitted once both
  /// are true, so the viewer never shows a blank frame as "connected".
  bool _remoteTrackArrived = false;
  bool _peerConnected = false;

  /// ICE that arrived before its peer existed or before the remote description
  /// was applied.
  final Map<String, List<Map<String, dynamic>>> _pendingIce = {};

  final _viewerCountController = StreamController<int>.broadcast();
  final _remoteReadyController = StreamController<void>.broadcast();
  final _endedController = StreamController<String>.broadcast();
  final _errorController = StreamController<String>.broadcast();

  Stream<int> get viewerCount => _viewerCountController.stream;
  Stream<void> get remoteReady => _remoteReadyController.stream;
  Stream<String> get ended => _endedController.stream;
  Stream<String> get errors => _errorController.stream;

  int viewers = 0;
  bool get isHost => _isHost;
  String? get streamId => _streamId;
  bool get isFrontCamera => _isFrontCamera;
  bool get hasLocalVideo => _localStream?.getVideoTracks().isNotEmpty ?? false;
  bool _micMuted = false;
  bool get isMicMuted => _micMuted;

  bool toggleMic() {
    _micMuted = !_micMuted;
    final tracks = _localStream?.getAudioTracks() ?? const <MediaStreamTrack>[];
    for (final track in tracks) {
      track.enabled = !_micMuted;
    }
    return _micMuted;
  }

  Future<bool> switchCamera() async {
    final stream = _localStream;
    final tracks = stream?.getVideoTracks() ?? const <MediaStreamTrack>[];
    if (stream == null || tracks.isEmpty) return false;
    final switched = await Helper.switchCamera(tracks.first);
    // Re-bind the preview so the texture picks up the new camera's rotation
    // and orientation instead of keeping the previous camera's transform.
    if (localRenderer.srcObject == stream) {
      localRenderer.srcObject = null;
      localRenderer.srcObject = stream;
    }
    if (switched) _isFrontCamera = !_isFrontCamera;
    return switched;
  }

  void _startHostHeartbeat(String streamId) {
    _hostHeartbeatTimer?.cancel();
    Future<void> beat() async {
      try {
        await FirebaseFirestore.instance
            .collection('live_streams')
            .doc(streamId)
            .update({'heartbeatAt': DateTime.now().toIso8601String()});
      } catch (_) {}
    }

    unawaited(beat());
    _hostHeartbeatTimer = Timer.periodic(
      const Duration(seconds: 25),
      (_) => unawaited(beat()),
    );
  }

  Future<bool> _tryConnectSocket() async {
    try {
      await _signal.connect().timeout(const Duration(seconds: 3));
      return _signal.socket?.connected == true;
    } catch (_) {
      return false;
    }
  }

  /// Older screens can still be disposing when a viewer opens the room again.
  /// Serialize teardown and setup so that a late dispose cannot close the new
  /// peer connection or clear its renderer.
  Future<void> _serializeSessionOperation(Future<void> Function() operation) {
    final result = _sessionOperations.then((_) => operation());
    _sessionOperations = result.catchError((Object _) {});
    return result;
  }

  /// Camera/mic capture plus registering this device as the live host.
  Future<void> startBroadcast({
    required String streamId,
    required String title,
    required bool withCamera,
    required bool isFrontCamera,
  }) => _serializeSessionOperation(() async {
    await _teardownSession();
    final socketReady = await _tryConnectSocket();
    _usingFirestoreSignaling = !socketReady;

    MediaStream? media;
    final facingMode = isFrontCamera ? 'user' : 'environment';
    // Mobile cameras are often still releasing the preview stream when the
    // broadcast starts, so a single getUserMedia call can fail even with
    // permission granted. Retry with a delay and progressively looser video
    // constraints. A camera live never silently degrades to audio-only.
    final attempts = <Map<String, dynamic>>[
      {
        'audio': true,
        'video': withCamera
            ? {
                'facingMode': facingMode,
                'width': {'ideal': 1280},
                'height': {'ideal': 720},
                'frameRate': {'ideal': 30},
              }
            : false,
      },
      if (withCamera)
        {
          'audio': true,
          'video': {'facingMode': facingMode},
        },
      if (withCamera)
        {
          'audio': true,
          'video': true,
        },
    ];
    Object? lastError;
    for (var i = 0; i < attempts.length; i++) {
      try {
        media = await navigator.mediaDevices.getUserMedia(attempts[i]);
        break;
      } catch (error) {
        lastError = error;
        if (i < attempts.length - 1) {
          await Future<void>.delayed(Duration(milliseconds: 350 * (i + 1)));
        }
      }
    }
    if (media == null) {
      throw StateError(
        withCamera
            ? 'Could not open the ${isFrontCamera ? 'front' : 'back'} camera: $lastError'
            : 'Could not open the microphone: $lastError',
      );
    }
    if (withCamera && media.getVideoTracks().isEmpty) {
      for (final track in media.getTracks()) {
        track.stop();
      }
      await media.dispose();
      throw StateError(
        'The camera returned no video track. Close other apps using the camera and retry.',
      );
    }

    _localStream = media;
    await _ensureRenderers();
    localRenderer.srcObject = media;
    _isHost = true;
    _closed = false;
    _streamId = streamId;
    _isFrontCamera = isFrontCamera;
    _startHostHeartbeat(streamId);

    if (_usingFirestoreSignaling) {
      _startFirestoreHostSignaling(streamId);
    } else {
      _registerHostHandlers();
      _signal.hostLiveP2P(streamId, title);
    }
  });

  /// Joining another user's stream as a viewer.
  Future<void> watch(String streamId) => _serializeSessionOperation(() async {
    await _ensureRenderers();
    await _teardownSession();
    final socketReady = await _tryConnectSocket();
    _usingFirestoreSignaling = !socketReady;

    remoteRenderer.srcObject = null;
    _remoteTrackArrived = false;
    _peerConnected = false;
    _isHost = false;
    _closed = false;
    _streamId = streamId;

    if (_usingFirestoreSignaling) {
      await _startFirestoreViewerSignaling(streamId);
    } else {
      _registerViewerHandlers();
      _signal.watchLiveP2P(streamId);
    }
  });

  // ── Firestore WebRTC Signaling Fallback ─────────────────────────────────

  CollectionReference<Map<String, dynamic>> _rtcPeersRef(String streamId) =>
      FirebaseFirestore.instance
          .collection('live_streams')
          .doc(streamId)
          .collection('rtc_peers');

  void _startFirestoreHostSignaling(String streamId) {
    _fsSubs.add(
      _rtcPeersRef(streamId).snapshots().listen((snap) {
        if (_closed || !_isHost || _streamId != streamId) return;
        viewers = snap.docs.length;
        _viewerCountController.add(viewers);

        final activeIds = snap.docs.map((d) => d.id).toSet();
        for (final existing in _viewerPeers.keys.toList()) {
          if (!activeIds.contains(existing)) {
            unawaited(_closeViewerPeer(existing));
          }
        }

        for (final doc in snap.docs) {
          final viewerUid = doc.id;
          final sessionId = doc.data()['sessionId']?.toString() ?? 'legacy';
          if (_fsViewerSessions[viewerUid] != sessionId) {
            _fsViewerSessions[viewerUid] = sessionId;
            _fsOfferedViewers.add(viewerUid);
            unawaited(_offerToViewerFirestore(streamId, viewerUid, sessionId));
          }
        }
      }, onError: (Object _) {}),
    );
  }

  Future<void> _offerToViewerFirestore(
    String streamId,
    String viewerUid,
    String sessionId,
  ) async {
    final stream = _localStream;
    if (stream == null || _closed || !_isHost) return;
    await _closeViewerPeer(viewerUid, preserveSession: true);
    _fsViewerSessions[viewerUid] = sessionId;
    _fsOfferedViewers.add(viewerUid);
    final peerDoc = _rtcPeersRef(streamId).doc(viewerUid);

    final pc = await _newPeer((candidate) {
      if (_closed ||
          candidate.candidate == null ||
          candidate.candidate!.isEmpty) {
        return;
      }
      unawaited(
        peerDoc.collection('hostCandidates').add({
          ...candidate.toMap(),
          'sessionId': sessionId,
        }),
      );
    });
    _viewerPeers[viewerUid] = pc;

    for (final track in stream.getTracks()) {
      try {
        await pc.addTrack(track, stream);
      } catch (_) {}
    }

    try {
      final offer = await pc.createOffer({
        'offerToReceiveAudio': 0,
        'offerToReceiveVideo': 0,
      });
      await pc.setLocalDescription(offer);
      if (_closed) return;
      await peerDoc.set({
        'offer': {'sdp': offer.sdp, 'type': offer.type},
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      _fsPeerSubs['ans_$viewerUid'] = peerDoc.snapshots().listen((snap) async {
        final data = snap.data();
        final ans = data?['answer'];
        if (ans is Map &&
            data?['sessionId']?.toString() == sessionId &&
            !_fsAnsweredViewers.contains(viewerUid)) {
          _fsAnsweredViewers.add(viewerUid);
          try {
            await pc.setRemoteDescription(
              RTCSessionDescription(
                ans['sdp'] as String,
                ans['type'] as String,
              ),
            );
            _viewerRemoteSet.add(viewerUid);
            await _drainIce(viewerUid);
          } catch (_) {}
        }
      }, onError: (Object _) {});

      _fsPeerSubs['ice_$viewerUid'] = peerDoc
          .collection('viewerCandidates')
          .snapshots()
          .listen((snap) {
            for (final change in snap.docChanges) {
              if (change.type == DocumentChangeType.added) {
                final d = change.doc.data();
                if (d != null && d['sessionId']?.toString() == sessionId) {
                  unawaited(_queueOrAddIce(viewerUid, d));
                }
              }
            }
          }, onError: (Object _) {});
    } catch (_) {
      await _closeViewerPeer(viewerUid);
    }
  }

  Future<void> _startFirestoreViewerSignaling(String streamId) async {
    final viewerUid = FirebaseAuth.instance.currentUser?.uid;
    if (viewerUid == null || viewerUid.isEmpty) return;

    final streamDoc = FirebaseFirestore.instance
        .collection('live_streams')
        .doc(streamId);
    _fsSubs.add(
      streamDoc.snapshots().listen(
        (snap) {
          if (snap.data()?['status'] == 'ended') {
            _endedController.add(streamId);
          }
        },
        onError: (Object _) {
          // Denied or missing streams must not surface as unhandled errors.
          if (!_closed) {
            _errorController.add('Live video is unavailable right now.');
          }
        },
      ),
    );

    final peerDoc = _rtcPeersRef(streamId).doc(viewerUid);
    final sessionId = DateTime.now().microsecondsSinceEpoch.toString();
    _activeViewerSessionId = sessionId;
    try {
      // Bounded: this write starts the viewer session; if it hangs it would
      // block the serialized session queue and the viewer UI forever.
      await peerDoc
          .set({
            'viewerUid': viewerUid,
            'sessionId': sessionId,
            'status': 'waiting',
            'createdAt': FieldValue.serverTimestamp(),
          })
          .timeout(const Duration(seconds: 10));
    } catch (_) {
      if (!_closed) {
        _errorController.add('Live video is unavailable right now.');
      }
      return;
    }

    _fsSubs.add(
      peerDoc.snapshots().listen((snap) {
        if (_closed || _isHost || _streamId != streamId) return;
        final data = snap.data();
        final offer = data?['offer'];
        final offerSessionId = data?['sessionId']?.toString();
        if (offer is Map &&
            offerSessionId == _activeViewerSessionId &&
            _fsViewerOfferAcceptedSessionId != offerSessionId) {
          _fsViewerOfferAcceptedSessionId = offerSessionId;
          unawaited(
            _acceptHostOfferFirestore(
              streamId,
              viewerUid,
              offerSessionId!,
              Map<String, dynamic>.from(offer),
            ),
          );
        }
      }, onError: (Object _) {}),
    );
  }

  Future<void> _acceptHostOfferFirestore(
    String streamId,
    String viewerUid,
    String sessionId,
    Map<String, dynamic> sdp,
  ) async {
    if (_closed || _isHost) return;
    await _closeHostPeer();
    final peerDoc = _rtcPeersRef(streamId).doc(viewerUid);

    final pc = await _newPeer((candidate) {
      if (_closed ||
          candidate.candidate == null ||
          candidate.candidate!.isEmpty) {
        return;
      }
      unawaited(
        peerDoc.collection('viewerCandidates').add({
          ...candidate.toMap(),
          'sessionId': sessionId,
        }),
      );
    });
    _hostPeer = pc;
    _attachRemotePeerMedia(pc);
    _wireHostPeerState(pc);

    try {
      await pc.setRemoteDescription(
        RTCSessionDescription(sdp['sdp'] as String, sdp['type'] as String),
      );
      _hostRemoteSet = true;
      await _drainIce(_viewerKey);

      _fsSubs.add(
        peerDoc.collection('hostCandidates').snapshots().listen((snap) {
          for (final change in snap.docChanges) {
            if (change.type == DocumentChangeType.added) {
              final d = change.doc.data();
              if (d != null && d['sessionId']?.toString() == sessionId) {
                unawaited(_queueOrAddIce(_viewerKey, d));
              }
            }
          }
        }, onError: (Object _) {}),
      );

      final answer = await pc.createAnswer({
        'offerToReceiveAudio': 1,
        'offerToReceiveVideo': 1,
      });
      await pc.setLocalDescription(answer);
      if (_closed) return;
      await peerDoc.set({
        'answer': {'sdp': answer.sdp, 'type': answer.type},
        'sessionId': sessionId,
        'status': 'connected',
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {
      await _closeHostPeer();
    }
  }

  // ── Socket.IO WebRTC Signaling ──────────────────────────────────────────

  void _registerHostHandlers() {
    _signal.onLiveOfferReceived = null;
    _signal.onLiveNotFound = null;

    _signal.onLiveViewerJoined = (streamId, viewerUid, socketId, viewerCount) {
      if (streamId != _streamId || _closed || !_isHost) return;
      viewers = viewerCount;
      _viewerCountController.add(viewerCount);
      unawaited(_offerToViewer(viewerUid, socketId));
    };
    _signal.onLiveViewerLeft = (streamId, viewerUid, viewerCount) {
      if (streamId != _streamId || _closed || !_isHost) return;
      viewers = viewerCount;
      _viewerCountController.add(viewerCount);
      unawaited(_closeViewerPeer(viewerUid));
    };
    _signal.onLiveAnswerReceived = (streamId, viewerUid, sdp) async {
      if (streamId != _streamId || _closed) return;
      final pc = _viewerPeers[viewerUid];
      if (pc == null) return;
      try {
        await pc.setRemoteDescription(
          RTCSessionDescription(sdp['sdp'] as String, sdp['type'] as String),
        );
        _viewerRemoteSet.add(viewerUid);
        await _drainIce(viewerUid);
      } catch (_) {}
    };
    _signal.onLiveIceReceived = (streamId, viewerUid, candidate) {
      if (streamId != _streamId || _closed || viewerUid == null) return;
      unawaited(_queueOrAddIce(viewerUid, candidate));
    };
    _signal.onLiveHostFailed = (reason) {
      if (!_closed && _isHost) _errorController.add(reason);
    };
    _signal.onLiveStreamEnded = (streamId) {
      if (streamId == _streamId) _endedController.add(streamId);
    };
  }

  void _registerViewerHandlers() {
    _signal.onLiveViewerJoined = null;
    _signal.onLiveViewerLeft = null;
    _signal.onLiveAnswerReceived = null;
    _signal.onLiveHostFailed = null;

    _signal.onLiveOfferReceived = (streamId, sdp) {
      if (streamId != _streamId || _closed || _isHost) return;
      unawaited(_acceptHostOffer(sdp));
    };
    _signal.onLiveIceReceived = (streamId, viewerUid, candidate) {
      if (streamId != _streamId || _closed || viewerUid != null) return;
      unawaited(_queueOrAddIce(_viewerKey, candidate));
    };
    _signal.onLiveNotFound = (streamId) {
      if (streamId != _streamId) return;
      _errorController.add('This live stream is not broadcasting right now.');
    };
    _signal.onLiveStreamEnded = (streamId) {
      if (streamId == _streamId) _endedController.add(streamId);
    };
  }

  Future<void> _offerToViewer(String viewerUid, String viewerSocketId) async {
    final stream = _localStream;
    final streamId = _streamId;
    if (stream == null || streamId == null || _closed || !_isHost) return;
    await _closeViewerPeer(viewerUid);
    _viewerSockets[viewerUid] = viewerSocketId;
    final pc = await _newPeer((candidate) {
      if (_closed ||
          candidate.candidate == null ||
          candidate.candidate!.isEmpty) {
        return;
      }
      _signal.relayLiveIce(
        streamId: streamId,
        targetSocketId: _viewerSockets[viewerUid],
        candidate: candidate.toMap(),
      );
    });
    _viewerPeers[viewerUid] = pc;
    for (final track in stream.getTracks()) {
      try {
        await pc.addTrack(track, stream);
      } catch (_) {}
    }
    try {
      final offer = await pc.createOffer({
        'offerToReceiveAudio': 0,
        'offerToReceiveVideo': 0,
      });
      await pc.setLocalDescription(offer);
      if (_closed) return;
      _signal.relayLiveOffer(
        streamId: streamId,
        targetSocketId: viewerSocketId,
        sdp: {'sdp': offer.sdp, 'type': offer.type},
      );
    } catch (_) {
      await _closeViewerPeer(viewerUid);
    }
  }

  Future<void> _acceptHostOffer(Map<String, dynamic> sdp) async {
    final streamId = _streamId;
    if (streamId == null || _closed || _isHost) return;
    await _closeHostPeer();
    final pc = await _newPeer((candidate) {
      if (_closed ||
          candidate.candidate == null ||
          candidate.candidate!.isEmpty) {
        return;
      }
      _signal.relayLiveIce(streamId: streamId, candidate: candidate.toMap());
    });
    _hostPeer = pc;
    _attachRemotePeerMedia(pc);
    _wireHostPeerState(pc);
    try {
      await pc.setRemoteDescription(
        RTCSessionDescription(sdp['sdp'] as String, sdp['type'] as String),
      );
      _hostRemoteSet = true;
      await _drainIce(_viewerKey);
      final answer = await pc.createAnswer({
        'offerToReceiveAudio': 1,
        'offerToReceiveVideo': 1,
      });
      await pc.setLocalDescription(answer);
      if (_closed) return;
      _signal.relayLiveAnswer(
        streamId: streamId,
        sdp: {'sdp': answer.sdp, 'type': answer.type},
      );
    } catch (_) {
      await _closeHostPeer();
    }
  }

  Future<void> _queueOrAddIce(
    String key,
    Map<String, dynamic> candidate,
  ) async {
    final pc = key == _viewerKey ? _hostPeer : _viewerPeers[key];
    final ready = key == _viewerKey
        ? _hostRemoteSet
        : _viewerRemoteSet.contains(key);
    if (pc == null || !ready) {
      (_pendingIce[key] ??= <Map<String, dynamic>>[]).add(candidate);
      return;
    }
    try {
      await pc.addCandidate(
        RTCIceCandidate(
          candidate['candidate'] as String?,
          candidate['sdpMid'] as String?,
          (candidate['sdpMLineIndex'] as num?)?.toInt(),
        ),
      );
    } catch (_) {
      (_pendingIce[key] ??= <Map<String, dynamic>>[]).add(candidate);
    }
  }

  Future<void> _drainIce(String key) async {
    final queued = _pendingIce.remove(key);
    if (queued == null) return;
    for (final candidate in queued) {
      await _queueOrAddIce(key, candidate);
    }
  }

  Future<RTCPeerConnection> _newPeer(
    void Function(RTCIceCandidate) onLocalIce,
  ) async {
    final iceServers = AppConstants.defaultIceServers;
    final config = {
      'iceServers': iceServers,
      'sdpSemantics': 'unified-plan',
    };
    debugPrint(
      'Live WebRTC: creating peer with ${iceServers.length} ICE '
      'servers (STUN + TURN fallback for cellular NAT)',
    );
    final pc = await createPeerConnection(config);
    pc.onIceCandidate = onLocalIce;
    return pc;
  }

  Future<void> ensureRenderers() => _ensureRenderers();

  Future<void> _ensureRenderers() async {
    if (_renderersInitialized) return;
    await localRenderer.initialize();
    await remoteRenderer.initialize();
    _renderersInitialized = true;
  }

  void _attachRemotePeerMedia(RTCPeerConnection pc) {
    pc.onAddStream = (stream) {
      if (_closed) return;
      debugPrint('Live viewer: onAddStream received');
      remoteRenderer.srcObject = stream;
      _remoteTrackArrived = true;
      _maybeSignalRemoteReady();
    };
    pc.onTrack = (event) async {
      if (_closed) return;
      debugPrint(
        'Live viewer: onTrack kind=${event.track.kind} muted=${event.track.muted}',
      );
      if (event.streams.isNotEmpty) {
        remoteRenderer.srcObject = event.streams.first;
        _remoteTrackArrived = true;
        _maybeSignalRemoteReady();
        return;
      }
      var stream = remoteRenderer.srcObject;
      stream ??= await createLocalMediaStream('live_remote');
      await stream.addTrack(event.track);
      remoteRenderer.srcObject = stream;
      _remoteTrackArrived = true;
      _maybeSignalRemoteReady();
    };
  }

  /// Emits `remoteReady` only once a track is negotiated AND the peer is
  /// actually connected, so the viewer UI does not hide the loading state on a
  /// still-empty frame.
  void _maybeSignalRemoteReady() {
    if (_remoteTrackArrived && _peerConnected) {
      _remoteReadyController.add(null);
    }
  }

  /// Wires connection/ICE state for the viewer→host peer so that media is only
  /// marked ready when it truly flows, and failures surface as an error.
  void _wireHostPeerState(RTCPeerConnection pc) {
    pc.onConnectionState = (state) {
      if (_closed || _isHost) return;
      debugPrint('Live viewer connection state: $state');
      if (state == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
        _peerConnected = true;
        _maybeSignalRemoteReady();
      } else if (state ==
          RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
        _errorController.add(
          'Could not load the live video (connection failed). Tap Reconnect.',
        );
      }
    };
    pc.onIceConnectionState = (state) {
      if (_closed || _isHost) return;
      debugPrint('Live viewer ICE state: $state');
      if (state == RTCIceConnectionState.RTCIceConnectionStateFailed) {
        _errorController.add(
          'Could not load the live video (network blocked). Tap Reconnect.',
        );
      }
    };
  }

  Future<void> _closeViewerPeer(
    String viewerUid, {
    bool preserveSession = false,
  }) async {
    final pc = _viewerPeers.remove(viewerUid);
    _viewerSockets.remove(viewerUid);
    _viewerRemoteSet.remove(viewerUid);
    _pendingIce.remove(viewerUid);
    await _fsPeerSubs.remove('ans_$viewerUid')?.cancel();
    await _fsPeerSubs.remove('ice_$viewerUid')?.cancel();
    _fsOfferedViewers.remove(viewerUid);
    _fsAnsweredViewers.remove(viewerUid);
    if (!preserveSession) _fsViewerSessions.remove(viewerUid);
    if (pc != null) {
      try {
        // pc.close() can hang on some platforms; never let it block the
        // serialized session queue (would freeze every future watch()).
        await pc.close().timeout(const Duration(seconds: 5));
      } catch (_) {}
    }
  }

  Future<void> _closeHostPeer() async {
    final pc = _hostPeer;
    _hostPeer = null;
    _hostRemoteSet = false;
    _remoteTrackArrived = false;
    _peerConnected = false;
    _pendingIce.remove(_viewerKey);
    if (pc != null) {
      try {
        // See _closeViewerPeer: bounded so the session queue can never hang.
        await pc.close().timeout(const Duration(seconds: 5));
      } catch (_) {}
    }
  }

  Future<void> _closePeers() async {
    for (final uid in _viewerPeers.keys.toList()) {
      await _closeViewerPeer(uid);
    }
    _viewerSockets.clear();
    _viewerRemoteSet.clear();
    await _closeHostPeer();
    _pendingIce.clear();
  }

  void _disposeLocal() {
    final stream = _localStream;
    _localStream = null;
    if (stream == null) return;
    for (final track in stream.getTracks()) {
      track.stop();
    }
    stream.dispose();
  }

  /// Fully resets transports and handlers without touching the renderers.
  Future<void> _teardownSession() async {
    _hostHeartbeatTimer?.cancel();
    _hostHeartbeatTimer = null;
    final wasHost = _isHost;
    final id = _streamId;
    if (!_usingFirestoreSignaling) {
      if (wasHost && id != null) _signal.stopLive(id);
      if (!wasHost && id != null && !_closed) _signal.unwatchLiveP2P(id);
    } else if (!wasHost && id != null) {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null && uid.isNotEmpty) {
        try {
          // Bounded: a hanging Firestore delete would block the serialized
          // session queue and every later watch()/leaveStream() forever.
          await _rtcPeersRef(id)
              .doc(uid)
              .delete()
              .timeout(const Duration(seconds: 5));
        } catch (_) {
          // A new session uses a fresh offer and will surface any rules error.
        }
      }
    }
    _closed = true;
    for (final sub in _fsSubs) {
      await sub.cancel();
    }
    _fsSubs.clear();
    for (final sub in _fsPeerSubs.values) {
      await sub.cancel();
    }
    _fsPeerSubs.clear();
    _fsOfferedViewers.clear();
    _fsAnsweredViewers.clear();
    _fsViewerSessions.clear();
    _fsViewerOfferAcceptedSessionId = null;

    await _closePeers();
    _disposeLocal();
    localRenderer.srcObject = null;
    remoteRenderer.srcObject = null;
    viewers = 0;
    _micMuted = false;
    _streamId = null;
    _isHost = false;
    _usingFirestoreSignaling = false;
    _activeViewerSessionId = null;
    _signal.clearLiveHandlers();
  }

  Future<void> endBroadcast() => _serializeSessionOperation(_teardownSession);

  Future<void> leaveStream({String? streamId}) =>
      _serializeSessionOperation(() async {
        // Ignore stale dispose calls from a previous PageView page after
        // switching to a newer stream.
        if (streamId != null && _streamId != streamId) return;
        await _teardownSession();
      });

  Future<void> dispose() => _serializeSessionOperation(() async {
    await _teardownSession();
    if (_renderersInitialized) {
      await localRenderer.dispose();
      await remoteRenderer.dispose();
      _renderersInitialized = false;
    }
  });
}
