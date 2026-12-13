# Profile Settings Feature

## Overview

This feature implements the **Profile Settings** screen for the Postgram social networking app, allowing users to manage their profile privacy, information, social interactions, and account settings.

## Screens

### ProfileSettingsScreen
Main screen displaying all profile settings organized into sections:

1. **Profile Visibility** - Control who can see your profile and posts
2. **Profile Information** - Update your profile details and media
3. **Social Controls** - Manage who can interact with you
4. **Content** - Manage the content displayed on your profile
5. **Account** - Manage account settings and information

## Directory Structure

```
lib/features/profile/screens/settings/
├── README.md                    # This file
├── profile_settings_screen.dart  # Main profile settings screen
└── settings.dart                 # Exports (to be created)
```

## Settings Sections

### 1. Profile Visibility
Manage who can see your profile and posts:
- **Public or Private Account**: Choose between public and private account
  - Private: Only approved followers can see your posts
- **Profile discovery**: Control who can find your profile

### 2. Profile Information
Update your profile details and media:
- **Edit profile**: Change name, username, bio and more
- **Profile photo**: Add or change your profile picture
- **Cover photo**: Add or change your cover image

### 3. Social Controls
Manage who can interact with you:
- **Follow permissions**: Who can follow you and see your followers
- **Mention permissions**: Who can mention you in posts and comments
- **Tagging permissions**: Who can tag you in posts

### 4. Content
Manage the content on your profile:
- **Pinned posts**: Manage posts pinned to your profile
- **Profile display preferences**: Choose what others see on your profile

### 5. Account
Manage your account settings and information:
- **Verification information**: Verify your identity for a verified badge
- **Profile sharing**: Allow others to share your profile
- **Profile link**: View and share your Postgram profile link

## Design System Compliance

All components use the Postgram design system:
- **Colors**: `PostgramColors.primaryViolet`, `PostgramColors.primaryLight`, etc.
- **Typography**: `PostgramTypography`
- **Spacing**: `PostgramSpacing`
- **Borders**: `PostgramBorders`
- **Icons**: Material Icons with Postgram sizing

## Usage

### Navigate to Profile Settings
```dart
context.go('/profile/settings');
```

### Settings Item Structure
Each settings section contains:
- Section header with icon, title, and subtitle
- List of settings items with icon, title, subtitle, and trailing arrow
- Container with rounded corners and subtle border

### Customizing Settings
To add a new settings section:

```dart
_buildSettingsSection(
  context: context,
  icon: Icons.new_section_icon,
  title: 'New Section',
  subtitle: 'Description of new section',
  items: [
    SettingsItem(
      icon: Icons.setting_icon,
      title: 'Setting Title',
      subtitle: 'Setting description',
      route: '/settings/new-setting',
    ),
  ],
)
```

## Routes

- `/profile/settings` - Main ProfileSettingsScreen
- `/edit-profile` - Edit profile screen
- `/settings/profile/visibility` - Profile visibility settings
- `/settings/profile/discovery` - Profile discovery settings
- `/settings/profile/photo` - Profile photo settings
- `/settings/profile/cover` - Cover photo settings
- `/settings/profile/follow-permissions` - Follow permissions
- `/settings/profile/mention-permissions` - Mention permissions
- `/settings/profile/tagging-permissions` - Tagging permissions
- `/settings/profile/pinned-posts` - Pinned posts management
- `/settings/profile/display-preferences` - Display preferences
- `/settings/profile/verification` - Verification settings
- `/settings/profile/sharing` - Sharing settings
- `/settings/profile/link` - Profile link settings

## Technical Details

### Screen Structure
- App Bar with back button and title
- Scrollable SingleChildScrollView with settings sections
- Each section is a Container with rounded corners
- Section header with icon, title, subtitle
- Settings items with icon (in purple circle), title, subtitle, trailing arrow
- Bottom navigation bar with active Profile tab

### Icon Styling
- Section icons: Secondary text color, medium size
- Item icons: Primary violet color, in primaryLight background, medium size
- All icons use Material Icons

### Color Scheme
- Primary: Violet (#6425ED)
- Surface: White or dark surface based on theme
- Background: Light background or dark background based on theme
- Border: Subtle border color based on theme
- Text: Primary, secondary, muted based on theme

## Future Enhancements

- [ ] Toggle switches for boolean settings
- [ ] Value indicators for current settings
- [ ] Search functionality for settings
- [ ] Settings persistence
- [ ] Real-time updates to UI based on settings changes
- [ ] Dark mode optimization
- [ ] Localization support
