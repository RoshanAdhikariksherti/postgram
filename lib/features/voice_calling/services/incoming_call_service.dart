import 'dart:async';
import 'dart:math' as math;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/voice_calling/services/signaling_client.dart';
import 'package:postgram/features/voice_calling/services/turn_credentials_service.dart';

/// Receives calls while the signed-in app is running in the foreground.
///
/// The signaling socket is optional: 1:1 and group calls fall back to
/// Firestore signaling when it is unreachable. This service therefore retries
/// with exponential backoff but only [_maxBackgroundAttempts] times before it
/// stops; the socket is then reconnected lazily when a call is placed or
/// answered (call screens call [SignalingClient.connect] on demand) or on the
/// next sign-in. No endless background loop, no log spam.
class IncomingCallService {
  IncomingCallService(this.router);

  final GoRouter router;
  final _signal = SignalingClient.instance;
  StreamSubscription<User?>? _auth;
  Timer? _retry;
  bool _showing = false;
  bool _reportedOffline = false;
  int _generation = 0;
  int _failures = 0;

  /// Background reconnect attempts before ringing quietly pauses until a
  /// call reconnects on demand or the user signs in again.
  static const int _maxBackgroundAttempts = 5;

  void start() {
    _signal.onIncomingCall = _incoming;
    _auth = FirebaseAuth.instance.authStateChanges().listen((user) {
      final generation = ++_generation;
      _retry?.cancel();
      _failures = 0;
      _reportedOffline = false;
      if (user == null) {
        TurnCredentialsService.instance.clearCache();
        _signal.disconnect();
        return;
      }
      unawaited(_connect(generation));
    });
  }

  Future<void> _connect(int generation) async {
    if (generation != _generation ||
        FirebaseAuth.instance.currentUser == null) {
      return;
    }
    try {
      await _signal.connect();
      _failures = 0;
      if (_reportedOffline) {
        _reportedOffline = false;
        debugPrint('Incoming call signaling: connected');
      }
    } catch (error) {
      _failures++;
      if (!_reportedOffline) {
        _reportedOffline = true;
        debugPrint(
          'Incoming call signaling unavailable: $error. '
          'Calls keep working over Firestore; retrying quietly.',
        );
      }
      if (generation != _generation ||
          FirebaseAuth.instance.currentUser == null) {
        return;
      }
      if (_failures >= _maxBackgroundAttempts) {
        debugPrint(
          'Incoming call signaling: unreachable after $_failures attempts, '
          'stopping background retries. Outgoing calls reconnect on demand.',
        );
        return;
      }
      final seconds = math.min(60, 5 * (1 << math.min(_failures - 1, 4)));
      _retry?.cancel();
      _retry = Timer(
        Duration(seconds: seconds),
        () => unawaited(_connect(generation)),
      );
    }
  }

  void _incoming(String id, String caller, bool video) {
    if (_showing) {
      _signal.rejectCall(id);
      return;
    }
    unawaited(_showIncoming(id, caller, video));
  }

  Future<void> _showIncoming(String id, String caller, bool video) async {
    _showing = true;
    try {
      await router.push<Object?>('/calls/incoming', extra: {
        'callId': id,
        'callerUid': caller,
        'video': video,
      });
    } catch (e) {
      debugPrint('Could not show incoming call: $e');
      _signal.rejectCall(id);
    } finally {
      _showing = false;
    }
  }

  void dispose() {
    _generation++;
    _retry?.cancel();
    _auth?.cancel();
    _signal.onIncomingCall = null;
    _signal.disconnect();
  }
}
