# Sessions Management Feature

## Overview

The Sessions Management feature stores Postgram sign-in records per app installation. These records are private to the account owner. They are metadata and do not provide remote Firebase Auth token revocation.

## Features

### Core Features
- ✅ **Session Records**: View owner-scoped records created on sign-in and restored auth state
- ✅ **Session Details**: View the stored platform, timestamps, and metadata flags
- ✅ **Record Status**: Mark a record ended; the remote Firebase Auth session may remain signed in
- ✅ **Filtering and Sorting**: Filter and sort the stored records
- ✅ **Expired Record Cleanup**: Delete records whose stored expiration has passed
- ⚠️ **Trusted Flag**: Metadata only; it does not bypass 2FA
- ⚠️ **Timeout and Notifications**: Not implemented or enforced

### Screens
1. **Sessions List Screen** (`sessions_list_screen.dart`): Main screen listing all sessions with filtering and sorting
2. **Session Detail Screen** (`session_detail_screen.dart`): Detailed information about a specific session
3. **Sessions Statistics Screen** (`sessions_statistics_screen.dart`): Statistics and analytics about sessions
4. **Sessions Settings Screen** (`sessions_settings_screen.dart`): Configuration options for session management

### Widgets
1. **SessionsAppBar** (`session_app_bar.dart`): Custom app bar with search functionality
2. **SessionCard** (`session_card.dart`): Card component for displaying session information
3. **SessionsFilterChips** (`sessions_filter_chips.dart`): Filter chips for filtering sessions
4. **SessionStatisticsCard** (`session_statistics_card.dart`): Statistics overview card

### Architecture

```
sessions_management/
├── cubits/
│   ├── sessions_cubit.dart       # Business logic
│   └── sessions_state.dart       # State definitions
├── models/
│   └── session_model.dart        # Data models
├── repositories/
│   └── sessions_repository.dart  # Data layer
├── services/
│   └── sessions_service.dart     # Service layer
├── screens/
│   ├── sessions_list_screen.dart
│   ├── session_detail_screen.dart
│   ├── sessions_statistics_screen.dart
│   └── sessions_settings_screen.dart
├── widgets/
│   ├── session_app_bar.dart
│   ├── session_card.dart
│   ├── sessions_filter_chips.dart
│   └── session_statistics_card.dart
├── sessions_management.dart      # Barrel file
└── README.md
```

## Implementation

### 1. Add Routes

```dart
// In your app router configuration
routes: {
  '/settings/sessions': (context) => const SessionsListScreen(),
  '/settings/sessions/detail': (context) => const SessionDetailScreen(),
  '/settings/sessions/statistics': (context) => const SessionsStatisticsScreen(),
  '/settings/sessions/settings': (context) => const SessionsSettingsScreen(),
}
```

### 2. Initialize Firebase

Ensure Firebase is properly initialized in your app:

```dart
// In main.dart
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const MyApp());
}
```

### 3. Create and Track Sessions

```dart
// AuthRepository records sign-in activity for the current app installation.
// Firebase Auth tokens are never written to the session document.
```

### 4. Manage Sessions

```dart
// Get all sessions
final sessions = await sessionsService.getAllSessions();

// End the stored record only; this does not log out a remote Firebase device.
await sessionsService.revokeSession(sessionId);

// Mark all other stored records ended; remote devices may remain signed in.
await sessionsService.signOutFromAllOtherDevices();

// Store metadata only; login and 2FA do not read this flag.
await sessionsService.trustCurrentDevice();
```

## Security Considerations

1. **Authentication**: Ensure proper authentication before managing sessions
2. **Authorization**: Verify user owns the session before allowing management
3. Firebase access/refresh tokens must never be stored in these records.
4. Remote sign-out requires a trusted server-side Firebase Auth revocation flow; it is not provided by this client feature.
5. Old credential-bearing session documents need migration or deletion.

## Dependencies

- `flutter_bloc`: State management
- `cloud_firestore`: Firebase Firestore
- `firebase_auth`: Firebase Authentication
- `equatable`: For state comparison
- `intl`: For date formatting (optional)

## Testing

### Manual Testing Checklist

- [ ] Exercise owner-only read/write and legacy-token cleanup with a signed-in emulator account
- [ ] Verify a local sign-out marks only this app installation's record ended
- [ ] Verify a different user cannot read or update the record
- [ ] Compare the device list with `UIUX/b (33).png` at mobile widths
- [ ] Implement and verify the inactivity-expiry flow represented by `UIUX/a (50).jpeg`

### Automated Testing

Run the following commands:

```bash
flutter analyze
flutter test
```

## Future Enhancements

1. **Session Activity History**: Track and display session activity history
2. **IP Geolocation**: Show location information for sessions
3. **Session Notifications**: Send notifications for new sessions or security events
4. **Session Backup**: Backup and restore sessions
5. **Multi-user Management**: Allow admins to manage user sessions
6. **Session Analytics**: Advanced analytics and visualization
7. **Biometric Authentication**: Integrate with device biometrics

## License

This feature is part of the Postgram application and follows the same license terms.

## Contributing

Please follow the existing code style and architecture patterns when contributing to this feature.

---

**Note**: This feature requires Firebase to be properly configured in your project. Make sure all Firebase services (Authentication, Firestore) are enabled.
