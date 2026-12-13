import 'package:flutter_test/flutter_test.dart';
import 'package:postgram/features/search/models/search_models.dart';
import 'package:postgram/features/search/repositories/recent_search_store.dart';
import 'package:postgram/features/search/repositories/search_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> postData({
  String content = 'Building Flutter apps #FlutterDev',
  String audience = 'public',
  String authorUid = 'author',
  bool isDraft = false,
  String? scheduledFor,
  List<String> mediaUrls = const [],
}) {
  return {
    'content': content,
    'authorUid': authorUid,
    'authorUsername': 'builder',
    'audience': audience,
    'isDraft': isDraft,
    'scheduledFor': scheduledFor,
    'mediaUrls': mediaUrls,
    'hashtags': const ['#FlutterDev'],
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('search query helpers', () {
    test('normalizes prefixes, case and whitespace', () {
      expect(normalizeSearchQuery('  @Flutter   Dev  '), 'flutter dev');
      expect(normalizeSearchQuery('#Postgram'), 'postgram');
      expect(searchPrefixEnd('post'), 'post\uf8ff');
    });

    test('matches post content, author and hashtags case-insensitively', () {
      expect(
        postMatchesSearch(
          postData(),
          rawQuery: 'FLUTTER',
          filter: SearchFilterType.posts,
        ),
        isTrue,
      );
      expect(
        postMatchesSearch(
          postData(),
          rawQuery: '@builder',
          filter: SearchFilterType.posts,
        ),
        isTrue,
      );
      expect(
        postMatchesSearch(
          postData(),
          rawQuery: '#flutterdev',
          filter: SearchFilterType.posts,
        ),
        isTrue,
      );
    });

    test('excludes drafts, future scheduled posts and private posts', () {
      expect(
        postMatchesSearch(
          postData(isDraft: true),
          rawQuery: 'flutter',
          filter: SearchFilterType.posts,
        ),
        isFalse,
      );
      expect(
        postMatchesSearch(
          postData(
            scheduledFor:
                DateTime.now().add(const Duration(hours: 1)).toIso8601String(),
          ),
          rawQuery: 'flutter',
          filter: SearchFilterType.posts,
        ),
        isFalse,
      );
      expect(
        postMatchesSearch(
          postData(audience: 'private'),
          rawQuery: 'flutter',
          filter: SearchFilterType.posts,
          currentUid: 'someone_else',
        ),
        isFalse,
      );
      expect(
        postMatchesSearch(
          postData(audience: 'private'),
          rawQuery: 'flutter',
          filter: SearchFilterType.posts,
          currentUid: 'author',
        ),
        isTrue,
      );
    });

    test('media filter requires actual media', () {
      expect(
        postMatchesSearch(
          postData(),
          rawQuery: 'flutter',
          filter: SearchFilterType.media,
        ),
        isFalse,
      );
      expect(
        postMatchesSearch(
          postData(mediaUrls: const ['https://example.com/image.jpg']),
          rawQuery: 'flutter',
          filter: SearchFilterType.media,
        ),
        isTrue,
      );
    });

    test('aggregates normalized hashtags once per post', () {
      final counts = aggregatePostHashtags([
        postData(),
        {
          ...postData(content: 'Another #flutterdev post'),
          'hashtags': const ['flutterdev', '#FlutterDev'],
        },
        {
          ...postData(content: 'A #community post'),
          'hashtags': const <String>[],
        },
      ]);
      expect(counts['flutterdev'], 2);
      expect(counts['community'], 1);
    });
  });

  test('recent searches round-trip through local preferences', () async {
    SharedPreferences.setMockInitialValues({});
    final store = RecentSearchStore();
    final now = DateTime.now();
    await store.save([
      RecentSearch(query: '@builder', timestamp: now),
      RecentSearch(
        query: '#flutter',
        timestamp: now.subtract(const Duration(minutes: 1)),
      ),
    ]);

    final loaded = await store.load();
    expect(loaded.map((search) => search.query), ['@builder', '#flutter']);
    expect(loaded.first.timestamp, now);

    await store.save(const []);
    expect(await store.load(), isEmpty);
  });

  test('channel results never advertise a membership action', () {
    final channel = Community(
      id: 'channel',
      name: 'Announcements',
      kind: SearchEntityType.channel,
    );
    expect(channel.canToggleMembership, isFalse);
    expect(channel.formattedMemberCount, contains('subscribers'));
  });
}
