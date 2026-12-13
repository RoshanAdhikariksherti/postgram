# Links Feature

## Overview

The Links feature allows users to add external links to their Postgram profile. This enables users to share websites, social media profiles, and other URLs with their followers.

## Screens

### Add Link Screen

The main screen for adding links to a user's profile.

**Features:**
- URL input field with link icon
- Automatic link preview fetching
- Visual preview card with image, title, and description
- Edit and Remove actions for existing links
- Add Link button for saving

**Design:**
- Follows Postgram design system
- Primary brand color: Violet (#6425ED)
- Dark mode support
- Responsive layout

## Components

### LinkPreviewCard

Displays a preview of a link with:
- Thumbnail image (if available)
- Title
- Description
- Domain name
- Timestamp
- Edit/Remove actions

### AddLinkScreen

Main screen for adding links with:
- URL input with validation
- Link preview
- Action buttons

## Usage

```dart
// Navigate to Add Link screen
Navigator.push(
  context,
  MaterialPageRoute(
    builder: (context) => AddLinkScreen(),
  ),
);

// Or with initial data
Navigator.push(
  context,
  MaterialPageRoute(
    builder: (context) => AddLinkScreen(
      initialUrl: 'https://postgram.app',
      initialTitle: 'Postgram',
    ),
  ),
);

// Get result when link is added
final result = await Navigator.push(
  context,
  MaterialPageRoute(
    builder: (context) => AddLinkScreen(),
  ),
);

if (result != null) {
  final url = result['url'];
  final title = result['title'];
  // Save the link
}
```

## Repository

The `LinkRepository` handles all Firebase operations for links:

```dart
final linkRepo = LinkRepository();

// Get user's links
final links = await linkRepo.getUserLinks();

// Add a new link
final newLink = await linkRepo.addLink(
  UserLink(url: 'https://example.com', title: 'Example'),
);

// Update a link
final updatedLink = await linkRepo.updateLink(link);

// Remove a link
await linkRepo.removeLink(linkId);

// Validate URL
final isValid = linkRepo.isValidUrl('https://example.com');

// Fetch link preview
final preview = await linkRepo.fetchLinkPreview('https://example.com');
```

## Models

### UserLink

Represents a link saved by a user:

```dart
UserLink(
  id: 'link_123',
  userId: 'user_456',
  url: 'https://example.com',
  title: 'Example',
  description: 'Example description',
  imageUrl: 'https://example.com/image.jpg',
  createdAt: DateTime.now(),
  updatedAt: DateTime.now(),
  isActive: true,
)
```

### LinkPreview

Represents preview data for a link:

```dart
LinkPreview(
  url: 'https://example.com',
  title: 'Example',
  description: 'Example description',
  imageUrl: 'https://example.com/image.jpg',
  domain: 'example.com',
)
```

## Dependencies

- `flutter/material.dart` - Core Flutter widgets
- `postgram/core/design_system` - Postgram design system
- `cloud_firestore` - Firebase Firestore for data storage
- `firebase_auth` - Firebase Authentication for user management
- `url_launcher` - For opening links in external browser (optional)

## Future Enhancements

- [ ] Link categories/tags
- [ ] Link click analytics
- [ ] Link thumbnails caching
- [ ] Rich link previews with more metadata
- [ ] Link validation improvements
- [ ] Bulk link import/export
