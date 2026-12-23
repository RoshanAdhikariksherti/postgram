import 'package:flutter/foundation.dart';

class AppConstants {
  static const String appName = 'POSTGRAM';
  static const String appVersion = '1.0.0';

  // Set these at build time to infrastructure operated by the deployment.
  static const String defaultSignalingUrl = String.fromEnvironment(
      'SIGNALING_URL',
      defaultValue: '');
  /// Base URL of the Postgram REST backend (backend/ folder): GIF search and
  /// link previews. Build with --dart-define=POSTGRAM_API_URL=https://...
  static const String postgramApiUrl = String.fromEnvironment(
      'POSTGRAM_API_URL',
      defaultValue: 'http://localhost:3100');
  static const String stunUrl = String.fromEnvironment('STUN_URL');
  static const String turnUrl = String.fromEnvironment('TURN_URL');
  static const String turnUsername = String.fromEnvironment('TURN_USERNAME');
  static const String turnCredential =
      String.fromEnvironment('TURN_CREDENTIAL');
  /// Explicit opt-in required to allow public fallback TURN relays in release
  /// builds. Production deployments must configure TURN_URL or fetch ephemeral
  /// credentials from /api/turn/credentials on the signaling server.
  static const bool allowPublicTurnFallback = bool.fromEnvironment(
      'ALLOW_PUBLIC_TURN_FALLBACK',
      defaultValue: false);
  /// A public STUN server keeps direct peer connections working across
  /// networks when no deployment-specific STUN is configured.
  static const String _fallbackStunUrl = 'stun:stun.l.google.com:19302';

  /// Free public TURN relay (Open Relay Project, metered TURN) used only in
  /// debug/dev builds (or when ALLOW_PUBLIC_TURN_FALLBACK=true is passed).
  /// Never relied upon silently in production release builds.
  static const String _fallbackTurnUrl = 'turn:openrelay.metered.ca:80';
  static const String _fallbackTurnUrlAlt = 'turn:openrelay.metered.ca:443';
  static const String _fallbackTurnUsername = 'openrelayproject';
  static const String _fallbackTurnCredential = 'openrelayproject';

  static bool get _shouldUsePublicTurnFallback =>
      !kReleaseMode || allowPublicTurnFallback;

  static List<Map<String, dynamic>> get defaultIceServers => [
        {'urls': stunUrl.isNotEmpty ? stunUrl : _fallbackStunUrl},
        if (stunUrl.isEmpty) {'urls': 'stun:stun1.l.google.com:19302'},
        if (stunUrl.isEmpty) {'urls': 'stun:stun2.l.google.com:19302'},
        // Deployment-configured TURN (prefer ephemeral creds via TurnCredentialsService).
        if (turnUrl.isNotEmpty)
          {
            'urls': turnUrl,
            'username': turnUsername,
            'credential': turnCredential,
          },
        if (turnUrl.isEmpty && _shouldUsePublicTurnFallback) ...[
          {
            'urls': _fallbackTurnUrl,
            'username': _fallbackTurnUsername,
            'credential': _fallbackTurnCredential,
          },
          {
            'urls': _fallbackTurnUrlAlt,
            'username': _fallbackTurnUsername,
            'credential': _fallbackTurnCredential,
          },
          {
            'urls': 'turn:openrelay.metered.ca:443?transport=tcp',
            'username': _fallbackTurnUsername,
            'credential': _fallbackTurnCredential,
          },
        ],
      ];

  // Pagination limits
  static const int postsPerPage = 15;
  static const int messagesPerPage = 30;
  static const int usersPerPage = 20;

  // Story expiration (24 hours)
  static const int storyDurationHours = 24;

  // Collections in Cloud Firestore
  static const String usersCollection = 'users';
  static const String postsCollection = 'posts';
  static const String commentsCollection = 'comments';
  static const String followsCollection = 'follows';
  static const String followRequestsCollection = 'follow_requests';
  static const String conversationsCollection = 'conversations';
  static const String messagesCollection = 'messages';
  static const String groupsCollection = 'groups';
  static const String channelsCollection = 'channels';
  static const String communitiesCollection = 'communities';
  static const String storiesCollection = 'stories';
  static const String notesCollection = 'notes';
  static const String callsCollection = 'calls';
  static const String notificationsCollection = 'notifications';
  static const String bookmarksCollection = 'bookmarks';
  static const String hashtagsCollection = 'hashtags';
  static const String blocksCollection = 'blocks';
  static const String reportsCollection = 'reports';
  static const String likesCollection = 'likes';

  // ── Test / demo account ──────────────────────────────────────────────────
  // Used by the debug-only "Use test account" button on the login screen and
  // by scripts/create_test_account.sh + scripts/seed_test_data.mjs.
  static const String testAccountEmail = 'test@postgram.com';
  static const String testAccountPassword = '12345678';
  static const String testAccountUsername = 'testgram';
  static const String testAccountDisplayName = 'Postgram Test Account';

  // ── Firebase Emulator Suite (debug testing) ──────────────────────────────
  // Run the app with:
  //   flutter run --dart-define=USE_FIREBASE_EMULATOR=true
  // and start emulators with: firebase emulators:start
  static const bool useFirebaseEmulator = bool.fromEnvironment(
    'USE_FIREBASE_EMULATOR',
    defaultValue: false,
  );
  static const String emulatorHost = String.fromEnvironment(
    'FIREBASE_EMULATOR_HOST',
    defaultValue: 'localhost',
  );
  static const int authEmulatorPort = 9099;
  // 8080 is taken by XAMPP/Tomcat on dev machines, so the Firestore
  // emulator uses 8081 (see firebase.json).
  static const int firestoreEmulatorPort = 8081;
}
