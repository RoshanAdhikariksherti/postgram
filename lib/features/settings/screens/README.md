# Settings Feature

## Overview

This feature implements the main Settings screen and Logout confirmation dialog for the Postgram social networking app.

## Screens

### SettingsScreen
Main settings screen that displays a list of settings options:
- Account
- Notifications
- Privacy
- Help
- Logout

### LogoutConfirmationDialog
Modal dialog shown when user taps on Logout:
- Logout icon (door with arrow)
- Title: "Log Out?"
- Message: "Are you sure you want to log out of your Postgram account?"
- Action buttons: Log Out (primary purple) and Cancel (outlined)

## Directory Structure

```
lib/features/settings/screens/
├── README.md
├── settings_screen.dart        # Main settings screen
├── account_settings_screen.dart # Detailed account settings
├── feed_preferences_screen.dart # Feed preferences
└── dialogs/
    ├── dialogs.dart             # Dialog exports
    └── logout_confirmation_dialog.dart # Logout dialog
```

## Components

### SettingsScreen
- **App Bar**: Centered "Settings" title
- **Settings List**: Container-based list items with icons and trailing arrows
- **Logout Item**: Special item with red icon and no arrow (triggers dialog)
- **Bottom Navigation**: Home, Explore, Create, Notifications, Profile

### LogoutConfirmationDialog
- **Icon**: Door with arrow in a light purple circle
- **Title**: "Log Out?" (bold, centered)
- **Message**: Confirmation message (centered)
- **Buttons**: Two pill-shaped buttons
  - Log Out: Primary purple, filled
  - Cancel: Purple border, white fill

## Usage

### Navigate to Settings
```dart
context.go('/settings');
```

### Navigate to Account Settings
```dart
context.go('/settings/account');
```

### Show Logout Dialog
```dart
// From SettingsScreen
_showLogoutDialog(context);

// Or directly
showLogoutConfirmationDialog(context).then((loggedOut) {
  if (loggedOut == true) {
    context.go('/login');
  }
});
```

## Design System Compliance

All components use the Postgram design system:
- **Colors**: `PostgramColors.primaryViolet`, `PostgramColors.error`, `PostgramColors.whiteSurface`
- **Typography**: `PostgramTypography`
- **Spacing**: `PostgramSpacing`
- **Borders**: `PostgramBorders`
- **Icons**: Material Icons with Postgram sizing

## Routes

- `/settings` - Main SettingsScreen
- `/settings/account` - AccountSettingsScreen
- `/settings/feed-preferences` - FeedPreferencesScreen
- `/settings/notifications` - Notifications settings
- `/settings/privacy` - Privacy settings
- `/settings/help` - Help settings

## State Management

- Uses Riverpod for authentication state
- Logout triggers authRepository.signOut()
- After logout, redirects to `/login`

## Technical Details

### Dialog Dimensions
- Max width: 360px
- Max height: 280px
- Icon size: 64px in 64px circle
- Button height: 44px
- Border radius: Large (16px)

### Settings Item
- Container with subtle border
- Leading icon (24px)
- Title text (medium weight)
- Trailing arrow for navigation items
- No arrow for action items (like logout)
