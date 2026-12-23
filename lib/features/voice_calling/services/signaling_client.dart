import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import 'package:postgram/core/config/app_constants.dart';

/// One authenticated socket for the entire signed-in app, not one per screen.
class SignalingClient {
  static final SignalingClient instance = SignalingClient._();
  SignalingClient._();
  io.Socket? socket;
  Future<void>? _connecting;
  String? _uid;
  int _generation = 0;

  /// Recent connection failures are remembered briefly so several screens
  /// opening at once cannot stampede an unreachable server with parallel
  /// connection attempts (each one leaks a "Connection refused" in the log).
  int _consecutiveFailures = 0;
  DateTime _lastFailureAt = DateTime.fromMillisecondsSinceEpoch(0);
  static const Duration _failureCooldown = Duration(seconds: 5);
  void Function(String, String, bool)? onIncomingCall;
  void Function(String)? onCallRinging,
      onCallAccepted,
      onCallRejected,
      onCallEnded,
      onCallMissed,
      onCallBusy;
  void Function(String, String)? onCallFailed;
  void Function()? onDisconnected;
  /// Fires on every successful (re)connect. Screens with an established
  /// P2P call use it to resume signaling without tearing media down.
  void Function()? onReconnected;
  void Function(String, Map<String, dynamic>)? onOfferReceived,
      onAnswerReceived,
      onIceCandidateReceived;

  // Group call handlers
  void Function(String)? onGroupPeerJoined;
  void Function(String)? onGroupPeerLeft;
  void Function(String, String, String)? onGroupNewProducer;
  void Function(String)? onGroupProducerClosed;
  void Function(String, Map<String, dynamic>)? onGroupOfferReceived,
      onGroupAnswerReceived,
      onGroupIceCandidateReceived;

  // Live streaming handlers
  void Function(List<dynamic>)? onLiveListUpdate;
  void Function(String, String, String)? onLiveNewProducer;
  void Function()? onLiveEnded;
  // Live P2P handlers (host ↔ viewer WebRTC relay)
  void Function(
          String streamId, String viewerUid, String viewerSocketId, int count)?
      onLiveViewerJoined;
  void Function(String streamId, String viewerUid, int count)? onLiveViewerLeft;
  void Function(String streamId, Map<String, dynamic>)? onLiveOfferReceived;
  void Function(String streamId, String viewerUid, Map<String, dynamic>)?
      onLiveAnswerReceived;
  void Function(String streamId, String? viewerUid, Map<String, dynamic>)?
      onLiveIceReceived;
  void Function(String streamId)? onLiveStreamEnded;
  void Function(String reason)? onLiveHostFailed;
  void Function(String streamId)? onLiveNotFound;

   Future<void> connect({String serverUrl = AppConstants.defaultSignalingUrl}) {
    if (socket?.connected == true &&
        _uid == FirebaseAuth.instance.currentUser?.uid) {
      return Future.value();
    }
    final pending = _connecting;
    if (pending != null) return pending;
    if (_consecutiveFailures > 0 &&
        DateTime.now().difference(_lastFailureAt) < _failureCooldown) {
      return Future.error(StateError(
        'Signaling connection failed: server unreachable, cooling down.',
      ));
    }
    final resolved = resolveServerUrl(serverUrl);
    if (resolved.isEmpty) {
      return Future.error(
        StateError(
          'Calling is disabled: the signaling server URL is not configured. '
          'Pass --dart-define=SIGNALING_URL=https://host:3000.',
        ),
      );
    }
    return _connecting ??=
        _connect(resolved).whenComplete(() => _connecting = null);
  }

  /// Validates and resolves a signaling server URL for the current platform.
  ///
  /// Returns an empty string when [raw] is missing, malformed, uses an
  /// unsupported scheme, or embeds URL credentials (`user:pass@host`).
  ///
  /// `localhost` inside an Android emulator refers to the emulator itself, so
  /// loopback dev servers are rewritten to `10.0.2.2`. Physical devices must
  /// point `SIGNALING_URL` at the reachable server host.
  static String resolveServerUrl(String raw) {
    final url = raw.trim();
    if (url.isEmpty) return '';
    final uri = Uri.tryParse(url);
    if (uri == null ||
        !uri.hasScheme ||
        !const {'http', 'https', 'ws', 'wss'}.contains(uri.scheme) ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty) {
      return '';
    }
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return url;
    }
    if (uri.host != 'localhost' && uri.host != '127.0.0.1') return url;
    return uri.replace(host: '10.0.2.2').toString();
  }

  Future<void> _connect(String url) async {
    disconnect();
    final generation = _generation;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Sign in before starting a call.');
    final token = await user.getIdToken();
    if (token == null || token.isEmpty) {
      throw StateError('Could not authenticate calling.');
    }
    if (_generation != generation ||
        FirebaseAuth.instance.currentUser?.uid != user.uid) {
      throw StateError('Session changed.');
    }
    _uid = user.uid;
    final s = io.io(url, {
      'transports': ['websocket'],
      'autoConnect': false,
      'forceNew': true,
      // Bounded reconnects: socket.io's default retried forever every few
      // seconds, which is where the "Connection refused" log storm came from
      // when no signaling server is deployed. Call screens call connect()
      // again whenever a call actually starts. Enough attempts to ride out
      // a brief network blip without killing an ongoing P2P call.
      'reconnection': true,
      'reconnectionAttempts': 8,
      'reconnectionDelay': 1000,
      'reconnectionDelayMax': 8000,
      'auth': {'token': token}
    });
    socket = s;
    s.on(
        'call:incoming',
        (d) => onIncomingCall?.call(
            d['callId'], d['callerUid'], d['isVideo'] == true));
    s.on('call:ringing', (d) => onCallRinging?.call(d['callId']));
    s.on('call:accepted', (d) => onCallAccepted?.call(d['callId']));
    s.on('call:rejected', (d) => onCallRejected?.call(d['callId']));
    s.on('call:ended', (d) => onCallEnded?.call(d['callId']));
    s.on('call:missed', (d) => onCallMissed?.call(d['callId']));
    s.on('call:busy', (d) => onCallBusy?.call(d['callId']));
    s.on('call:failed',
        (d) => onCallFailed?.call(d['callId'], d['reason'] ?? 'Call failed'));
    s.on(
        'call:offer',
        (d) => onOfferReceived?.call(
            d['callId'], Map<String, dynamic>.from(d['sdp'])));
    s.on(
        'call:answer',
        (d) => onAnswerReceived?.call(
            d['callId'], Map<String, dynamic>.from(d['sdp'])));
    s.on(
        'call:ice_candidate',
        (d) => onIceCandidateReceived?.call(
            d['callId'], Map<String, dynamic>.from(d['candidate'])));

    // Group call events
    s.on('group:peer-joined', (d) => onGroupPeerJoined?.call(d['uid']));
    s.on('group:peer-left', (d) => onGroupPeerLeft?.call(d['uid']));
    s.on(
        'group:new-producer',
        (d) => onGroupNewProducer?.call(
            d['producerId'], d['producerUid'], d['kind']));
    s.on('group:producer-closed',
        (d) => onGroupProducerClosed?.call(d['producerId']));
    s.on(
        'group:mesh-offer',
        (d) => onGroupOfferReceived?.call(
            d['fromUid'], Map<String, dynamic>.from(d['sdp'])));
    s.on(
        'group:mesh-answer',
        (d) => onGroupAnswerReceived?.call(
            d['fromUid'], Map<String, dynamic>.from(d['sdp'])));
    s.on(
        'group:mesh-ice',
        (d) => onGroupIceCandidateReceived?.call(
            d['fromUid'], Map<String, dynamic>.from(d['candidate'])));

    // Live stream events
    s.on('live:list-update',
        (d) => onLiveListUpdate?.call(List<dynamic>.from(d)));
    s.on(
        'live:new-producer',
        (d) => onLiveNewProducer?.call(
            d['producerId'], d['producerUid'], d['kind']));
    s.on('live:ended', (_) => onLiveEnded?.call());
    // Live P2P events
    s.on(
        'live:viewer-joined',
        (d) => onLiveViewerJoined?.call(d['streamId'], d['viewerUid'],
            d['socketId'], (d['viewerCount'] as num?)?.toInt() ?? 0));
    s.on(
        'live:viewer-left',
        (d) => onLiveViewerLeft?.call(d['streamId'], d['viewerUid'],
            (d['viewerCount'] as num?)?.toInt() ?? 0));
    s.on(
        'live:offer',
        (d) => onLiveOfferReceived?.call(
            d['streamId'], Map<String, dynamic>.from(d['sdp'])));
    s.on(
        'live:answer',
        (d) => onLiveAnswerReceived?.call(d['streamId'], d['viewerUid'],
            Map<String, dynamic>.from(d['sdp'])));
    s.on(
        'live:ice',
        (d) => onLiveIceReceived?.call(d['streamId'], d['viewerUid'] as String?,
            Map<String, dynamic>.from(d['candidate'])));
    s.on('live:stream-ended', (d) => onLiveStreamEnded?.call(d['streamId']));
    s.on(
        'live:host-failed',
        (d) => onLiveHostFailed?.call(
            d['reason']?.toString() ?? 'Could not start the live stream'));
    s.on('live:not-found',
        (d) => onLiveNotFound?.call(d['streamId']?.toString() ?? ''));

    final completer = Completer<void>();
    s.onConnect((_) {
      if (!completer.isCompleted) completer.complete();
      onReconnected?.call();
    });
    s.onDisconnect((_) => onDisconnected?.call());
    s.onConnectError((error) {
      if (!completer.isCompleted) {
        completer
            .completeError(StateError(
 'Signaling connection failed ($url): $error'));
      }
    });
    s.connect();
    try {
      await completer.future.timeout(const Duration(seconds: 12));
      _consecutiveFailures = 0;
    } catch (_) {
      _consecutiveFailures++;
      _lastFailureAt = DateTime.now();
      if (identical(socket, s)) disconnect();
      rethrow;
    }
  }

  void initiateCall(
          {required String callId,
          required String receiverUid,
          required bool isVideo}) =>
      socket?.emit('call:initiate',
          {'callId': callId, 'receiverUid': receiverUid, 'isVideo': isVideo});
  void acceptCall(String id) => socket?.emit('call:accept', {'callId': id});
  void rejectCall(String id) => socket?.emit('call:reject', {'callId': id});
  void sendOffer({required String callId, required Map<String, dynamic> sdp}) =>
      socket?.emit('call:offer', {'callId': callId, 'sdp': sdp});
  void sendAnswer(
          {required String callId, required Map<String, dynamic> sdp}) =>
      socket?.emit('call:answer', {'callId': callId, 'sdp': sdp});
  void sendIceCandidate(
          {required String callId, required Map<String, dynamic> candidate}) =>
      socket?.emit(
          'call:ice_candidate', {'callId': callId, 'candidate': candidate});

  // Group call emitters
  Future<Map<String, dynamic>> joinGroup(String roomId) async {
    final activeSocket = socket;
    if (activeSocket == null || !activeSocket.connected) {
      throw StateError('Signaling is not connected.');
    }
    final result = Completer<Map<String, dynamic>>();
    activeSocket.emitWithAck('group:join', {'roomId': roomId}, ack: (data) {
      if (data is Map) {
        result.complete(Map<String, dynamic>.from(data));
      } else {
        result.completeError(StateError('Invalid group-call response.'));
      }
    });
    return result.future.timeout(const Duration(seconds: 15));
  }

  void leaveGroup(String roomId) =>
      socket?.emit('group:leave', {'roomId': roomId});

  void sendGroupOffer({
    required String roomId,
    required String targetUid,
    required Map<String, dynamic> sdp,
  }) =>
      socket?.emit('group:mesh-offer', {
        'roomId': roomId,
        'targetUid': targetUid,
        'sdp': sdp,
      });

  void sendGroupAnswer({
    required String roomId,
    required String targetUid,
    required Map<String, dynamic> sdp,
  }) =>
      socket?.emit('group:mesh-answer', {
        'roomId': roomId,
        'targetUid': targetUid,
        'sdp': sdp,
      });

  void sendGroupIceCandidate({
    required String roomId,
    required String targetUid,
    required Map<String, dynamic> candidate,
  }) =>
      socket?.emit('group:mesh-ice', {
        'roomId': roomId,
        'targetUid': targetUid,
        'candidate': candidate,
      });
  void createGroupTransport(String roomId, bool producing,
          Function(Map<String, dynamic>) callback) =>
      socket?.emitWithAck(
          'group:create-transport', {'roomId': roomId, 'producing': producing},
          ack: callback);
  void connectGroupTransport(String roomId, String transportId,
          Map<String, dynamic> dtlsParameters, Function callback) =>
      socket?.emitWithAck(
          'group:connect-transport',
          {
            'roomId': roomId,
            'transportId': transportId,
            'dtlsParameters': dtlsParameters
          },
          ack: callback);
  void produceGroup(
          String roomId,
          String transportId,
          String kind,
          Map<String, dynamic> rtpParameters,
          Function(Map<String, dynamic>) callback) =>
      socket?.emitWithAck(
          'group:produce',
          {
            'roomId': roomId,
            'transportId': transportId,
            'kind': kind,
            'rtpParameters': rtpParameters
          },
          ack: callback);
  void consumeGroup(
          String roomId,
          String transportId,
          String producerId,
          Map<String, dynamic> rtpCapabilities,
          Function(Map<String, dynamic>) callback) =>
      socket?.emitWithAck(
          'group:consume',
          {
            'roomId': roomId,
            'transportId': transportId,
            'producerId': producerId,
            'rtpCapabilities': rtpCapabilities
          },
          ack: callback);
  void resumeGroupConsumer(
          String roomId, String consumerId, Function callback) =>
      socket?.emitWithAck(
          'group:resume-consumer', {'roomId': roomId, 'consumerId': consumerId},
          ack: callback);

  // Live stream emitters
  void startLive(String streamId, String title,
          Function(Map<String, dynamic>) callback) =>
      socket?.emitWithAck('live:start', {'streamId': streamId, 'title': title},
          ack: callback);
  void joinLive(String streamId, Function(Map<String, dynamic>) callback) =>
      socket?.emitWithAck('live:join', {'streamId': streamId}, ack: callback);
  void createLiveTransport(String streamId, String direction,
          Function(Map<String, dynamic>) callback) =>
      socket?.emitWithAck('live:create-transport',
          {'streamId': streamId, 'direction': direction},
          ack: callback);
  void connectLiveTransport(String streamId, String transportId,
          Map<String, dynamic> dtlsParameters, Function callback) =>
      socket?.emitWithAck(
          'live:connect-transport',
          {
            'streamId': streamId,
            'transportId': transportId,
            'dtlsParameters': dtlsParameters
          },
          ack: callback);
  void produceLive(
          String streamId,
          String transportId,
          String kind,
          Map<String, dynamic> rtpParameters,
          Function(Map<String, dynamic>) callback) =>
      socket?.emitWithAck(
          'live:produce',
          {
            'streamId': streamId,
            'transportId': transportId,
            'kind': kind,
            'rtpParameters': rtpParameters
          },
          ack: callback);
  void consumeLive(
          String streamId,
          String transportId,
          String producerId,
          Map<String, dynamic> rtpCapabilities,
          Function(Map<String, dynamic>) callback) =>
      socket?.emitWithAck(
          'live:consume',
          {
            'streamId': streamId,
            'transportId': transportId,
            'producerId': producerId,
            'rtpCapabilities': rtpCapabilities
          },
          ack: callback);
  void resumeLiveConsumer(
          String streamId, String consumerId, Function callback) =>
      socket?.emitWithAck('live:resume-consumer',
          {'streamId': streamId, 'consumerId': consumerId},
          ack: callback);
  void getLiveStreams(Function(List<dynamic>) callback) =>
      socket?.emitWithAck('live:get-streams', null, ack: callback);
  void stopLive(String streamId) =>
      socket?.emit('live:stop', {'streamId': streamId});
  // Live P2P emitters
  void hostLiveP2P(String streamId, String title) =>
      socket?.emit('live:host', {'streamId': streamId, 'title': title});
  void watchLiveP2P(String streamId) =>
      socket?.emit('live:watch', {'streamId': streamId});
  void unwatchLiveP2P(String streamId) =>
      socket?.emit('live:unwatch', {'streamId': streamId});
  void relayLiveOffer(
          {required String streamId,
          required String targetSocketId,
          required Map<String, dynamic> sdp}) =>
      socket?.emit('live:relay-offer',
          {'streamId': streamId, 'targetSocketId': targetSocketId, 'sdp': sdp});
  void relayLiveAnswer(
          {required String streamId, required Map<String, dynamic> sdp}) =>
      socket?.emit('live:relay-answer', {'streamId': streamId, 'sdp': sdp});
  void relayLiveIce(
          {required String streamId,
          String? targetSocketId,
          required Map<String, dynamic> candidate}) =>
      socket?.emit('live:relay-ice', {
        'streamId': streamId,
        if (targetSocketId != null) 'targetSocketId': targetSocketId,
        'candidate': candidate
      });

  void endCall(String id) => socket?.emit('call:end', {'callId': id});
  /// Clears per-call screen handlers. `onIncomingCall` belongs to the app-level
  /// [IncomingCallService] and must survive call screens closing, otherwise no
  /// further calls can be received after finishing one call.
  void clearCallHandlers() {
    onCallRinging = null;
    onCallAccepted = null;
    onCallRejected = null;
    onCallEnded = null;
    onCallMissed = null;
    onCallBusy = null;
    onCallFailed = null;
    onDisconnected = null;
    onReconnected = null;
    onOfferReceived = null;
    onAnswerReceived = null;
    onIceCandidateReceived = null;
    clearGroupCallHandlers();
    clearLiveHandlers();
  }

  void clearGroupCallHandlers() {
    onGroupPeerJoined = null;
    onGroupPeerLeft = null;
    onGroupNewProducer = null;
    onGroupProducerClosed = null;
    onGroupOfferReceived = null;
    onGroupAnswerReceived = null;
    onGroupIceCandidateReceived = null;
  }

  void clearLiveHandlers() {
    onLiveListUpdate = null;
    onLiveNewProducer = null;
    onLiveEnded = null;
    onLiveViewerJoined = null;
    onLiveViewerLeft = null;
    onLiveOfferReceived = null;
    onLiveAnswerReceived = null;
    onLiveIceReceived = null;
    onLiveStreamEnded = null;
    onLiveHostFailed = null;
    onLiveNotFound = null;
  }

  void disconnect() {
    _generation++;
    socket?.dispose();
    socket = null;
    _uid = null;
  }
}
