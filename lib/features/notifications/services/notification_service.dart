import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';
import 'package:postgram/features/notifications/repositories/notification_repository.dart';

// Public Web Push key supplied at build time; never a private service-account key.
const _webVapidKey = String.fromEnvironment('FCM_WEB_VAPID_KEY');

final notificationServiceProvider = Provider<NotificationService>((ref) {
  final service = NotificationService(
    repository: ref.watch(notificationRepositoryProvider),
  );
  ref.onDispose(service.dispose);
  return service;
});

class NotificationService {
  NotificationService({
    FirebaseAuth? auth,
    FirebaseMessaging? messaging,
    required NotificationRepository repository,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _messagingInstance = messaging,
        _repository = repository;

  final FirebaseAuth _auth;
  FirebaseMessaging? _messagingInstance;
  final NotificationRepository _repository;

  FirebaseMessaging get _messaging =>
      _messagingInstance ??= FirebaseMessaging.instance;

  StreamSubscription<User?>? _authSubscription;
  StreamSubscription<String>? _tokenRefreshSubscription;
  StreamSubscription<RemoteMessage>? _openedAppSubscription;
  StreamSubscription<RemoteMessage>? _foregroundSubscription;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
      _desktopConversationSubscription;

  GoRouter? _router;
  String? _activeUid;
  String? _registeredToken;
  int _sessionGeneration = 0;
  bool _started = false;
  bool _initialMessageChecked = false;
  Future<void> _tokenWrites = Future<void>.value();
  final Map<String, String> _desktopConversationMessageTimes = {};
  bool _desktopConversationSnapshotSeeded = false;
  AudioPlayer? _messageSoundPlayer;
  Future<void>? _messageSoundReady;

  bool get _supportsMessaging {
    if (kIsWeb) return true;
    return switch (defaultTargetPlatform) {
      TargetPlatform.android ||
      TargetPlatform.iOS ||
      TargetPlatform.macOS =>
        true,
      _ => false,
    };
  }

  bool get _usesDesktopConversationListener =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

  /// Attaches once from the app lifecycle. Authentication, permission state and
  /// the existence of the user profile gate all token registration.
  Future<void> start(GoRouter router) async {
    if (_started ||
        (!_supportsMessaging && !_usesDesktopConversationListener)) {
      return;
    }
    _started = true;
    _router = router;

    _authSubscription = _auth.authStateChanges().listen(
      (user) => unawaited(_updateActiveUser(user?.uid)),
      onError: (Object error) {
        debugPrint('[NotificationService] Auth listener unavailable');
      },
    );

    if (kIsWeb) {
      _routeWebLaunch(router);
    }

    if (_supportsMessaging) {
      try {
        _tokenRefreshSubscription = _messaging.onTokenRefresh.listen((token) {
          final uid = _activeUid;
          if (uid == null) return;
          unawaited(_persistToken(uid, token, _sessionGeneration));
        });
        _openedAppSubscription = FirebaseMessaging.onMessageOpenedApp.listen(
          (message) => _routeMessage(message, router),
        );
        _foregroundSubscription = FirebaseMessaging.onMessage.listen((message) {
          if (!_isForCurrentUser(message.data)) return;
          if (_dataString(message.data, 'type') == 'message') {
            unawaited(_playMessageSound());
          }
          debugPrint(
            '[NotificationService] Foreground message received: '
            '${message.notification?.title ?? 'data message'}',
          );
        });
      } catch (_) {
        debugPrint('[NotificationService] Messaging is unavailable');
      }
    }

    await _updateActiveUser(_auth.currentUser?.uid);
  }

  Future<void> _updateActiveUser(String? uid) async {
    if (uid == _activeUid) return;

    await _desktopConversationSubscription?.cancel();
    _desktopConversationSubscription = null;
    _desktopConversationMessageTimes.clear();
    _desktopConversationSnapshotSeeded = false;
    _sessionGeneration++;
    _activeUid = uid;
    _registeredToken = null;
    _initialMessageChecked = false;
    if (uid == null) return;

    if (_usesDesktopConversationListener) {
      _watchDesktopIncomingMessages(uid, _sessionGeneration);
    }
    if (!_supportsMessaging) return;

    await _initializeSession(uid, _sessionGeneration);
  }

  void _watchDesktopIncomingMessages(String uid, int generation) {
    try {
      _desktopConversationSubscription = FirebaseFirestore.instance
          .collection('conversations')
          .where('participants', arrayContains: uid)
          .snapshots(includeMetadataChanges: true)
          .listen(
        (snapshot) {
          if (!_isCurrentSession(uid, generation) ||
              snapshot.metadata.isFromCache) {
            return;
          }

          if (!_desktopConversationSnapshotSeeded) {
            for (final conversation in snapshot.docs) {
              _desktopConversationMessageTimes[conversation.id] =
                  conversation.data()['lastMessageTime']?.toString() ?? '';
            }
            _desktopConversationSnapshotSeeded = true;
            return;
          }

          for (final conversation in snapshot.docs) {
            final data = conversation.data();
            final messageTime = data['lastMessageTime']?.toString() ?? '';
            final previousTime =
                _desktopConversationMessageTimes[conversation.id];
            _desktopConversationMessageTimes[conversation.id] = messageTime;
            if (messageTime.isNotEmpty &&
                previousTime != messageTime &&
                data['lastMessageSenderUid'] != uid) {
              unawaited(_playMessageSound());
            }
          }
        },
        onError: (Object error) {
          debugPrint(
            '[NotificationService] Desktop message listener unavailable '
            '(${error.runtimeType})',
          );
        },
      );
    } catch (error) {
      debugPrint(
        '[NotificationService] Desktop message listener unavailable '
        '(${error.runtimeType})',
      );
    }
  }

  Future<void> _playMessageSound() async {
    try {
      final player = _messageSoundPlayer ??= AudioPlayer();
      _messageSoundReady ??= _loadMessageSound(player);
      await _messageSoundReady;
      await player.seek(Duration.zero);
      await player.play();
    } catch (error) {
      debugPrint(
        '[NotificationService] Message sound unavailable '
        '(${error.runtimeType})',
      );
    }
  }

  Future<void> _loadMessageSound(AudioPlayer player) async {
    await player.setAsset('assets/sounds/message_notification.wav');
  }

  Future<void> _initializeSession(String uid, int generation) async {
    try {
      await _handleInitialMessage(uid, generation);
      if (!_isCurrentSession(uid, generation)) return;

      final profileReady = await _repository.waitForUserDocument(uid);
      if (!profileReady || !_isCurrentSession(uid, generation)) return;

      await _ensurePermissionAndToken(uid, generation);
    } catch (error) {
      if (_isCurrentSession(uid, generation)) {
        // Do not log tokens or message contents in plugin exceptions.
        debugPrint(
          '[NotificationService] Initialization failed '
          '(${error.runtimeType})',
        );
      }
    }
  }

  Future<void> _ensurePermissionAndToken(String uid, int generation) async {
    if (kIsWeb && !await _messaging.isSupported()) return;

    var settings = await _messaging.getNotificationSettings();
    if (settings.authorizationStatus == AuthorizationStatus.notDetermined) {
      settings = await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
    }

    if (!_isCurrentSession(uid, generation)) return;

    if (!_isAuthorized(settings)) {
      await _removeTokenForDeniedPermission(uid, generation);
      return;
    }

    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.macOS)) {
      try {
        await _messaging.setForegroundNotificationPresentationOptions(
          alert: true,
          badge: true,
          sound: false,
        );
      } catch (_) {
        // Token registration can continue if presentation options fail.
      }
    }

    final token = await _readToken();
    if (token == null || !_isCurrentSession(uid, generation)) return;
    await _persistToken(uid, token, generation);
  }

  bool _isAuthorized(NotificationSettings settings) {
    return settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;
  }

  Future<String?> _readToken() async {
    if (kIsWeb) {
      if (_webVapidKey.isEmpty) {
        debugPrint(
          '[NotificationService] Web token registration requires '
          'FCM_WEB_VAPID_KEY',
        );
        return null;
      }
      return _messaging.getToken(vapidKey: _webVapidKey);
    }
    return _messaging.getToken();
  }

  Future<void> _persistToken(
    String uid,
    String token,
    int generation,
  ) async {
    if (token.isEmpty) return;

    await _enqueueTokenWrite(() async {
      if (!_isCurrentSession(uid, generation)) return;
      await _repository.saveFcmToken(uid, token);
      if (_isCurrentSession(uid, generation)) {
        _registeredToken = token;
      }
    });
  }

  Future<void> _removeTokenForDeniedPermission(
    String uid,
    int generation,
  ) async {
    String? token = _registeredToken;
    try {
      token ??= await _readToken();
    } catch (_) {
      return;
    }
    if (token == null) return;
    final tokenToDelete = token;

    await _enqueueTokenWrite(() async {
      if (!_isCurrentSession(uid, generation)) return;
      try {
        await _repository.deleteFcmToken(uid, tokenToDelete);
      } finally {
        if (_isCurrentSession(uid, generation)) {
          try {
            await _messaging.deleteToken();
          } catch (_) {
            // The Firestore deletion above still prevents future sends.
          }
          _registeredToken = null;
        }
      }
    });
  }

  /// Called by AuthRepository before it clears the authenticated session, so
  /// Firestore security rules still permit deletion from this user's document.
  Future<void> deleteTokenForCurrentUser() async {
    if (!_supportsMessaging) return;

    final uid = _auth.currentUser?.uid;
    if (uid == null) return;

    _sessionGeneration++;
    _activeUid = null;
    _initialMessageChecked = false;

    String? token = _registeredToken;
    try {
      token ??= await _readToken();
    } catch (_) {
      // A previously registered token is still enough for cleanup.
    }
    _registeredToken = null;
    if (token == null) return;
    final tokenToDelete = token;

    await _enqueueTokenWrite(() async {
      try {
        await _repository.deleteFcmToken(uid, tokenToDelete);
      } finally {
        if (_auth.currentUser?.uid == uid) {
          try {
            await _messaging.deleteToken();
          } catch (_) {
            // Invalidating the local FCM token is best effort.
          }
        }
      }
    });
  }

  Future<void> _enqueueTokenWrite(Future<void> Function() operation) {
    final result =
        _tokenWrites.then((_) => operation()).catchError((Object error) {
      debugPrint(
        '[NotificationService] Token update failed '
        '(${error.runtimeType})',
      );
    });
    _tokenWrites = result;
    return result;
  }

  bool _isCurrentSession(String uid, int generation) {
    return _activeUid == uid &&
        _sessionGeneration == generation &&
        _auth.currentUser?.uid == uid;
  }

  Future<void> _handleInitialMessage(String uid, int generation) async {
    final router = _router;
    if (kIsWeb || router == null || _initialMessageChecked) return;
    _initialMessageChecked = true;

    try {
      final message = await _messaging.getInitialMessage();
      if (message != null && _isCurrentSession(uid, generation)) {
        _routeMessage(message, router);
      }
    } catch (_) {
      debugPrint('[NotificationService] Initial message unavailable');
    }
  }

  void _routeMessage(RemoteMessage message, GoRouter router) {
    if (_isForCurrentUser(message.data)) {
      _routeData(message.data, router);
    }
  }

  void _routeWebLaunch(GoRouter router) {
    final uri = router.routerDelegate.currentConfiguration.uri;
    final type = uri.queryParameters['type'];
    final targetId = uri.queryParameters['targetId'];
    if (type == null || targetId == null) return;

    _routeData(Map<String, dynamic>.from(uri.queryParameters), router);
  }

  bool _isForCurrentUser(Map<String, dynamic> data) {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return false;
    final recipientUid = _dataString(data, 'recipientUid');
    return recipientUid.isEmpty || recipientUid == uid;
  }

  void _routeData(Map<String, dynamic> data, GoRouter router) {
    if (!_isForCurrentUser(data)) return;

    final type = _dataString(data, 'type');
    final targetId = _pathSegment(_dataString(data, 'targetId'));

    // Notifications written with an explicit client route (new post/reel,
    // shop/market events, missed calls) open that route directly.
    final targetPath = _dataString(data, 'targetPath');
    if (targetPath.startsWith('/') && !targetPath.contains('\\')) {
      router.go(targetPath);
      return;
    }

    if (type.isEmpty || targetId == null) {
      router.go('/notifications');
      return;
    }

    switch (type) {
      case 'message':
        router.go(
          '/messaging/chat/$targetId',
          extra: {
            'targetUid': _dataString(data, 'senderUid'),
            'targetName': _dataString(data, 'senderDisplayName').isNotEmpty
                ? _dataString(data, 'senderDisplayName')
                : 'Chat',
            'targetPhotoUrl': _optionalDataString(data, 'senderPhotoUrl'),
          },
        );
      case 'incoming_call':
        final callerUid = _dataString(data, 'callerUid');
        if (callerUid.isEmpty) {
          router.go('/notifications');
          return;
        }
        router.go(
          '/call/$targetId',
          extra: {
            'targetUid': callerUid,
            'targetName': _dataString(data, 'callerName').isNotEmpty
                ? _dataString(data, 'callerName')
                : 'Caller',
            'targetPhotoUrl': _optionalDataString(data, 'callerPhotoUrl'),
            'isVideo': _boolData(data, 'isVideo'),
            'isIncoming': true,
          },
        );
      case 'follow':
      case 'follower':
        router.go('/profile/$targetId');
      case 'like':
      case 'comment':
      case 'repost':
      case 'mention':
        router.go('/post/$targetId');
      case 'liveInvite':
      case 'live':
        router.go('/live/$targetId');
      default:
        router.go('/notifications');
    }
  }

  String _dataString(Map<String, dynamic> data, String key) {
    final value = data[key];
    return value is String ? value : '';
  }

  String? _optionalDataString(Map<String, dynamic> data, String key) {
    final value = _dataString(data, key);
    return value.isEmpty ? null : value;
  }

  bool _boolData(Map<String, dynamic> data, String key) {
    final value = data[key];
    if (value is bool) return value;
    return value is String && value.toLowerCase() == 'true';
  }

  String? _pathSegment(String value) {
    if (value.isEmpty || value.contains('/') || value.contains('\\')) {
      return null;
    }
    return Uri.encodeComponent(value);
  }

  void dispose() {
    _authSubscription?.cancel();
    _tokenRefreshSubscription?.cancel();
    _openedAppSubscription?.cancel();
    _foregroundSubscription?.cancel();
    _desktopConversationSubscription?.cancel();
    _messageSoundPlayer?.dispose();
    _sessionGeneration++;
    _activeUid = null;
    _registeredToken = null;
    _started = false;
    _router = null;
  }
}
