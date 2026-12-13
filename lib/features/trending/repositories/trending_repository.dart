import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/features/trending/models/trending_topic_model.dart';

/// Builds trending topics from real post hashtags in Firestore.
///
/// Reads the most recent posts, aggregates every hashtag, and ranks the tags
/// by how many posts use them plus the engagement those posts earned.
class TrendingRepository {
  TrendingRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  Future<List<TrendingTopic>> fetchTrendingTopics({int limit = 30}) async {
    final snapshot = await _firestore
        .collection('posts')
        .where('audience', isEqualTo: 'public')
        .orderBy('createdAt', descending: true)
        .limit(300)
        .get();

    final stats = <String, _TagStats>{};
    for (final doc in snapshot.docs) {
      final data = doc.data();
      final rawTags = data['hashtags'];
      if (rawTags is! List) continue;
      final createdAt = _asDateTime(data['createdAt']);
      final likes = (data['likesCount'] as num?)?.toInt() ?? 0;
      final comments = (data['commentsCount'] as num?)?.toInt() ?? 0;
      for (final rawTag in rawTags) {
        if (rawTag is! String) continue;
        final tag = rawTag.trim().toLowerCase().replaceAll('#', '');
        if (tag.isEmpty) continue;
        stats.putIfAbsent(tag, () => _TagStats(tag)).add(
              createdAt: createdAt,
              likes: likes,
              comments: comments,
            );
      }
    }

    final ranked = stats.values.toList()
      ..sort((a, b) => b.score.compareTo(a.score));

    final topics = <TrendingTopic>[];
    for (var i = 0; i < ranked.length && topics.length < limit; i++) {
      final tag = ranked[i];
      if (tag.posts.isEmpty) continue;
      topics.add(
        TrendingTopic(
          rank: topics.length + 1,
          id: tag.name,
          name: '#${tag.name}',
          description:
              '${tag.posts.length} ${tag.posts.length == 1 ? 'post' : 'posts'} · ${tag.likes} likes',
          hashtags: ['#${tag.name}'],
          direction: tag.direction,
          category: _categoryFor(tag.name),
          postCount: tag.posts.length,
          engagementCount: tag.likes + tag.comments,
          createdAt: tag.latestAt ?? DateTime.now(),
        ),
      );
    }
    if (topics.isEmpty) {
      return [];
    }
    return topics;
  }

  static DateTime? _asDateTime(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }

  static TrendingCategory _categoryFor(String tag) {
    const technology = {
      'ai',
      'tech',
      'flutter',
      'dart',
      'code',
      'coding',
      'programming',
      'developer',
      'startup',
      'software',
      'webdev',
      'python',
      'javascript',
    };
    const travel = {
      'travel',
      'nepal',
      'trip',
      'mountain',
      'trek',
      'trekking',
      'kathmandu',
      'pokhara',
      'adventure',
      'wanderlust',
    };
    const sports = {
      'sports',
      'cricket',
      'football',
      'futsal',
      'gym',
      'fitness',
      'runner',
      'marathon',
      'nba',
      'fifa',
    };
    const entertainment = {
      'music',
      'movie',
      'film',
      'cine',
      'actor',
      'netflix',
      'gaming',
      'game',
      'photography',
      'photo',
      'art',
      'artist',
      'dance',
    };
    const business = {
      'business',
      'marketing',
      'sales',
      'finance',
      'money',
      'investment',
      'entrepreneur',
      'ecommerce',
    };
    if (technology.contains(tag)) return TrendingCategory.technology;
    if (travel.contains(tag)) return TrendingCategory.travel;
    if (sports.contains(tag)) return TrendingCategory.sports;
    if (entertainment.contains(tag)) return TrendingCategory.entertainment;
    if (business.contains(tag)) return TrendingCategory.business;
    return TrendingCategory.forYou;
  }
}

class _TagStats {
  _TagStats(this.name);

  final String name;
  final List<DateTime?> posts = [];
  int likes = 0;
  int comments = 0;
  DateTime? latestAt;

  void add({
    required DateTime? createdAt,
    required int likes,
    required int comments,
  }) {
    posts.add(createdAt);
    this.likes += likes;
    this.comments += comments;
    if (createdAt != null &&
        (latestAt == null || createdAt.isAfter(latestAt!))) {
      latestAt = createdAt;
    }
  }

  double get score => posts.length * 10 + likes + comments * 2;

  TrendDirection get direction {
    final now = DateTime.now();
    final recent = posts.where((date) {
      if (date == null) return false;
      return now.difference(date).inHours <= 24;
    }).length;
    if (posts.isEmpty) return TrendDirection.steady;
    final ratio = recent / posts.length;
    if (ratio >= 0.5) return TrendDirection.rising;
    if (ratio <= 0.1) return TrendDirection.falling;
    return TrendDirection.steady;
  }
}

final trendingRepositoryProvider = Provider<TrendingRepository>((ref) {
  return TrendingRepository();
});
