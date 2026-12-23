import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:postgram/features/voice_calling/services/turn_credentials_service.dart';

class WebRTCService {
  RTCPeerConnection? peerConnection;
  MediaStream? localStream;
  MediaStream? remoteStream;

  final RTCVideoRenderer localRenderer = RTCVideoRenderer();
  final RTCVideoRenderer remoteRenderer = RTCVideoRenderer();

  bool isAudioMuted = false;
  bool isVideoDisabled = false;
  bool isSpeakerOn = false;
  bool isFrontCamera = true;
  String _videoQuality = 'standard';
  String _cameraSelection = 'front';
  String? _cameraDeviceId;

  Function(RTCIceCandidate candidate)? onIceCandidate;
  Function(MediaStream stream)? onAddRemoteStream;
  Function(RTCSignalingState state)? onSignalingStateChange;
  Function(RTCPeerConnectionState state)? onConnectionStateChange;
  final List<RTCIceCandidate> _pendingCandidates = [];
  bool _remoteDescriptionSet = false;
  bool _disposed = false;
  bool _localRendererInitialized = false;
  bool _remoteRendererInitialized = false;

  Future<void> initializeRenderers() async {
    await localRenderer.initialize();
    _localRendererInitialized = true;
    await remoteRenderer.initialize();
    _remoteRendererInitialized = true;
  }

  Future<MediaStream> createLocalStream({
    bool isVideo = true,
    bool noiseCancellation = true,
    bool echoCancellation = true,
    String videoQuality = 'standard',
    String cameraSelection = 'front',
  }) async {
    _videoQuality = videoQuality;
    _cameraSelection = cameraSelection;
    isFrontCamera = cameraSelection != 'back';
    final (width, height, frameRate) = switch (videoQuality) {
      'low' => (480, 360, 20),
      'high' => (1280, 720, 30),
      _ => (640, 480, 24),
    };
    final Map<String, dynamic> mediaConstraints = {
      'audio': {
        'noiseSuppression': noiseCancellation,
        'echoCancellation': echoCancellation,
        'autoGainControl': true,
      },
      'video': isVideo
          ? {
              'facingMode': _cameraSelection == 'back' ? 'environment' : 'user',
              'width': {'ideal': width},
              'height': {'ideal': height},
              'frameRate': {'ideal': frameRate},
            }
          : false,
    };

    localStream = await navigator.mediaDevices.getUserMedia(mediaConstraints);
    localRenderer.srcObject = localStream;
    if (kIsWeb && localStream!.getVideoTracks().isNotEmpty) {
      _cameraDeviceId = localStream!
          .getVideoTracks()
          .first
          .getSettings()['deviceId']
          ?.toString();
    }
    return localStream!;
  }

  Future<void> initPeerConnection() async {
    final iceServers = await TurnCredentialsService.instance.resolveIceServers();
    if (_disposed) return;
    final Map<String, dynamic> configuration = {
      'iceServers': iceServers,
      'sdpSemantics': 'unified-plan',
    };

    peerConnection = await createPeerConnection(configuration);

    peerConnection!.onConnectionState =
        (state) => onConnectionStateChange?.call(state);
    peerConnection!.onIceConnectionState = (iceState) {
      if (iceState == RTCIceConnectionState.RTCIceConnectionStateConnected ||
          iceState == RTCIceConnectionState.RTCIceConnectionStateCompleted) {
        onConnectionStateChange
            ?.call(RTCPeerConnectionState.RTCPeerConnectionStateConnected);
      } else if (iceState == RTCIceConnectionState.RTCIceConnectionStateFailed) {
        onConnectionStateChange
            ?.call(RTCPeerConnectionState.RTCPeerConnectionStateFailed);
      }
    };
    peerConnection!.onIceCandidate = (candidate) {
      if (onIceCandidate != null) {
        onIceCandidate!(candidate);
      }
    };

    peerConnection!.onAddStream = (stream) {
      if (_disposed) return;
      remoteStream = stream;
      remoteRenderer.srcObject = stream;
      onAddRemoteStream?.call(stream);
    };

    peerConnection!.onTrack = (event) async {
      if (_disposed) return;
      if (event.track.kind == 'video' || event.track.kind == 'audio') {
        if (event.streams.isNotEmpty) {
          remoteStream = event.streams[0];
          remoteRenderer.srcObject = remoteStream;
          onAddRemoteStream?.call(remoteStream!);
        } else {
          remoteStream ??= await createLocalMediaStream('remote');
          await remoteStream!.addTrack(event.track);
          remoteRenderer.srcObject = remoteStream;
          onAddRemoteStream?.call(remoteStream!);
        }
      }
    };

    if (localStream != null) {
      for (var track in localStream!.getTracks()) {
        await peerConnection!.addTrack(track, localStream!);
      }
    }
  }

  Future<RTCSessionDescription> createOffer({bool iceRestart = false}) async {
    if (peerConnection == null) await initPeerConnection();
    final offer = await peerConnection!.createOffer({
      'offerToReceiveAudio': 1,
      'offerToReceiveVideo': 1,
      if (iceRestart) 'iceRestart': true,
    });
    await peerConnection!.setLocalDescription(offer);
    return offer;
  }

  /// Triggers ICE gathering restart on an existing peer connection. Pair with
  /// a renegotiated offer from the offerer side to recover a broken
  /// connection without tearing the call down.
  Future<void> restartIce() async {
    try {
      await peerConnection?.restartIce();
    } catch (e) {
      debugPrint('ICE restart failed: $e');
    }
  }

  Future<RTCSessionDescription> createAnswer() async {
    if (peerConnection == null) await initPeerConnection();
    final answer = await peerConnection!.createAnswer({
      'offerToReceiveAudio': 1,
      'offerToReceiveVideo': 1,
    });
    await peerConnection!.setLocalDescription(answer);
    return answer;
  }

  Future<void> setRemoteDescription(String sdp, String type) async {
    if (_disposed) return;
    if (peerConnection == null) await initPeerConnection();
    if (_disposed || peerConnection == null) return;
    final description = RTCSessionDescription(sdp, type);
    await peerConnection!.setRemoteDescription(description);
    _remoteDescriptionSet = true;
    for (final candidate in _pendingCandidates) {
      if (_disposed || peerConnection == null) break;
      try {
        await peerConnection!.addCandidate(candidate);
      } catch (_) {}
    }
    _pendingCandidates.clear();
  }

  Future<void> addCandidate(
      String candidateStr, String? sdpMid, int? sdpMLineIndex) async {
    if (_disposed) return;
    final candidate = RTCIceCandidate(candidateStr, sdpMid, sdpMLineIndex);
    if (!_remoteDescriptionSet || peerConnection == null) {
      _pendingCandidates.add(candidate);
    } else {
      try {
        await peerConnection!.addCandidate(candidate);
      } catch (_) {}
    }
  }

  void toggleMicrophone() {
    if (localStream != null) {
      for (var track in localStream!.getAudioTracks()) {
        track.enabled = !track.enabled;
        isAudioMuted = !track.enabled;
      }
    }
  }

  void toggleCamera() {
    if (localStream != null) {
      for (var track in localStream!.getVideoTracks()) {
        track.enabled = !track.enabled;
        isVideoDisabled = !track.enabled;
      }
    }
  }

  /// Enables video mid-call (e.g. upgrading an audio call to a video call).
  Future<bool> enableVideo() async {
    if (localStream == null) return false;
    final existing = localStream!.getVideoTracks();
    if (existing.isNotEmpty) {
      for (final track in existing) {
        track.enabled = true;
      }
      isVideoDisabled = false;
      localRenderer.srcObject = localStream;
      return true;
    }
    try {
      final (width, height, frameRate) = switch (_videoQuality) {
        'low' => (480, 360, 20),
        'high' => (1280, 720, 30),
        _ => (640, 480, 24),
      };
      final camStream = await navigator.mediaDevices.getUserMedia({
        'audio': false,
        'video': {
          'facingMode': _cameraSelection == 'back' ? 'environment' : 'user',
          'width': {'ideal': width},
          'height': {'ideal': height},
          'frameRate': {'ideal': frameRate},
        },
      });
      final videoTracks = camStream.getVideoTracks();
      if (videoTracks.isEmpty) return false;
      final track = videoTracks.first;
      await localStream!.addTrack(track);
      localRenderer.srcObject = localStream;
      if (peerConnection != null) {
        await peerConnection!.addTrack(track, localStream!);
      }
      isVideoDisabled = false;
      return true;
    } catch (_) {
      return false;
    }
  }

  void toggleSpeaker() {
    setSpeaker(!isSpeakerOn);
  }

  void setSpeaker(bool enabled) {
    isSpeakerOn = enabled;
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return;
    }
    unawaited(Helper.setSpeakerphoneOn(enabled).catchError((_) {}));
  }

  Future<void> switchCamera() async {
    if (localStream != null && localStream!.getVideoTracks().isNotEmpty) {
      final videoTrack = localStream!.getVideoTracks().first;
      if (kIsWeb) {
        final cameras = await Helper.cameras;
        if (cameras.length < 2) return;
        _cameraDeviceId ??= videoTrack.getSettings()['deviceId']?.toString();
        final currentIndex = cameras.indexWhere(
          (camera) => camera.deviceId == _cameraDeviceId,
        );
        final nextIndex =
            currentIndex < 0 ? 0 : (currentIndex + 1) % cameras.length;
        _cameraDeviceId = cameras[nextIndex].deviceId;
        await Helper.switchCamera(videoTrack, _cameraDeviceId, localStream);
      } else {
        await Helper.switchCamera(videoTrack);
      }
      isFrontCamera = !isFrontCamera;
      _cameraSelection = isFrontCamera ? 'front' : 'back';
    }
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    try {
      if (_localRendererInitialized) localRenderer.srcObject = null;
      if (_remoteRendererInitialized) remoteRenderer.srcObject = null;

      if (localStream != null) {
        for (var track in localStream!.getTracks()) {
          track.stop();
        }
        await localStream!.dispose();
        localStream = null;
      }

      if (remoteStream != null) {
        for (var track in remoteStream!.getTracks()) {
          track.stop();
        }
        await remoteStream!.dispose();
        remoteStream = null;
      }

      if (_localRendererInitialized) {
        _localRendererInitialized = false;
        await localRenderer.dispose();
      }
      if (_remoteRendererInitialized) {
        _remoteRendererInitialized = false;
        await remoteRenderer.dispose();
      }

      if (peerConnection != null) {
        await peerConnection!.close();
        await peerConnection!.dispose();
        peerConnection = null;
      }
    } catch (e) {
      debugPrint('Error disposing WebRTC resources: $e');
    }
  }
}
