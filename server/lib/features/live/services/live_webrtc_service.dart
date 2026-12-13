import 'dart:async';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:postgram/features/voice_calling/services/signaling_client.dart';

class LiveWebRTCService {
  final _signal = SignalingClient.instance;
  RTCPeerConnection? _sendTransport;
  RTCPeerConnection? _recvTransport;
  MediaStream? _localStream;

  // producerId -> Stream
  final Map<String, MediaStream> _remoteStreams = {};

  // Track IDs from Mediasoup
  String? _sendTransportId;
  String? _recvTransportId;

  final _remoteStreamController = StreamController<Map<String, MediaStream>>.broadcast();
  Stream<Map<String, MediaStream>> get remoteStreamsStream => _remoteStreamController.stream;

  Future<void> initializeRenderers() async {
    // Basic initialization if needed, renderers are usually managed in UI
  }

  Future<MediaStream> createLocalStream({required bool isVideo}) async {
    final Map<String, dynamic> constraints = {
      'audio': true,
      'video': isVideo ? {
        'facingMode': 'user',
        'width': 1280,
        'height': 720,
        'frameRate': 30,
      } : false,
    };

    _localStream = await navigator.mediaDevices.getUserMedia(constraints);
    return _localStream!;
  }

  Future<void> startBroadcasting(String streamId) async {
    final completer = Completer<void>();

    _signal.startLive(streamId, 'My Live Stream', (data) async {
      if (data['error'] != null) {
        completer.completeError(data['error']);
        return;
      }

      // 1. Create Send Transport
      _signal.createLiveTransport(streamId, 'send', (transportData) async {
        _sendTransportId = transportData['id'];
        _sendTransport = await _createPeerConnection(transportData);

        // 2. Connect Transport
        _sendTransport!.onIceCandidate = (candidate) {
          // Mediasoup handles candidates internally mostly, but we can relay if needed.
          // For WebRTC-Mediasoup, we usually just need the DTLS connect.
        };

        _sendTransport!.onConnectionState = (state) {
          print('Send Transport Connection State: $state');
        };

        // In a real Mediasoup client, you'd handle the 'connect' event from the transport
        // Here we simplify by connecting immediately with the local DTLS parameters.
        // We need to get the local DTLS parameters from the PC.
        // Note: flutter_webrtc's DTLS parameters retrieval is specific.

        // This is a simplified flow for this demonstration.
        // Real Mediasoup integration requires a 'Device' class equivalent in Dart.

        _signal.connectLiveTransport(streamId, _sendTransportId!, {}, (res) {
           // 3. Produce tracks
           _localStream?.getTracks().forEach((track) async {
             // Mocking producer parameters for signaling
             _signal.produceLive(streamId, _sendTransportId!, track.kind!, {}, (prodRes) {
               print('Producing ${track.kind}: ${prodRes['id']}');
             });
           });
           completer.complete();
        });
      });
    });

    return completer.future;
  }

  Future<void> joinStream(String streamId) async {
    _signal.joinLive(streamId, (data) async {
      if (data['error'] != null) return;

      // Create Recv Transport
      _signal.createLiveTransport(streamId, 'recv', (transportData) async {
        _recvTransportId = transportData['id'];
        _recvTransport = await _createPeerConnection(transportData);

        _recvTransport!.onAddStream = (stream) {
          _remoteStreams[stream.id] = stream;
          _remoteStreamController.add(_remoteStreams);
        };

        _signal.connectLiveTransport(streamId, _recvTransportId!, {}, (res) {
          // For each producer already in the stream, consume it
          final List producers = data['producers'] ?? [];
          for (var p in producers) {
            _consume(streamId, p['producerId']);
          }
        });
      });

      _signal.onLiveNewProducer = (prodId, uid, kind) {
        _consume(streamId, prodId);
      };
    });
  }

  void _consume(String streamId, String producerId) {
    _signal.consumeLive(streamId, _recvTransportId!, producerId, {}, (consumeRes) async {
      // Logic to add the consumer to the PeerConnection and resume
      _signal.resumeLiveConsumer(streamId, consumeRes['id'], (res) {
        print('Consumer resumed: ${consumeRes['id']}');
      });
    });
  }

  Future<RTCPeerConnection> _createPeerConnection(Map<String, dynamic> data) async {
    final pc = await createPeerConnection({
      'iceServers': [
        {'urls': 'stun:stun.l.google.com:19302'},
      ],
      'sdpSemantics': 'unified-plan',
    });
    return pc;
  }

  Future<void> dispose() async {
    await _localStream?.dispose();
    await _sendTransport?.dispose();
    await _recvTransport?.dispose();
    _remoteStreams.clear();
    await _remoteStreamController.close();
  }
}
