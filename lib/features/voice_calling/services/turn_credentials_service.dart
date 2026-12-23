import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:postgram/core/config/app_constants.dart';
import 'package:postgram/features/voice_calling/services/signaling_client.dart';

/// Fetches and caches short-lived RFC 5766 HMAC TURN credentials from the
/// authenticated signaling server endpoint (`GET /api/turn/credentials`).
///
/// Secrets remain strictly server-side; credentials are kept only in memory
/// and are never logged.
class TurnCredentialsService {
  TurnCredentialsService._();
  static final TurnCredentialsService instance = TurnCredentialsService._();

  List<Map<String, dynamic>>? _cachedServers;
  String? _cachedUid;
  DateTime? _expiresAt;
  Future<List<Map<String, dynamic>>>? _inFlight;

  /// Clears cached credentials (e.g. on sign-out).
  void clearCache() {
    _cachedServers = null;
    _cachedUid = null;
    _expiresAt = null;
  }

  /// Resolves the ICE servers list for WebRTC peer connections.
  ///
  /// Order of preference:
  /// 1. Fresh ephemeral credentials from `/api/turn/credentials` when
  ///    `SIGNALING_URL` is configured and the user is signed in.
  /// 2. `AppConstants.defaultIceServers` (deployment `STUN_URL`/`TURN_URL`,
  ///    plus public STUN and dev-only public TURN fallback).
  Future<List<Map<String, dynamic>>> resolveIceServers({
    String signalingUrl = AppConstants.defaultSignalingUrl,
  }) async {
    final baseUrl = SignalingClient.resolveServerUrl(signalingUrl);
    final user = FirebaseAuth.instance.currentUser;
    if (baseUrl.isEmpty || user == null) {
      return AppConstants.defaultIceServers;
    }

    final now = DateTime.now();
    if (_cachedServers != null &&
        _cachedUid == user.uid &&
        _expiresAt != null &&
        now.isBefore(_expiresAt!.subtract(const Duration(seconds: 60)))) {
      return _cachedServers!;
    }

    return _inFlight ??= _fetch(baseUrl, user).whenComplete(() => _inFlight = null);
  }

  Future<List<Map<String, dynamic>>> _fetch(String baseUrl, User user) async {
    try {
      final token = await user.getIdToken();
      if (token == null || token.isEmpty) {
        return AppConstants.defaultIceServers;
      }

      final uri = Uri.parse(baseUrl).resolve('/api/turn/credentials');
      final response = await http
          .get(
            uri,
            headers: {
              'Authorization': 'Bearer $token',
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 6));

      if (response.statusCode != 200) {
        debugPrint(
          'TURN credentials endpoint returned HTTP ${response.statusCode}; using configured fallback ICE servers.',
        );
        return AppConstants.defaultIceServers;
      }

      final data = jsonDecode(response.body);
      if (data is! Map<String, dynamic>) {
        return AppConstants.defaultIceServers;
      }
      final urls = data['urls'];
      final username = data['username'];
      final credential = data['credential'];
      final expiresAtSeconds = data['expiresAt'];

      if (urls is! List ||
          urls.isEmpty ||
          username is! String ||
          username.isEmpty ||
          credential is! String ||
          credential.isEmpty) {
        return AppConstants.defaultIceServers;
      }

      final stunServers = <Map<String, dynamic>>[];
      final turnUrls = <String>[];
      for (final rawUrl in urls) {
        if (rawUrl is! String || rawUrl.isEmpty) continue;
        if (rawUrl.startsWith('stun:')) {
          stunServers.add({'urls': rawUrl});
        } else if (rawUrl.startsWith('turn:') || rawUrl.startsWith('turns:')) {
          turnUrls.add(rawUrl);
        }
      }

      if (turnUrls.isEmpty) {
        return AppConstants.defaultIceServers;
      }

      final resolved = <Map<String, dynamic>>[
        ...stunServers,
        if (stunServers.isEmpty) {'urls': 'stun:stun.l.google.com:19302'},
        {
          'urls': turnUrls,
          'username': username,
          'credential': credential,
        },
      ];

      _cachedServers = resolved;
      _cachedUid = user.uid;
      if (expiresAtSeconds is num && expiresAtSeconds > 0) {
        _expiresAt = DateTime.fromMillisecondsSinceEpoch(
          expiresAtSeconds.toInt() * 1000,
        );
      } else {
        _expiresAt = DateTime.now().add(const Duration(minutes: 15));
      }
      return resolved;
    } catch (_) {
      // Do not log exception details that could include network tokens.
      return AppConstants.defaultIceServers;
    }
  }
}
