import 'package:flutter/material.dart';
import 'package:postgram/shared/models/post_model.dart';

// ============================================================================
// Search Filter Types
// ============================================================================

enum SearchFilterType {
  people,
  posts,
  hashtags,
  media,
  communities,
}

extension SearchFilterTypeExtension on SearchFilterType {
  String get label {
    switch (this) {
      case SearchFilterType.people:
        return 'People';
      case SearchFilterType.posts:
        return 'Posts';
      case SearchFilterType.hashtags:
        return 'Hashtags';
      case SearchFilterType.media:
        return 'Media';
      case SearchFilterType.communities:
        return 'Communities';
    }
  }

  IconData get icon {
    switch (this) {
      case SearchFilterType.people:
        return Icons.person_outline;
      case SearchFilterType.posts:
        return Icons.article_outlined;
      case SearchFilterType.hashtags:
        return Icons.tag;
      case SearchFilterType.media:
        return Icons.photo_library_outlined;
      case SearchFilterType.communities:
        return Icons.group_outlined;
    }
  }
}

// ============================================================================
// Recent Search Model
// ============================================================================

class RecentSearch {
  final String query;
  final DateTime timestamp;

  RecentSearch({
    required this.query,
    required this.timestamp,
  });

  factory RecentSearch.fromJson(Map<String, dynamic> json) {
    return RecentSearch(
      query: json['query'] ?? '',
      timestamp:
          DateTime.parse(json['timestamp'] ?? DateTime.now().toIso8601String()),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'query': query,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  RecentSearch copyWith({
    String? query,
    DateTime? timestamp,
  }) {
    return RecentSearch(
      query: query ?? this.query,
      timestamp: timestamp ?? this.timestamp,
    );
  }
}

// ============================================================================
// Trending Search Model
// ============================================================================

class TrendingSearch {
  final int rank;
  final String query;
  final int postCount;
  final String? imageUrl;

  TrendingSearch({
    required this.rank,
    required this.query,
    required this.postCount,
    this.imageUrl,
  });

  factory TrendingSearch.fromJson(Map<String, dynamic> json) {
    return TrendingSearch(
      rank: json['rank'] ?? 0,
      query: json['query'] ?? '',
      postCount: json['postCount'] ?? 0,
      imageUrl: json['imageUrl'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'rank': rank,
      'query': query,
      'postCount': postCount,
      'imageUrl': imageUrl,
    };
  }

  TrendingSearch copyWith({
    int? rank,
    String? query,
    int? postCount,
    String? imageUrl,
  }) {
    return TrendingSearch(
      rank: rank ?? this.rank,
      query: query ?? this.query,
      postCount: postCount ?? this.postCount,
      imageUrl: imageUrl ?? this.imageUrl,
    );
  }
}

// ============================================================================
// Suggested Query Model
// ============================================================================

class SuggestedQuery {
  final String query;

  SuggestedQuery({
    required this.query,
  });

  factory SuggestedQuery.fromJson(Map<String, dynamic> json) {
    return SuggestedQuery(
      query: json['query'] ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'query': query,
    };
  }

  SuggestedQuery copyWith({
    String? query,
  }) {
    return SuggestedQuery(
      query: query ?? this.query,
    );
  }
}

// ============================================================================
// Popular Hashtag Model
// ============================================================================

class PopularHashtag {
  final String tag;
  final int postCount;

  PopularHashtag({
    required this.tag,
    required this.postCount,
  });

  factory PopularHashtag.fromJson(Map<String, dynamic> json) {
    return PopularHashtag(
      tag: json['tag'] ?? '',
      postCount: json['postCount'] ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'tag': tag,
      'postCount': postCount,
    };
  }

  PopularHashtag copyWith({
    String? tag,
    int? postCount,
  }) {
    return PopularHashtag(
      tag: tag ?? this.tag,
      postCount: postCount ?? this.postCount,
    );
  }
}

// ============================================================================
// Recommended Account Model
// ============================================================================

enum FollowActionResult { none, following, requested }

class RecommendedAccount {
  final String uid;
  final String username;
  final String displayName;
  final String? avatarUrl;
  final int followerCount;
  final bool isVerified;
  final bool isPrivate;
  final bool isFollowing;
  final bool isFollowRequested;
  final bool isCurrentUser;

  RecommendedAccount({
    required this.uid,
    required this.username,
    required this.displayName,
    this.avatarUrl,
    this.followerCount = 0,
    this.isVerified = false,
    this.isPrivate = false,
    this.isFollowing = false,
    this.isFollowRequested = false,
    this.isCurrentUser = false,
  });

  factory RecommendedAccount.fromJson(Map<String, dynamic> json) {
    return RecommendedAccount(
      uid: json['uid'] ?? '',
      username: json['username'] ?? '',
      displayName: json['displayName'] ?? '',
      avatarUrl: json['avatarUrl'],
      followerCount: json['followerCount'] ?? 0,
      isVerified: json['isVerified'] ?? false,
      isPrivate: json['isPrivate'] ?? false,
      isFollowing: json['isFollowing'] ?? false,
      isFollowRequested: json['isFollowRequested'] ?? false,
      isCurrentUser: json['isCurrentUser'] ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'uid': uid,
      'username': username,
      'displayName': displayName,
      'avatarUrl': avatarUrl,
      'followerCount': followerCount,
      'isVerified': isVerified,
      'isPrivate': isPrivate,
      'isFollowing': isFollowing,
      'isFollowRequested': isFollowRequested,
      'isCurrentUser': isCurrentUser,
    };
  }

  RecommendedAccount copyWith({
    String? uid,
    String? username,
    String? displayName,
    String? avatarUrl,
    int? followerCount,
    bool? isVerified,
    bool? isPrivate,
    bool? isFollowing,
    bool? isFollowRequested,
    bool? isCurrentUser,
  }) {
    return RecommendedAccount(
      uid: uid ?? this.uid,
      username: username ?? this.username,
      displayName: displayName ?? this.displayName,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      followerCount: followerCount ?? this.followerCount,
      isVerified: isVerified ?? this.isVerified,
      isPrivate: isPrivate ?? this.isPrivate,
      isFollowing: isFollowing ?? this.isFollowing,
      isFollowRequested: isFollowRequested ?? this.isFollowRequested,
      isCurrentUser: isCurrentUser ?? this.isCurrentUser,
    );
  }

  String get formattedFollowerCount {
    if (followerCount >= 1000) {
      return '${(followerCount / 1000).toStringAsFixed(1)}K followers';
    }
    return '$followerCount followers';
  }
}

// ============================================================================
// Group / Channel / Community Model
// ============================================================================

enum SearchEntityType { group, channel, community }

extension SearchEntityTypeExtension on SearchEntityType {
  String get label {
    switch (this) {
      case SearchEntityType.group:
        return 'Group';
      case SearchEntityType.channel:
        return 'Channel';
      case SearchEntityType.community:
        return 'Community';
    }
  }
}

class Community {
  final String id;
  final String name;
  final String? iconUrl;
  final int memberCount;
  final bool isJoined;
  final SearchEntityType kind;
  final bool isPrivate;

  Community({
    required this.id,
    required this.name,
    this.iconUrl,
    this.memberCount = 0,
    this.isJoined = false,
    this.kind = SearchEntityType.community,
    this.isPrivate = false,
  });

  factory Community.fromJson(Map<String, dynamic> json) {
    final rawKind = json['kind']?.toString();
    final kind = SearchEntityType.values.firstWhere(
      (value) => value.name == rawKind,
      orElse: () => SearchEntityType.community,
    );
    return Community(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      iconUrl: json['iconUrl'],
      memberCount: json['memberCount'] ?? 0,
      isJoined: json['isJoined'] ?? false,
      kind: kind,
      isPrivate: json['isPrivate'] ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'iconUrl': iconUrl,
      'memberCount': memberCount,
      'isJoined': isJoined,
      'kind': kind.name,
      'isPrivate': isPrivate,
    };
  }

  Community copyWith({
    String? id,
    String? name,
    String? iconUrl,
    int? memberCount,
    bool? isJoined,
    SearchEntityType? kind,
    bool? isPrivate,
  }) {
    return Community(
      id: id ?? this.id,
      name: name ?? this.name,
      iconUrl: iconUrl ?? this.iconUrl,
      memberCount: memberCount ?? this.memberCount,
      isJoined: isJoined ?? this.isJoined,
      kind: kind ?? this.kind,
      isPrivate: isPrivate ?? this.isPrivate,
    );
  }

  // ChannelRepository only changes a counter; it does not persist a
  // subscription document. Search therefore never offers a channel action.
  bool get canToggleMembership => kind != SearchEntityType.channel;

  String get formattedMemberCount {
    final suffix = kind == SearchEntityType.channel ? 'subscribers' : 'members';
    if (memberCount >= 1000) {
      return '${(memberCount / 1000).toStringAsFixed(1)}K $suffix';
    }
    return '$memberCount $suffix';
  }
}

// ============================================================================
// Active Search Results
// ============================================================================

class SearchResults {
  final String query;
  final SearchFilterType filter;
  final List<RecommendedAccount> accounts;
  final List<PostModel> posts;
  final List<PopularHashtag> hashtags;
  final List<Community> communities;
  final bool hashtagCountsFromRecentPosts;

  const SearchResults({
    required this.query,
    required this.filter,
    this.accounts = const [],
    this.posts = const [],
    this.hashtags = const [],
    this.communities = const [],
    this.hashtagCountsFromRecentPosts = false,
  });

  bool get isEmpty {
    switch (filter) {
      case SearchFilterType.people:
        return accounts.isEmpty;
      case SearchFilterType.posts:
      case SearchFilterType.media:
        return posts.isEmpty;
      case SearchFilterType.hashtags:
        return hashtags.isEmpty;
      case SearchFilterType.communities:
        return communities.isEmpty;
    }
  }

  int get length {
    switch (filter) {
      case SearchFilterType.people:
        return accounts.length;
      case SearchFilterType.posts:
      case SearchFilterType.media:
        return posts.length;
      case SearchFilterType.hashtags:
        return hashtags.length;
      case SearchFilterType.communities:
        return communities.length;
    }
  }
}

// ============================================================================
// Search State Model
// ============================================================================

class SearchState {
  final String query;
  final SearchFilterType selectedFilter;
  final List<RecentSearch> recentSearches;
  final List<TrendingSearch> trendingSearches;
  final List<SuggestedQuery> suggestedQueries;
  final List<PopularHashtag> popularHashtags;
  final List<RecommendedAccount> recommendedAccounts;
  final List<Community> recommendedCommunities;
  final SearchResults? searchResults;
  final bool isSearchLoading;
  final String? searchError;
  final bool isDiscoveryLoading;
  final String? discoveryError;
  final String? actionError;
  final Set<String> pendingFollowUids;
  final Set<String> pendingMembershipIds;

  SearchState({
    this.query = '',
    this.selectedFilter = SearchFilterType.posts,
    this.recentSearches = const [],
    this.trendingSearches = const [],
    this.suggestedQueries = const [],
    this.popularHashtags = const [],
    this.recommendedAccounts = const [],
    this.recommendedCommunities = const [],
    this.searchResults,
    this.isSearchLoading = false,
    this.searchError,
    this.isDiscoveryLoading = false,
    this.discoveryError,
    this.actionError,
    this.pendingFollowUids = const {},
    this.pendingMembershipIds = const {},
  });

  factory SearchState.initial() {
    return SearchState();
  }

  bool get isLoading => isSearchLoading || isDiscoveryLoading;

  SearchState copyWith({
    String? query,
    SearchFilterType? selectedFilter,
    List<RecentSearch>? recentSearches,
    List<TrendingSearch>? trendingSearches,
    List<SuggestedQuery>? suggestedQueries,
    List<PopularHashtag>? popularHashtags,
    List<RecommendedAccount>? recommendedAccounts,
    List<Community>? recommendedCommunities,
    SearchResults? searchResults,
    bool clearSearchResults = false,
    bool? isSearchLoading,
    String? searchError,
    bool clearSearchError = false,
    bool? isDiscoveryLoading,
    String? discoveryError,
    bool clearDiscoveryError = false,
    String? actionError,
    bool clearActionError = false,
    Set<String>? pendingFollowUids,
    Set<String>? pendingMembershipIds,
  }) {
    return SearchState(
      query: query ?? this.query,
      selectedFilter: selectedFilter ?? this.selectedFilter,
      recentSearches: recentSearches ?? this.recentSearches,
      trendingSearches: trendingSearches ?? this.trendingSearches,
      suggestedQueries: suggestedQueries ?? this.suggestedQueries,
      popularHashtags: popularHashtags ?? this.popularHashtags,
      recommendedAccounts: recommendedAccounts ?? this.recommendedAccounts,
      recommendedCommunities:
          recommendedCommunities ?? this.recommendedCommunities,
      searchResults:
          clearSearchResults ? null : (searchResults ?? this.searchResults),
      isSearchLoading: isSearchLoading ?? this.isSearchLoading,
      searchError: clearSearchError ? null : (searchError ?? this.searchError),
      isDiscoveryLoading: isDiscoveryLoading ?? this.isDiscoveryLoading,
      discoveryError:
          clearDiscoveryError ? null : (discoveryError ?? this.discoveryError),
      actionError: clearActionError ? null : (actionError ?? this.actionError),
      pendingFollowUids: pendingFollowUids ?? this.pendingFollowUids,
      pendingMembershipIds: pendingMembershipIds ?? this.pendingMembershipIds,
    );
  }
}
