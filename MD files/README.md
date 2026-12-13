# Postgram - Flutter Social Media App

A Flutter application that implements the Postgram social media feed UI with posts, user profiles, and navigation.

## Project Structure

```
lib/
├── main.dart                    # App entry point
├── app.dart                     # Main navigation
├── models/
│   └── post_model.dart          # Post and User data models
├── screens/
│   ├── home_screen.dart         # Main feed with posts
│   ├── explore_screen.dart      # Explore page
│   ├── create_screen.dart       # Create post page
│   ├── messages_screen.dart     # Messages page
│   └── profile_screen.dart      # User profile page
├── widgets/
│   └── post_card.dart           # Individual post widget
└── utils/
    └── theme.dart               # App theme and colors

assets/
├── images/                      # App images (avatars, posts)
└── icons/                       # SVG icons

pubspec.yaml                    # Dependencies
```

## Features Implemented

### Home Screen
- **Header**: Postgram title with search and notification icons
- **Tabs**: "For You" (active) and "Following" tabs with purple underline
- **Search Bar**: "Search Postgram" with magnifying glass icon
- **Feed**: Scrollable list of posts with:
  - User avatar, username, verified badge
  - Timestamp and user category
  - Post text content
  - Images with optional video overlay
  - Like, Comment, Share, Save actions
  - Engagement counts (1.2K likes, etc.)
  - "Recommended for you" badges
  - "Followed by X and 23 others" text

### Bottom Navigation
- 5 tabs: Home, Explore, Create, Messages, Profile
- Material Design icons
- Purple primary color for selected tab

### Theme System
- Custom color palette matching the design
- Proper spacing and typography
- Material 3 design

## Sample Data

4 sample posts matching the provided image:

1. **wanderlust.oli** - Travel Creator
   - Mountains post with 1.2K likes
   - Recommended, followed by sarah_j

2. **the.tech.guru** - Tech Creator
   - AI app post with 2.4K likes

3. **foodie.mina** - Food Creator
   - Pasta post with 3.7K likes
   - Recommended, followed by marco

4. **mr.adventure** - Adventure Seeker
   - Adventure post with 2.1K likes

## Getting Started

### Prerequisites
- Flutter SDK 3.0+
- Dart 3.0+
- Android Studio / Xcode

### Installation

1. Clone the repository:
   ```bash
   git clone <repository-url>
   cd postgram
   ```

2. Get dependencies:
   ```bash
   flutter pub get
   ```

3. Add image assets to `assets/images/`:
   - avatar1.jpg, avatar2.jpg, avatar3.jpg, avatar4.jpg
   - post1.jpg, post2.jpg, post3.jpg, post4.jpg

   Or update the image paths in `lib/models/post_model.dart`

4. Run the app:
   ```bash
   flutter run
   ```

## Customization

### Colors
Edit `lib/utils/theme.dart` to change the app's color scheme:
```dart
static const primary = Color(0xFF8B5CF6); // Purple
```

### Adding Posts
Add new posts to the `samplePosts` list in `lib/models/post_model.dart`

### Navigation
The app uses bottom navigation with 5 screens. Modify `lib/app.dart` to change navigation behavior.

## Dependencies

```yaml
dependencies:
  flutter:
    sdk: flutter
  cupertino_icons: ^1.0.2
  flutter_svg: ^2.0.7
  cached_network_image: ^3.3.0
  intl: ^0.18.1
```

## Screenshots

The app implements the exact UI shown in the provided image:
- Purple header with "Postgram" title
- Search and notification icons
- "For You" and "Following" tabs
- Search bar
- Feed with 4 posts
- Bottom navigation with 5 tabs (Create tab highlighted in purple)

## License

MIT License
