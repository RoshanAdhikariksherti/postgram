import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:postgram/features/voice_calling/services/signaling_client.dart';
import 'package:postgram/features/voice_calling/services/turn_credentials_service.dart';

/// Cross-platform peer mesh for group calls. The signaling server only relays
/// authenticated SDP/ICE messages; each participant sends media directly to
/// the other participants through flutter_webrtc.
class GroupWebRTCService {
  final Map<String, RTCPeerConnection> _peerConnections = {};
  final Map<String, RTCVideoRenderer> remoteRenderers = {};
  final Map<String, List<RTCIceCandidate>> _pendingCandidates = {};
  final Map<String, Future<RTCPeerConnection>> _peerTasks = {};
  final Set<String> _remoteDescriptionsSet = {};

  final RTCVideoRenderer localRenderer = RTCVideoRenderer();
  MediaStream? _localStream;
  String cameraSelection = 'front';
  String? _cameraDeviceId;
  bool _initialized = false;
  bool _disposed = false;
  void Function()? onRemoteStreamsChanged;
  void Function(String uid, Object error)? onPeerError;
  void Function(String uid, Map<String, dynamic> sdp)? onSendOffer;
  void Function(String uid, Map<String, dynamic> sdp)? onSendAnswer;
  void Function(String uid, Map<String, dynamic> candidate)? onSendIce;

  Set<String> get participantUids => _peerConnections.keys.toSet();

  Future<void> initializeRenderers() async {
    if (_initialized) return;
    await localRenderer.initialize();
    _initialized = true;
  }

  Future<void> createLocalStream({
    required bool isVideo,
    bool noiseCancellation = true,
    bool echoCancellation = true,
    String videoQuality = 'standard',
    String cameraSelection = 'front',
  }) async {
    await initializeRenderers();
    this.cameraSelection = cameraSelection;
    final (width, height, frameRate) = switch (videoQuality) {
      'low' => (480, 360, 20),
      'high' => (1280, 720, 30),
      _ => (640, 480, 24),
    };
    final mediaConstraints = <String, dynamic>{
      'audio': {
        'echoCancellation': echoCancellation,
        'noiseSuppression': noiseCancellation,
        'autoGainControl': true,
      },
      'video': isVideo
          ? {
              'width': {'ideal': width},
              'height': {'ideal': height},
              'frameRate': {'ideal': frameRate},
              'facingMode': cameraSelection == 'back' ? 'environment' : 'user',
            }
          : false,
    };
    try {
      _localStream =
          await navigator.mediaDevices.getUserMedia(mediaConstraints);
    } catch (_) {
      if (isVideo) {
        _localStream = await navigator.mediaDevices.getUserMedia({
          'audio': mediaConstraints['audio'],
          'video': false,
        });
      } else {
        rethrow;
      }
    }
    localRenderer.srcObject = _localStream;
    if (kIsWeb && _localStream!.getVideoTracks().isNotEmpty) {
      _cameraDeviceId = _localStream!
          .getVideoTracks()
          .first
          .getSettings()['deviceId']
          ?.toString();
    }
  }

  Future<void> connectToPeer({
    required String roomId,
    required String uid,
    required SignalingClient signaling,
  }) async {
    if (uid.isEmpty || _disposed) return;
    final connection = await _ensurePeer(uid, roomId, signaling);
    final offer = await connection.createOffer();
    await connection.setLocalDescription(offer);
    final sdpMap = {'sdp': offer.sdp, 'type': offer.type};
    if (onSendOffer != null) {
      onSendOffer!(uid, sdpMap);
    } else {
      signaling.sendGroupOffer(
        roomId: roomId,
        targetUid: uid,
        sdp: sdpMap,
      );
    }
  }

  Future<void> acceptOffer({
    required String roomId,
    required String uid,
    required Map<String, dynamic> sdp,
    required SignalingClient signaling,
  }) async {
    try {
      final connection = await _ensurePeer(uid, roomId, signaling);
      await connection.setRemoteDescription(
        RTCSessionDescription(sdp['sdp']?.toString(), sdp['type']?.toString()),
      );
      _remoteDescriptionsSet.add(uid);
      await _flushCandidates(uid, connection);
      final answer = await connection.createAnswer();
      await connection.setLocalDescription(answer);
      final ansMap = {'sdp': answer.sdp, 'type': answer.type};
      if (onSendAnswer != null) {
        onSendAnswer!(uid, ansMap);
      } else {
        signaling.sendGroupAnswer(
          roomId: roomId,
          targetUid: uid,
          sdp: ansMap,
        );
      }
    } catch (error) {
      onPeerError?.call(uid, error);
      rethrow;
    }
  }

  Future<void> acceptAnswer({
    required String uid,
    required Map<String, dynamic> sdp,
    required String roomId,
    required SignalingClient signaling,
  }) async {
    try {
      final connection = await _ensurePeer(uid, roomId, signaling);
      await connection.setRemoteDescription(
        RTCSessionDescription(sdp['sdp']?.toString(), sdp['type']?.toString()),
      );
      _remoteDescriptionsSet.add(uid);
      await _flushCandidates(uid, connection);
    } catch (error) {
      onPeerError?.call(uid, error);
      rethrow;
    }
  }

  Future<void> addRemoteCandidate({
    required String roomId,
    required String uid,
    required Map<String, dynamic> candidateData,
    required SignalingClient signaling,
  }) async {
    final candidateText = candidateData['candidate']?.toString();
    if (candidateText == null || candidateText.isEmpty || _disposed) return;
    final candidate = RTCIceCandidate(
      candidateText,
      candidateData['sdpMid']?.toString(),
      (candidateData['sdpMLineIndex'] as num?)?.toInt(),
    );
    final connection = _peerConnections[uid];
    if (connection == null || !_remoteDescriptionsSet.contains(uid)) {
      _pendingCandidates.putIfAbsent(uid, () => []).add(candidate);
      return;
    }
    await connection.addCandidate(candidate);
  }

  Future<void> _flushCandidates(
      String uid, RTCPeerConnection connection) async {
    final candidates = _pendingCandidates.remove(uid) ?? [];
    for (final candidate in candidates) {
      await connection.addCandidate(candidate);
    }
  }

  Future<RTCPeerConnection> _ensurePeer(
      String uid, String roomId, SignalingClient signaling) async {
    final existing = _peerConnections[uid];
    if (existing != null) return existing;
    final pending = _peerTasks[uid];
    if (pending != null) return pending;

    final task = _createPeer(uid, roomId, signaling);
    _peerTasks[uid] = task;
    try {
      return await task;
    } finally {
      _peerTasks.remove(uid);
    }
  }

  Future<RTCPeerConnection> _createPeer(
      String uid, String roomId, SignalingClient signaling) async {
    final iceServers = await TurnCredentialsService.instance.resolveIceServers();
    final connection = await createPeerConnection({
      'iceServers': iceServers,
      'sdpSemantics': 'unified-plan',
    });
    _peerConnections[uid] = connection;

    final local = _localStream;
    if (local != null) {
      for (final track in local.getTracks()) {
        await connection.addTrack(track, local);
      }
    }

    connection.onIceCandidate = (candidate) {
      if (candidate.candidate == null || candidate.candidate!.isEmpty) return;
      final candMap = candidate.toMap();
      if (onSendIce != null) {
        onSendIce!(uid, candMap);
      } else {
        signaling.sendGroupIceCandidate(
          roomId: roomId,
          targetUid: uid,
          candidate: candMap,
        );
      }
    };
    connection.onTrack = (event) async {
      if (event.streams.isEmpty || _disposed) return;
      final renderer = remoteRenderers.putIfAbsent(uid, RTCVideoRenderer.new);
      if (renderer.textureId == null) await renderer.initialize();
      renderer.srcObject = event.streams.first;
      onRemoteStreamsChanged?.call();
    };
    connection.onConnectionState = (state) {
      if (state == RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
        onPeerError?.call(uid, StateError('Group peer connection failed.'));
      }
    };
    return connection;
  }

  Future<void> removePeer(String uid) async {
    final connection = _peerConnections.remove(uid);
    _remoteDescriptionsSet.remove(uid);
    _pendingCandidates.remove(uid);
    final renderer = remoteRenderers.remove(uid);
    try {
      await connection?.close();
      await connection?.dispose();
      if (renderer != null) await renderer.dispose();
    } finally {
      onRemoteStreamsChanged?.call();
    }
  }

  /// Tears down a broken peer connection but keeps its renderer, so a retry
  /// (`connectToPeer` again) rebuilds the connection without flickering the
  /// video tile. The new offer re-negotiates fresh ICE candidates.
  Future<void> resetPeer(String uid) async {
    final connection = _peerConnections.remove(uid);
    _remoteDescriptionsSet.remove(uid);
    _pendingCandidates.remove(uid);
    _peerTasks.remove(uid);
    try {
      await connection?.close();
      await connection?.dispose();
    } catch (e) {
      debugPrint('GroupWebRTC: resetPeer($uid) close error: $e');
    }
    onRemoteStreamsChanged?.call();
  }

  void toggleMicrophone() {
    for (final track
        in _localStream?.getAudioTracks() ?? <MediaStreamTrack>[]) {
      track.enabled = !track.enabled;
    }
  }

  void toggleCamera() {
    for (final track
        in _localStream?.getVideoTracks() ?? <MediaStreamTrack>[]) {
      track.enabled = !track.enabled;
    }
  }

  Future<void> switchCamera() async {
    final tracks = _localStream?.getVideoTracks() ?? <MediaStreamTrack>[];
    if (tracks.isNotEmpty && kIsWeb) {
      final cameras = await Helper.cameras;
      if (cameras.length < 2) return;
      _cameraDeviceId ??= tracks.first.getSettings()['deviceId']?.toString();
      final currentIndex =
          cameras.indexWhere((camera) => camera.deviceId == _cameraDeviceId);
      final nextIndex =
          currentIndex < 0 ? 0 : (currentIndex + 1) % cameras.length;
      _cameraDeviceId = cameras[nextIndex].deviceId;
      await Helper.switchCamera(tracks.first, _cameraDeviceId, _localStream);
      cameraSelection = cameraSelection == 'back' ? 'front' : 'back';
    } else if (tracks.isNotEmpty) {
      await Helper.switchCamera(tracks.first);
      cameraSelection = cameraSelection == 'back' ? 'front' : 'back';
    }
  }

  void toggleSpeaker(bool enabled) {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return;
    }
    unawaited(Helper.setSpeakerphoneOn(enabled).catchError((_) {}));
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    for (final connection in _peerConnections.values) {
      await connection.close();
      await connection.dispose();
    }
    _peerConnections.clear();
    for (final renderer in remoteRenderers.values) {
      await renderer.dispose();
    }
    remoteRenderers.clear();
    for (final track in _localStream?.getTracks() ?? <MediaStreamTrack>[]) {
      track.stop();
    }
    await _localStream?.dispose();
    _localStream = null;
    if (_initialized) await localRenderer.dispose();
    _initialized = false;
  }
}
