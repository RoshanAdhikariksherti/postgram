# Create Post Feature

## Overview

This feature implements the **Create Post** screen for the Postgram social networking app with rich text formatting capabilities.

## Screens

### CreatePostScreen
Main screen for creating a new post with the following components:

1. **App Bar**: Close button, user avatar, "Create Post" title, subtitle, Post button
2. **Content Input**: Text area with character counter (max 280 characters)
3. **Formatting Toolbar**: Bold, Italic, Underline, Bulleted List, Numbered List, Link, Hashtag, Mention
4. **Audience Section**: Anyone can search for and view this post
5. **Hashtags Section**: Display and manage hashtags with emoji picker
6. **Add Media Section**: Add photos, videos, or GIFs
7. **Bottom Navigation**: Home, Explore, Create (active), Messages, Profile

## Directory Structure

```
lib/features/posts/
├── models/
│   ├── post_model.dart          # Post data model
│   ├── post_editor_model.dart   # Post editor models (TextFormat, PostAudience, PostDraft)
│   └── models.dart              # Models exports
└── screens/
    ├── README.md                # This file
    ├── create_post_screen.dart  # Main create post screen
    ├── audience_selection_screen.dart # Audience selection
    ├── post_detail_screen.dart  # Post detail view
    └── screens.dart              # Screens exports
```

## Models

### TextFormat (Enum)
Formatting options for post content:
- `bold` - Bold text (**text**)
- `italic` - Italic text (*text*)
- `underline` - Underlined text
- `bulletedList` - Bulleted list
- `numberedList` - Numbered list
- `link` - Hyperlink
- `hashtag` - Hashtag (#tag)
- `mention` - Mention (@user)

### PostAudience (Enum)
Post visibility options:
- `anyone` - Anyone can view (public)
- `friends` - Only friends can view
- `followers` - Only followers can view
- `custom` - Custom audience
- `private` - Only me can view

### PostDraft (Class)
Model for post draft with:
- `id` - Draft ID
- `content` - Post text content
- `hashtags` - List of hashtags
- `mentions` - List of mentions
- `audience` - Post audience setting
- `mediaUrls` - List of media URLs
- `scheduledTime` - Optional scheduled time
- `isPoll` - Whether it's a poll
- `pollData` - Poll data

## Features

### Rich Text Formatting
- Apply formatting to selected text
- Visual feedback for active format
- Toolbar with all formatting options

### Character Counter
- Real-time character count
- Maximum 280 characters (configurable)
- Visual warning when limit is exceeded
- Right-aligned display

### Hashtag and Mention Extraction
- Automatic detection from text
- Visual chips for hashtags
- Emoji picker support
- Mention suggestions (future)

### Media Attachment
- Add photos from gallery
- Add videos from gallery
- Add GIFs (future)
- Preview attached media

### Audience Selection
- Choose who can view the post
- Clear descriptions for each option
- Easy to understand icons

## Design System Compliance

All components use the Postgram design system:
- **Colors**: `PostgramColors.primaryViolet`, `PostgramColors.error`, etc.
- **Typography**: `PostgramTypography`
- **Spacing**: `PostgramSpacing`
- **Borders**: `PostgramBorders`
- **Icons**: Material Icons with Postgram sizing

## Usage

### Navigate to Create Post
```dart
context.go('/create-post');
```

### Create a Post Programmatically
```dart
final post = PostModel(
  uid: user.uid,
  content: 'Hello world!',
  hashtags: ['#hello', '#world'],
  audience: PostAudience.anyone,
  timestamp: DateTime.now(),
);

await ref.read(feedRepositoryProvider).createPost(post, [], null);
```

### Format Text
```dart
// Apply bold formatting
_contentController.text = '**Bold text**';

// Apply italic formatting
_contentController.text = '*Italic text*';
```

## Technical Details

### Character Limit
- Default: 280 characters (configurable via `_maxCharacters`)
- Visual warning when exceeded
- Still allows typing beyond limit

### Formatting Toolbar
- Horizontal scrollable
- 8 formatting options
- Active state highlighting
- Tooltip on hover

### Sample Data
The screen includes sample post content for demonstration:
- Title: "Excited for the weekend!"
- Body: "Heading to the mountains tomorrow with some friends..."
- Hashtags: #adventure #weekendvibes #mountains
- Mention: @alexrivera

## Routes

- `/create-post` - Main create post screen
- `/settings/account` - Account settings (for audience customization)

## Future Enhancements

- [ ] Real-time mention suggestions
- [ ] Hashtag autocomplete
- [ ] Media preview
- [ ] Poll creation UI
- [ ] Scheduled posting
- [ ] Draft saving
- [ ] Rich text rendering (markdown to styled text)
