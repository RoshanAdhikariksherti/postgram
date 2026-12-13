class AppConstants {
  static const String appName = 'POSTGRAM';
  static const String appVersion = '1.0.0';

  // Set these at build time to infrastructure operated by the deployment.
  static const String defaultSignalingUrl = String.fromEnvironment(
      'SIGNALING_URL',
      defaultValue: 'http://localhost:3000');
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
  /// A public STUN server keeps direct peer connections working across
  /// networks when no deployment-specific STUN is configured; TURN stays opt-in.
  static const String _fallbackStunUrl = 'stun:stun.l.google.com:19302';

  static List<Map<String, String>> get defaultIceServers => [
        {'urls': stunUrl.isNotEmpty ? stunUrl : _fallbackStunUrl},
        if (turnUrl.isNotEmpty)
          {
            'urls': turnUrl,
            'username': turnUsername,
            'credential': turnCredential,
          },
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
  static const String pollVotesCollection = 'poll_votes';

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
