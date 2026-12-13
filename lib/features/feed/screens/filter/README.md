# Filter Feed Feature

## Overview

This feature implements the "Filter Your Feed" screen for the Postgram social networking app. It allows users to customize what content they see in their feed through various filtering options.

## Features

- **Content Type Filtering**: Filter posts by type (All, Text, Photos, Videos, Polls, Links)
- **Date Range Filtering**: Filter posts by date (Any time, Today, This Week, This Month)
- **People Filtering**: Select specific users to show posts from
- **Hashtag/Topic Filtering**: Filter by hashtags or topics
- **Media Only Toggle**: Show only posts with photos or videos
- **Following Only Toggle**: Show posts only from people you follow

## Directory Structure

```
lib/features/feed/screens/filter/
├── filter.dart                    # Main exports
├── filter_feed_screen.dart        # Main screen implementation
├── index.dart                    # Alternative exports
├── models/
│   ├── feed_filter.dart           # Data models (FeedFilter, ContentType, DateRange)
│   └── models.dart                # Models exports
└── providers/
    ├── feed_filter_provider.dart  # Riverpod state management
    └── providers.dart             # Providers exports
```

## Models

### FeedFilter
The main filter configuration class with the following properties:
- `contentType`: ContentType enum
- `dateRange`: DateRange enum
- `selectedPeople`: List<String> of user names
- `selectedHashtags`: List<String> of hashtags
- `mediaOnly`: bool
- `followingOnly`: bool

### Enums
- **ContentType**: all, text, photos, videos, polls, links
- **DateRange**: anyTime, today, thisWeek, thisMonth

## State Management

Uses Riverpod for state management:
- `feedFilterProvider`: StateNotifierProvider<FeedFilterNotifier, FeedFilter>
- Methods: setContentType, setDateRange, togglePerson, toggleHashtag, setMediaOnly, setFollowingOnly, clearAll

## UI Components

The screen includes:
1. **App Bar**: With Postgram branding, time, and notification/share icons
2. **Header**: Title "Filter Your Feed" with subtitle
3. **Search Bar**: For searching people, topics, or keywords
4. **Content Type Tabs**: Horizontal scrollable tabs for content types
5. **Date Range Tabs**: Horizontal scrollable tabs for date ranges
6. **People Section**: With user avatars and checkboxes
7. **Hashtags Section**: With hashtag chips
8. **Toggle Switches**: For media only and following only options
9. **Action Buttons**: Clear All and Apply Filters
10. **Bottom Navigation**: Consistent with app design

## Design System Compliance

All components use the Postgram design system:
- **Colors**: PostgramColors (primaryViolet, etc.)
- **Typography**: PostgramTypography
- **Spacing**: PostgramSpacing
- **Borders**: PostgramBorders
- **Shadows**: PostgramShadows
- **Icons**: PostgramIcons

## Routing

The screen is accessible via the route `/filter-feed` defined in `app_router.dart`.

## Usage

```dart
// Navigate to filter screen
context.go('/filter-feed');

// Access filter state
final filter = ref.watch(feedFilterProvider);

// Update filter
ref.read(feedFilterProvider.notifier).setContentType(ContentType.photos);
```

## Sample Data

The screen includes sample data for demonstration:
- People: Sarah, James, Aisha, Mark
- Hashtags: #technology, #travel, #fitness, #design, #food

In a production app, these would be fetched from the user's contacts, followers, and trending/saved hashtags.
