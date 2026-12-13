# Drafts Feature

## Overview

This feature implements the **Drafts** screen for the Postgram social networking app, allowing users to view, manage, and organize their saved post drafts.

## Screens

### DraftsScreen
Main screen for viewing and managing drafts with the following components:

1. **App Bar**: Back button, "Drafts" title, Sort button, Select button
2. **Search Bar**: Search drafts by content
3. **Draft Cards**: List of drafts with user info, content, media, status
4. **Empty State**: Illustrated empty state with "No drafts yet" message and Create Post button
5. **Draft Actions**: Edit Draft, Delete Draft
6. **Select Mode**: Bulk select and delete drafts
7. **Sort Options**: Recent, Oldest, A-Z, With Media
8. **Bottom Navigation**: Home, Explore, Create, Messages, Profile

## Directory Structure

```
lib/features/drafts/
├── README.md                    # This file
├── drafts.dart                  # Feature exports
├── models/
│   └── draft_model.dart          # DraftModel, DraftStatus, DraftSortOption
└── repositories/
    └── draft_repository.dart    # DraftRepository
└── screens/
    └── drafts_screen.dart        # Main drafts screen
```

## Models

### DraftModel
Represents a saved post draft with:
- `id` - Unique draft ID
- `uid` - User ID
- `username` - User's username
- `displayName` - User's display name
- `photoUrl` - User's profile photo URL
- `content` - Draft content text
- `location` - Optional location tag
- `mediaUrls` - List of media URLs
- `hashtags` - List of hashtags
- `mentions` - List of mentions
- `status` - DraftStatus (saving, saved, error)
- `createdAt` - Creation timestamp
- `updatedAt` - Last update timestamp
- `isVerified` - Whether user is verified

### DraftStatus (Enum)
- `saving` - Currently saving
- `saved` - Successfully saved
- `error` - Error occurred

Each status has:
- Display name
- Color
- Icon

### DraftSortOption (Enum)
- `recent` - Most recently updated first
- `oldest` - Oldest first
- `alphabetical` - Alphabetical by content
- `mediaFirst` - Drafts with media first

## Features

### Draft Management
- View all drafts for current user
- Search drafts by content
- Sort drafts by different criteria
- Select multiple drafts for bulk actions
- Edit existing drafts
- Delete single or multiple drafts

### Draft Cards
Each draft card displays:
- User avatar and info (name, username, verified badge)
- Draft content preview (max 3 lines)
- Location tag (if present)
- Media preview with count
- Status indicator (Saving..., Saved, Error)
- Last edited timestamp
- Action buttons (Edit, Delete)

### Select Mode
- Tap Select button to enter select mode
- Checkbox appears on each draft card
- Select multiple drafts
- Bulk delete selected drafts
- Cancel to exit select mode

### Sort Options
- Recent: Newest first
- Oldest: Oldest first
- A-Z: Alphabetical order
- With Media: Drafts with media first

### Empty State
- Shopping bag illustration
- "No drafts yet" title
- "Start creating and save your drafts here." subtitle
- "+ Create Post" button

## Design System Compliance

All components use the Postgram design system:
- **Colors**: `PostgramColors.primaryViolet`, `PostgramColors.primaryLight`, `PostgramColors.error`, etc.
- **Typography**: `PostgramTypography`
- **Spacing**: `PostgramSpacing`
- **Borders**: `PostgramBorders`
- **Icons**: Material Icons with Postgram sizing

## Usage

### Navigate to Drafts
```dart
context.go('/drafts');
```

### Load Drafts
```dart
final drafts = await ref.read(draftRepositoryProvider).getUserDrafts(user.uid);
```

### Save a Draft
```dart
final draft = DraftModel(
  uid: user.uid,
  username: user.username,
  displayName: user.displayName,
  content: 'My draft content',
  createdAt: DateTime.now(),
  updatedAt: DateTime.now(),
);

final savedDraft = await ref.read(draftRepositoryProvider).saveDraft(draft);
```

### Delete a Draft
```dart
await ref.read(draftRepositoryProvider).deleteDraft(user.uid, draftId);
```

### Search Drafts
```dart
final results = await ref.read(draftRepositoryProvider).searchDrafts(user.uid, 'search query');
```

### Sort Drafts
```dart
final sorted = ref.read(draftRepositoryProvider).sortDrafts(
  drafts,
  DraftSortOption.recent,
);
```

## Routes

- `/drafts` - Main DraftsScreen
- `/create-post` - Create post (navigated from empty state and Edit Draft)

## Sample Data

The screen is designed to work with real data from Firestore. Sample drafts from the image:

1. **Alex Chen** (@alexchen)
   - Content: "Just finished an amazing hike at sunrise. The views were unreal! Nature really is the best therapy."
   - Location: Banff National Park
   - Media: 1 image
   - Status: Saving...

2. **Marcus Lee** (@marcuslee)
   - Content: "Working on something exciting. Can't wait to share it with you all! 🚀"
   - Media: 1 image
   - Status: Saved

3. **Priya Sharma** (@priya.sharma)
   - Content: "Coffee, music, and a little bit of chaos. That's how I get things done. 🎵"
   - Media: 1 image
   - Status: Saved

4. **Daniel Kim** (@daniel.kim)
   - Content: "Reflection is key. Taking time to recharge and realign. 🧘"
   - Media: 1 image
   - Status: Saved

## State Management

Uses Riverpod for state management:
- `draftsProvider`: StateNotifierProvider<DraftsNotifier, DraftsState>
- `draftRepositoryProvider`: Provider<DraftRepository>

## Technical Details

### Draft Card Structure
- Container with rounded corners and border
- User header with avatar, name, username, verified badge
- Content text with max lines
- Optional location tag
- Optional media preview with count badge
- Status indicator with icon and text
- Timestamp
- Action buttons (Edit, Delete)

### Status Colors
- Saving: Violet (#8E54FF)
- Saved: Green (#2FBF71)
- Error: Red (#E5484D)

### Select Mode
- Checkbox on each draft card
- Selected count in app bar
- Delete button for bulk delete

## Future Enhancements

- [ ] Auto-save drafts while typing
- [ ] Draft versioning
- [ ] Draft tags/categories
- [ ] Draft collaboration
- [ ] Draft preview
- [ ] Export/import drafts
- [ ] Cloud sync across devices
- [ ] Offline support
