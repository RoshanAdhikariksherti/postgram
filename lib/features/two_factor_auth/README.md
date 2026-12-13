# Two-Factor Authentication (2FA) Feature

## Overview

The 2FA feature adds an extra layer of security to Postgram by requiring users to verify their identity using a second method in addition to their password. This feature supports multiple verification methods including authenticator apps, SMS, and email.

## Features

### Core Features
- ✅ **Multiple Verification Methods**: Support for authenticator apps, SMS, and email
- ✅ **Backup Codes**: Generate and manage backup codes for account recovery
- ✅ **Trusted Devices**: Remember trusted devices for 30 days
- ✅ **Disable/Enable**: Allow users to enable or disable 2FA
- ✅ **Change Method**: Allow users to switch between verification methods
- ✅ **Secure Storage**: All 2FA secrets are securely stored in Firebase

### Screens
1. **Setup Screen** (`two_factor_setup_screen.dart`): Choose verification method and complete setup
2. **Verify Screen** (`two_factor_verify_screen.dart`): Enter verification code to complete setup
3. **Backup Codes Screen** (`two_factor_backup_codes_screen.dart`): View and manage backup codes
4. **Manage Screen** (`two_factor_manage_screen.dart`): Manage all 2FA settings

### Widgets
1. **TwoFactorAppBar** (`two_factor_app_bar.dart`): Custom app bar with step indicator
2. **TwoFactorStatusCard** (`two_factor_status_card.dart`): Display 2FA status and information
3. **TwoFactorMethodSelector** (`two_factor_method_selector.dart`): Method selection interface

### Architecture

```
features/two_factor_auth/
├── cubits/
│   └── two_factor_auth_cubit.dart      # Business logic
├── models/
│   └── two_factor_auth_model.dart      # Data models
├── repositories/
│   └── two_factor_auth_repository.dart # Data layer
├── services/
│   └── two_factor_auth_service.dart    # Service layer
├── screens/
│   ├── two_factor_setup_screen.dart
│   ├── two_factor_verify_screen.dart
│   ├── two_factor_backup_codes_screen.dart
│   └── two_factor_manage_screen.dart
├── widgets/
│   ├── two_factor_app_bar.dart
│   ├── two_factor_status_card.dart
│   └── two_factor_method_selector.dart
├── two_factor_auth.dart                # Barrel file
└── README.md
```

## Implementation

### 1. Add Routes

```dart
// In your app router configuration
routes: {
  '/settings/two-factor/setup': (context) => const TwoFactorSetupScreen(),
  '/settings/two-factor/verify': (context) => const TwoFactorVerifyScreen(),
  '/settings/two-factor/backup-codes': (context) => const TwoFactorBackupCodesScreen(),
  '/settings/two-factor/manage': (context) => const TwoFactorManageScreen(),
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

### 3. Integrate with Authentication

Use the 2FA cubit to check if 2FA is enabled during login:

```dart
// After successful password authentication
final twoFactorAuth = await TwoFactorAuthRepository().getTwoFactorAuth(userId);
if (twoFactorAuth?.enabled == true) {
  // Navigate to 2FA verification
  Navigator.pushNamed(context, '/settings/two-factor/verify');
} else {
  // Proceed to home
  Navigator.pushNamed(context, '/home');
}
```

## Security Considerations

1. **Rate Limiting**: Implement rate limiting on verification attempts
2. **Secure Storage**: All secrets are encrypted in Firebase
3. **Backup Codes**: Each code can only be used once
4. **Session Management**: Clear 2FA state on logout
5. **Trusted Devices**: Use Firebase tokens to identify trusted devices

## Dependencies

- `flutter_bloc`: State management
- `cloud_firestore`: Firebase Firestore
- `firebase_auth`: Firebase Authentication
- `flutter_secure_storage`: Secure storage for secrets (optional)
- `qr_flutter`: QR code generation for authenticator setup

## Testing

### Manual Testing Checklist

- [ ] Enable 2FA with authenticator app
- [ ] Enable 2FA with SMS
- [ ] Enable 2FA with email
- [ ] Generate backup codes
- [ ] Use backup code for verification
- [ ] Change verification method
- [ ] Disable 2FA
- [ ] Trust device and verify it doesn't ask for 2FA
- [ ] Verify 2FA is required after logout

### Automated Testing

Run the following commands:

```bash
flutter analyze
flutter test
```

## Future Enhancements

1. **Biometric Authentication**: Add fingerprint/face ID as a method
2. **Push Notifications**: Add push-based verification
3. **Multi-device Sync**: Sync 2FA settings across devices
4. **Recovery Options**: Add more recovery options
5. **Audit Log**: Track 2FA-related activities

## License

This feature is part of the Postgram application and follows the same license terms.

## Contributing

Please follow the existing code style and architecture patterns when contributing to this feature.

---

**Note**: This feature requires Firebase to be properly configured in your project. Make sure all Firebase services (Authentication, Firestore) are enabled.
