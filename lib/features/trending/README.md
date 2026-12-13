# Postgram Trending Feature

## Overview

The Postgram Trending Feature provides a comprehensive trending content system that tracks and displays popular posts, hashtags, users, reels, stories, and topics based on various algorithms and metrics.

## Features Implemented

### 1. **Trending Models** (`models/trending_model.dart`)
- `TrendingItemModel` - Represents a trending item with content type, score, rank, and metadata
- `TrendingListModel` - Represents a list of trending items for a specific context
- `TrendingConfiguration` - Configuration for trending algorithms and settings
- `TrendingStatistics` - Statistics and analytics for trending content
- Enums: `TrendingContentType`, `TrendingTimeRange`, `TrendingAlgorithm`, `TrendingScoreCalculation`

### 2. **Trending Repository** (`repositories/trending_repository.dart`)
- Database operations for trending content
- CRUD operations for trending items
- Trending cache updates for posts, hashtags, and users
- Trending score calculation algorithms
- Personalized trending based on user interests
- Real-time trending updates via Firestore streams
- Search and filter functionality
- Trending history tracking

### 3. **Trending Service** (`services/trending_service.dart`)
- Business logic for trending feature
- Wrapper around repository with additional functionality
- Trending list management
- Cache update utilities
- Demo data generation for testing
- Recalculation of all trending scores

### 4. **Trending Cubit** (`cubits/trending_cubit.dart`)
- State management for trending feature
- States: Initial, Loading, LoadingMore, Loaded, Error, SearchLoading, SearchLoaded, SearchError
- Fetch trending content by type (posts, hashtags, users, reels, stories, topics)
- Search trending content
- Filter by category
- Pagination support
- Real-time updates
- Trending cache updates

### 5. **Trending Screens**
- `trending_screen.dart` - Main trending screen with tabbed interface
- `trending_search_screen.dart` - Search trending content
- `trending_detail_screen.dart` - Detailed view of a trending item
- `trending_settings_screen.dart` - Configure trending preferences

### 6. **Trending Widgets**
- `trending_app_bar.dart` - Custom app bar for trending screens
- `trending_tab_bar.dart` - Tab bar for switching between trending content types
- `trending_item_card.dart` - Various card widgets for displaying trending items

## Trending Algorithms

The feature supports multiple trending algorithms:

### 1. **Engagement Algorithm**
Calculates score based on total engagement (likes, comments, shares, saves, views)

### 2. **Velocity Algorithm**
Calculates score based on the rate of engagement over time

### 3. **Recency Algorithm**
Calculates score based on recent engagement, prioritizing newer content

### 4. **Influence Algorithm**
Calculates score based on creator influence (follower count) and engagement

### 5. **Location Algorithm**
Calculates score based on location proximity (when enabled)

### 6. **Personalized Algorithm**
Calculates score based on user's interests and following

## Score Calculation Methods

### 1. **Simple**
```
score = likes + comments * 2 + shares * 3 + views + saves * 2
```

### 2. **Time Weighted**
```
score = (likes + comments * 2 + shares * 3 + views + saves * 2) * (1 / ageHours)
```

### 3. **Normalized**
```
score = (likes + comments * 2 + shares * 3 + views + saves * 2) / (ageHours * creatorInfluence)
```

## Firebase Integration

### Collections Used
- `trending` - Stores trending items
- `trending_config` - Stores configuration settings
- `trending_stats` - Stores statistics and last update times
- `trending_lists` - Stores custom trending lists

### Real-time Updates
The feature uses Firestore's real-time listeners to keep trending content up-to-date:
```dart
_trendingRepository.getTrendingUpdates(contentType: null, limit: 50)
```

## Navigation

### Route Names
- `/trending` - Main trending screen
- `/trending/search` - Search trending content
- `/trending/detail` - Trending item detail
- `/trending/settings` - Trending settings

### Route Arguments
- `itemId` - Trending item ID
- `contentType` - Trending content type

## Usage Examples

### Fetch Trending Posts
```dart
final cubit = TrendingCubit();
cubit.fetchTrendingPosts();
```

### Search Trending Content
```dart
final cubit = TrendingCubit();
cubit.searchTrending(query: 'flutter', contentType: TrendingContentType.post);
```

### Get Personalized Trending
```dart
final cubit = TrendingCubit();
cubit.fetchPersonalizedTrending();
```

### Update Trending Cache
```dart
final service = TrendingService();
await service.updatePostTrendingCacheFromPost(post);
```

### Recalculate All Scores
```dart
final service = TrendingService();
await service.recalculateAllTrendingScores();
```

## Configuration

### Default Configuration
```dart
TrendingConfiguration.defaultConfig()
```

### Custom Configuration
```dart
TrendingConfiguration(
  algorithm: TrendingAlgorithm.engagement,
  scoreCalculation: TrendingScoreCalculation.normalized,
  maxItems: 100,
  updateInterval: Duration(hours: 1),
  enableLocationBased: false,
  enablePersonalization: true,
)
```

## Customization

### Content Types
Add new content types by extending the `TrendingContentType` enum:
```dart
enum TrendingContentType {
  post,
  hashtag,
  user,
  topic,
  story,
  reel,
  // Add new types here
  channel,
  community,
}
```

### Algorithms
Add new algorithms by extending the `TrendingAlgorithm` enum and implementing the calculation logic in the repository.

### UI Components
Customize the appearance of trending items by modifying the widget files in the `widgets` directory.

## Testing

### Demo Data
Use the `createDemoTrendingData()` method to populate the database with sample trending data for testing:
```dart
final service = TrendingService();
await service.createDemoTrendingData();
```

## Performance Considerations

1. **Cache Updates**: Trending cache updates are performed asynchronously and don't block the main operations
2. **Pagination**: Use pagination for loading large lists of trending content
3. **Real-time Updates**: Use Firestore streams for real-time updates, but consider rate limiting
4. **Recalculation**: Schedule full recalculations during off-peak hours

## Security Considerations

1. **Firebase Rules**: Ensure proper Firebase security rules are in place
2. **Authentication**: The trending feature requires authenticated users for personalized content
3. **Rate Limiting**: Consider implementing rate limiting for cache updates

## Future Enhancements

1. **Machine Learning**: Integrate ML models for better trending predictions
2. **A/B Testing**: Test different algorithms to find the best performing one
3. **Geospatial Queries**: Use geospatial queries for location-based trending
4. **Custom Weights**: Allow users to customize weights for different content types
5. **Trending Notifications**: Notify users when their content becomes trending
6. **Trending Analytics**: Provide detailed analytics for trending content
7. **Export Data**: Allow exporting trending data for analysis

## Dependencies

This feature uses the following existing dependencies:
- `flutter` - Flutter framework
- `cloud_firestore` - Firebase Firestore
- `firebase_auth` - Firebase Authentication
- `flutter_bloc` - State management
- `material` - Material Design widgets

No additional dependencies are required.

## File Structure

```
lib/features/trending/
├── cubits/
│   └── trending_cubit.dart
├── models/
│   └── trending_model.dart
├── repositories/
│   └── trending_repository.dart
├── screens/
│   ├── trending_detail_screen.dart
│   ├── trending_screen.dart
│   ├── trending_search_screen.dart
│   └── trending_settings_screen.dart
├── services/
│   └── trending_service.dart
├── widgets/
│   ├── trending_app_bar.dart
│   ├── trending_item_card.dart
│   └── trending_tab_bar.dart
├── trending.dart
└── README.md
```

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Run tests
5. Submit a pull request

## License

This feature is part of the Postgram application and follows the same license.
