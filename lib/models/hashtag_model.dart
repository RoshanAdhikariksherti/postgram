/// Model for hashtag suggestions
class Hashtag {
  final String name;
  final String category;
  final int postCount;
  final bool isSelected;

  Hashtag({
    required this.name,
    required this.category,
    required this.postCount,
    this.isSelected = false,
  });
}

/// Sample hashtag suggestions data
final List<Hashtag> suggestedHashtags = [
  Hashtag(
    name: '#Travelgram',
    category: 'Travel',
    postCount: 24500,
  ),
];

/// Sample trending hashtags data
final List<Hashtag> trendingHashtags = [
  Hashtag(
    name: '#Foodendgram',
    category: 'Travel',
    postCount: 23400,
  ),
  Hashtag(
    name: '#Trafficgram',
    category: 'Hositags',
    postCount: 17300,
  ),
  Hashtag(
    name: '#Travelgram',
    category: 'Moramon',
    postCount: 18600,
  ),
  Hashtag(
    name: '#Inistagram',
    category: 'Extonty',
    postCount: 3500,
  ),
];

/// Sample recently used hashtags
final List<String> recentlyUsedHashtags = [
  '#FoodieLife',
  '#ArtDaily',
  '#TravelgLife',
  '#Lif',
  '#MonLife',
  '#ArtDaily',
  '#Photographi',
  '#Illustr',
];

/// Format post count for display
String formatPostCount(int count) {
  if (count >= 10000) {
    final value = count / 1000;
    return '${value.toStringAsFixed(1)}K posts';
  } else if (count >= 1000) {
    final value = count / 1000;
    return '${value.toStringAsFixed(1)}K posts';
  }
  return '$count posts';
}
