import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:postgram/core/config/app_constants.dart';
import 'package:postgram/features/communities/repositories/community_repository.dart';
import 'package:postgram/features/followers/repositories/follow_repository.dart';
import 'package:postgram/features/groups/repositories/group_repository.dart';
import 'package:postgram/shared/models/channel_model.dart';
import 'package:postgram/shared/models/community_model.dart';
import 'package:postgram/shared/models/group_model.dart';
import 'package:postgram/shared/models/post_model.dart';
import 'package:postgram/shared/models/user_profile.dart';

import '../models/search_models.dart';

/// Normalizes user-entered prefixes without changing stored Firestore data.
String normalizeSearchQuery(String rawQuery) {
  final withoutPrefix = rawQuery.trim().replaceFirst(RegExp(r'^[@#]+'), '');
  return withoutPrefix.replaceAll(RegExp(r'\s+'), ' ').trim().toLowerCase();
}

/// Upper bound for a Firestore string-prefix range.
String searchPrefixEnd(String prefix) => '$prefix\uf8ff';

bool matchesSearchText(Iterable<String?> values, String rawQuery) {
  final query = normalizeSearchQuery(rawQuery);
  if (query.isEmpty) return true;
  return values.any((value) => value?.toLowerCase().contains(query) ?? false);
}

DateTime? parseSearchDate(Object? value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}

bool _isVisiblePost(
  Map<String, dynamic> data, {
  required String? currentUid,
  required DateTime now,
}) {
  if (data['isDraft'] == true) return false;
  final scheduledFor = parseSearchDate(data['scheduledFor']);
  if (scheduledFor != null && scheduledFor.isAfter(now)) return false;

  final audience = data['audience']?.toString();
  final isPrivate = audience == 'private' || data['isPublic'] == false;
  return !isPrivate || data['authorUid'] == currentUid;
}

/// Pure post filter kept separate from query construction so it can be tested.
bool postMatchesSearch(
  Map<String, dynamic> data, {
  required String rawQuery,
  required SearchFilterType filter,
  String? currentUid,
  DateTime? now,
}) {
  if (!_isVisiblePost(
    data,
    currentUid: currentUid,
    now: now ?? DateTime.now(),
  )) {
    return false;
  }

  if (filter == SearchFilterType.media) {
    final mediaUrls = data['mediaUrls'];
    final hasMedia = (mediaUrls is List && mediaUrls.isNotEmpty) ||
        (data['videoUrl']?.toString().isNotEmpty ?? false) ||
        (data['imageUrl']?.toString().isNotEmpty ?? false);
    if (!hasMedia) return false;
  }

  final query = normalizeSearchQuery(rawQuery);
  if (query.isEmpty) return true;

  final hashtags = data['hashtags'];
  return matchesSearchText([
    data['content']?.toString(),
    data['caption']?.toString(),
    data['authorUsername']?.toString(),
    data['authorDisplayName']?.toString(),
    data['displayName']?.toString(),
    data['username']?.toString(),
    if (hashtags is List) ...hashtags.map((tag) => tag.toString()),
  ], query);
}

/// Counts each hashtag at most once per post, including legacy captions.
Map<String, int> aggregatePostHashtags(
  Iterable<Map<String, dynamic>> posts,
) {
  final counts = <String, int>{};
  for (final post in posts) {
    final tags = <String>{};
    final storedTags = post['hashtags'];
    if (storedTags is List) {
      for (final tag in storedTags) {
        final normalized = normalizeSearchQuery(tag.toString());
        if (normalized.isNotEmpty) tags.add(normalized);
      }
    }
    final content = post['content'] ?? post['caption'];
    if (content is String) {
      for (final match in RegExp(r'#[\w]+').allMatches(content)) {
        final normalized = normalizeSearchQuery(match.group(0) ?? '');
        if (normalized.isNotEmpty) tags.add(normalized);
      }
    }
    for (final tag in tags) {
      counts[tag] = (counts[tag] ?? 0) + 1;
    }
  }
  return counts;
}

class SearchRepository {
  static const int _discoveryLimit = 10;
  static const int _maximumHashtagLimit = 20;

  final FirebaseFirestore _firestore;
  final FollowRepository _followRepository;
  final GroupRepository _groupRepository;
  final CommunityRepository _communityRepository;
  final int _userLimit;
  final int _postLimit;

  SearchRepository({
    FirebaseFirestore? firestore,
    FollowRepository? followRepository,
    GroupRepository? groupRepository,
    CommunityRepository? communityRepository,
    int? userLimit,
    int? postLimit,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _followRepository = followRepository ??
            FollowRepository(firestore ?? FirebaseFirestore.instance),
        _groupRepository = groupRepository ??
            GroupRepository(firestore ?? FirebaseFirestore.instance),
        _communityRepository = communityRepository ??
            CommunityRepository(firestore ?? FirebaseFirestore.instance),
        _userLimit = _boundedLimit(userLimit, AppConstants.usersPerPage),
        _postLimit = _boundedLimit(postLimit, AppConstants.postsPerPage);

  static int _boundedLimit(int? requested, int maximum) {
    if (requested == null) return maximum;
    return requested.clamp(1, maximum);
  }

  CollectionReference<Map<String, dynamic>> _collection(String name) {
    return _firestore.collection(name);
  }

  Future<Set<String>> _followingIds(
    Iterable<String> targetUids,
    String? currentUid,
  ) async {
    if (currentUid == null || currentUid.isEmpty || targetUids.isEmpty) {
      return <String>{};
    }
    final snapshot = await _collection(AppConstants.usersCollection)
        .doc(currentUid)
        .collection('following')
        .where(FieldPath.documentId, whereIn: targetUids.toList())
        .get();
    return snapshot.docs.map((doc) => doc.id).toSet();
  }

  Future<List<RecommendedAccount>> _accountsFromSnapshot(
    QuerySnapshot<Map<String, dynamic>> snapshot,
    String? currentUid,
  ) async {
    final profiles = snapshot.docs
        .map((doc) => UserProfile.fromMap(doc.data(), doc.id))
        .where((profile) =>
            !profile.isDeactivated &&
            profile.uid.isNotEmpty &&
            profile.uid != currentUid)
        .toList();
    final following = await _followingIds(
      profiles.map((profile) => profile.uid),
      currentUid,
    );
    return profiles
        .map((profile) => RecommendedAccount(
              uid: profile.uid,
              username: profile.username,
              displayName: profile.displayName,
              avatarUrl: profile.photoUrl,
              followerCount: profile.followersCount,
              isVerified: profile.isVerified,
              isPrivate: profile.isPrivate,
              isFollowing: following.contains(profile.uid),
              isCurrentUser: profile.uid == currentUid,
            ))
        .toList();
  }

  Future<List<RecommendedAccount>> getRecommendedAccounts({
    int limit = _discoveryLimit,
    String? currentUid,
  }) async {
    final snapshot = await _collection(AppConstants.usersCollection)
        .orderBy('followersCount', descending: true)
        .limit(_boundedLimit(limit, _userLimit))
        .get();
    return _accountsFromSnapshot(snapshot, currentUid);
  }

  Future<List<RecommendedAccount>> searchUsers(
    String rawQuery, {
    String? currentUid,
    int? limit,
  }) async {
    final query = normalizeSearchQuery(rawQuery);
    if (query.isEmpty) return [];
    final snapshot = await _collection(AppConstants.usersCollection)
        .where('username', isGreaterThanOrEqualTo: query)
        .where('username', isLessThanOrEqualTo: searchPrefixEnd(query))
        .limit(_boundedLimit(limit, _userLimit))
        .get();
    return _accountsFromSnapshot(snapshot, currentUid);
  }

  PopularHashtag _hashtagFromDocument(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? {};
    final tag = normalizeSearchQuery(data['name']?.toString() ?? doc.id);
    final count = data['postCount'];
    return PopularHashtag(
      tag: tag,
      postCount: count is num ? count.toInt() : 0,
    );
  }

  Future<List<PopularHashtag>> getPopularHashtags({
    int limit = _discoveryLimit,
  }) async {
    final snapshot = await _collection(AppConstants.hashtagsCollection)
        .orderBy('postCount', descending: true)
        .limit(_boundedLimit(limit, _maximumHashtagLimit))
        .get();
    return snapshot.docs
        .map(_hashtagFromDocument)
        .where((hashtag) => hashtag.tag.isNotEmpty)
        .toList();
  }

  Future<List<TrendingSearch>> getTrendingSearches({int limit = 5}) async {
    final hashtags = await getPopularHashtags(limit: limit);
    return hashtags
        .asMap()
        .entries
        .map((entry) => TrendingSearch(
              rank: entry.key + 1,
              query: '#${entry.value.tag}',
              postCount: entry.value.postCount,
            ))
        .toList();
  }

  Future<List<PopularHashtag>> _hashtagDocuments(
    String normalizedQuery,
    int limit,
  ) async {
    final snapshot = await _collection(AppConstants.hashtagsCollection)
        .orderBy(FieldPath.documentId)
        .startAt([normalizedQuery])
        .endAt([searchPrefixEnd(normalizedQuery)])
        .limit(limit)
        .get();
    return snapshot.docs
        .map(_hashtagFromDocument)
        .where((hashtag) =>
            hashtag.tag.isNotEmpty && hashtag.tag.startsWith(normalizedQuery))
        .toList();
  }

  Future<List<SuggestedQuery>> getSuggestedQueries(
    String rawQuery, {
    int limit = 5,
  }) async {
    final query = normalizeSearchQuery(rawQuery);
    if (query.isEmpty) return [];
    final boundedLimit = _boundedLimit(limit, _userLimit);
    final hashtagFuture = _hashtagDocuments(query, boundedLimit);
    final userSnapshot = await _collection(AppConstants.usersCollection)
        .where('username', isGreaterThanOrEqualTo: query)
        .where('username', isLessThanOrEqualTo: searchPrefixEnd(query))
        .limit(boundedLimit)
        .get();
    final hashtags = await hashtagFuture;
    final suggestions = <String>[
      ...hashtags.map((hashtag) => '#${hashtag.tag}'),
      ...userSnapshot.docs
          .map((doc) => doc.data()['username']?.toString() ?? '')
          .where((username) => username.isNotEmpty)
          .map((username) => '@$username'),
    ];
    return suggestions
        .toSet()
        .take(boundedLimit)
        .map((query) => SuggestedQuery(query: query))
        .toList();
  }

  Future<QuerySnapshot<Map<String, dynamic>>> _recentPosts() {
    // Firestore has no native case-insensitive substring search. Scan only two
    // existing page sizes, then filter locally and return at most one page.
    return _collection(AppConstants.postsCollection)
        .orderBy('createdAt', descending: true)
        .limit(_postLimit * 2)
        .get();
  }

  PostModel _postFromDocument(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = Map<String, dynamic>.from(doc.data()!);
    final createdAt = parseSearchDate(data['createdAt']);
    if (createdAt != null) data['createdAt'] = createdAt.toIso8601String();
    return PostModel.fromMap(data, doc.id);
  }

  Future<List<PostModel>> searchPosts(
    String rawQuery, {
    required SearchFilterType filter,
    String? currentUid,
    int? limit,
  }) async {
    final query = normalizeSearchQuery(rawQuery);
    if (query.isEmpty) return [];
    final snapshot = await _recentPosts();
    final now = DateTime.now();
    return snapshot.docs
        .where((doc) => postMatchesSearch(
              doc.data(),
              rawQuery: query,
              filter: filter,
              currentUid: currentUid,
              now: now,
            ))
        .map(_postFromDocument)
        .take(_boundedLimit(limit, _postLimit))
        .toList();
  }

  Future<({List<PopularHashtag> hashtags, bool fromRecentPosts})>
      _searchHashtagsWithSource(
    String rawQuery, {
    String? currentUid,
    int? limit,
  }) async {
    final query = normalizeSearchQuery(rawQuery);
    if (query.isEmpty) {
      return (hashtags: <PopularHashtag>[], fromRecentPosts: false);
    }
    final boundedLimit = _boundedLimit(limit, _maximumHashtagLimit);
    final documents = await _hashtagDocuments(query, boundedLimit);
    if (documents.isNotEmpty) {
      return (hashtags: documents, fromRecentPosts: false);
    }

    // Some existing posts have hashtags but no hashtag catalog document.
    final snapshot = await _recentPosts();
    final now = DateTime.now();
    final visiblePosts = snapshot.docs
        .map((doc) => doc.data())
        .where((data) => postMatchesSearch(
              data,
              rawQuery: '',
              filter: SearchFilterType.posts,
              currentUid: currentUid,
              now: now,
            ))
        .toList();
    final counts = aggregatePostHashtags(visiblePosts);
    final hashtags = counts.entries
        .where((entry) => entry.key.startsWith(query))
        .map((entry) => PopularHashtag(tag: entry.key, postCount: entry.value))
        .toList()
      ..sort((a, b) => b.postCount.compareTo(a.postCount));
    return (
      hashtags: hashtags.take(boundedLimit).toList(),
      fromRecentPosts: true,
    );
  }

  Future<List<PopularHashtag>> searchHashtags(
    String rawQuery, {
    String? currentUid,
    int? limit,
  }) async {
    final result = await _searchHashtagsWithSource(
      rawQuery,
      currentUid: currentUid,
      limit: limit,
    );
    return result.hashtags;
  }

  Community _communityFromDocument(
    DocumentSnapshot<Map<String, dynamic>> doc,
    SearchEntityType kind,
    String? currentUid,
  ) {
    final data = doc.data()!;
    switch (kind) {
      case SearchEntityType.group:
        final group = GroupModel.fromMap(data, doc.id);
        return Community(
          id: group.id,
          name: group.name,
          iconUrl: group.photoUrl,
          memberCount: group.memberUids.length,
          isJoined: group.memberUids.contains(currentUid),
          kind: kind,
        );
      case SearchEntityType.channel:
        final channel = ChannelModel.fromMap(data, doc.id);
        return Community(
          id: channel.id,
          name: channel.name,
          iconUrl: channel.photoUrl,
          memberCount: channel.subscribersCount,
          kind: kind,
          isPrivate: channel.isPrivate,
        );
      case SearchEntityType.community:
        final community = CommunityModel.fromMap(data, doc.id);
        return Community(
          id: community.id,
          name: community.name,
          iconUrl: community.bannerUrl,
          memberCount: community.memberUids.length,
          isJoined: community.memberUids.contains(currentUid),
          kind: kind,
          isPrivate: community.isPrivate,
        );
    }
  }

  bool _entityIsVisible(
    Map<String, dynamic> data,
    SearchEntityType kind,
    String? currentUid,
  ) {
    if (kind == SearchEntityType.group) return true;
    if (data['isPrivate'] != true) return true;
    if (currentUid == null || currentUid.isEmpty) return false;
    if (kind == SearchEntityType.channel) {
      final admins = data['adminUids'];
      return data['ownerUid'] == currentUid ||
          (admins is List && admins.contains(currentUid));
    }
    if (kind == SearchEntityType.community && data['isPrivate'] == true) {
      final members = data['memberUids'];
      return data['ownerUid'] == currentUid ||
          (members is List && members.contains(currentUid));
    }
    return true;
  }

  Future<List<Community>> _searchEntityCollection(
    String collectionName,
    SearchEntityType kind,
    String normalizedQuery,
    String? currentUid,
    int limit,
  ) async {
    final snapshot = await _collection(collectionName)
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .get();
    return snapshot.docs
        .where((doc) => _entityIsVisible(doc.data(), kind, currentUid))
        .where((doc) {
          final data = doc.data();
          final topics = data['topics'];
          return matchesSearchText([
            data['name']?.toString(),
            data['description']?.toString(),
            data['channelUsername']?.toString(),
            if (topics is List) ...topics.map((topic) => topic.toString()),
          ], normalizedQuery);
        })
        .map((doc) => _communityFromDocument(doc, kind, currentUid))
        .toList();
  }

  Future<List<Community>> _loadCommunities(
    String rawQuery, {
    required String? currentUid,
    required int limit,
  }) async {
    final query = normalizeSearchQuery(rawQuery);
    final batches = await Future.wait([
      _searchEntityCollection(
        AppConstants.groupsCollection,
        SearchEntityType.group,
        query,
        currentUid,
        limit,
      ),
      _searchEntityCollection(
        AppConstants.channelsCollection,
        SearchEntityType.channel,
        query,
        currentUid,
        limit,
      ),
      _searchEntityCollection(
        AppConstants.communitiesCollection,
        SearchEntityType.community,
        query,
        currentUid,
        limit,
      ),
    ]);
    final communities = batches.expand((batch) => batch).toList();
    if (query.isEmpty) {
      communities.sort((a, b) {
        final count = b.memberCount.compareTo(a.memberCount);
        return count != 0
            ? count
            : a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    } else {
      communities
          .sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    }
    return communities.take(limit).toList();
  }

  Future<List<Community>> getRecommendedCommunities({
    int limit = _discoveryLimit,
    String? currentUid,
  }) {
    return _loadCommunities(
      '',
      currentUid: currentUid,
      limit: _boundedLimit(limit, _userLimit),
    );
  }

  Future<List<Community>> searchCommunities(
    String rawQuery, {
    String? currentUid,
    int? limit,
  }) {
    final query = normalizeSearchQuery(rawQuery);
    if (query.isEmpty) return Future.value([]);
    return _loadCommunities(
      query,
      currentUid: currentUid,
      limit: _boundedLimit(limit, _userLimit),
    );
  }

  Future<SearchResults> search({
    required String rawQuery,
    required SearchFilterType filter,
    String? currentUid,
  }) async {
    final query = normalizeSearchQuery(rawQuery);
    if (query.isEmpty) {
      return SearchResults(query: query, filter: filter);
    }
    switch (filter) {
      case SearchFilterType.people:
        final accounts = await searchUsers(query, currentUid: currentUid);
        return SearchResults(query: query, filter: filter, accounts: accounts);
      case SearchFilterType.posts:
      case SearchFilterType.media:
        final posts = await searchPosts(
          query,
          filter: filter,
          currentUid: currentUid,
        );
        return SearchResults(query: query, filter: filter, posts: posts);
      case SearchFilterType.hashtags:
        final result = await _searchHashtagsWithSource(
          query,
          currentUid: currentUid,
        );
        return SearchResults(
          query: query,
          filter: filter,
          hashtags: result.hashtags,
          hashtagCountsFromRecentPosts: result.fromRecentPosts,
        );
      case SearchFilterType.communities:
        final communities = await searchCommunities(
          query,
          currentUid: currentUid,
        );
        return SearchResults(
          query: query,
          filter: filter,
          communities: communities,
        );
    }
  }

  Future<FollowActionResult> toggleFollow({
    required RecommendedAccount account,
    required String currentUid,
  }) async {
    if (currentUid.isEmpty) {
      throw StateError('Sign in to follow accounts.');
    }
    if (account.uid.isEmpty || account.uid == currentUid) {
      return FollowActionResult.none;
    }
    if (account.isFollowRequested) return FollowActionResult.requested;
    if (account.isFollowing) {
      await _followRepository.unfollowUser(
        currentUid: currentUid,
        targetUid: account.uid,
      );
      return FollowActionResult.none;
    }
    await _followRepository.followUser(
      currentUid: currentUid,
      targetUid: account.uid,
      isTargetPrivate: account.isPrivate,
    );
    return account.isPrivate
        ? FollowActionResult.requested
        : FollowActionResult.following;
  }

  Future<void> toggleMembership({
    required Community community,
    required String currentUid,
  }) async {
    if (currentUid.isEmpty) {
      throw StateError('Sign in to join groups and communities.');
    }
    switch (community.kind) {
      case SearchEntityType.group:
        if (community.isJoined) {
          await _groupRepository.leaveGroup(
            groupId: community.id,
            userUid: currentUid,
          );
        } else {
          await _groupRepository.addMember(
            groupId: community.id,
            userUid: currentUid,
            currentUid: currentUid,
          );
        }
        break;
      case SearchEntityType.community:
        if (community.isJoined) {
          await _communityRepository.leaveCommunity(
            communityId: community.id,
            userUid: currentUid,
          );
        } else {
          await _communityRepository.joinCommunity(
            communityId: community.id,
            userUid: currentUid,
          );
        }
        break;
      case SearchEntityType.channel:
        throw StateError('Channel subscriptions are not available in search.');
    }
  }
}
