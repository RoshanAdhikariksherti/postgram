import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:postgram/core/config/app_constants.dart';
import 'package:postgram/features/discovery/models/user_suggestion_model.dart';

/// A single cursor-paginated page of ranked popular accounts.
class PopularAccountsPage {
  const PopularAccountsPage({
    required this.users,
    required this.cursor,
    required this.hasMore,
  });

  final List<UserSuggestionModel> users;

  /// Raw Firestore document to pass as `after` for the next page.
  final DocumentSnapshot? cursor;
  final bool hasMore;
}

/// ============================================================================
/// POPULAR ACCOUNTS REPOSITORY
/// ============================================================================
///
/// Dedicated, fully dynamic data source for the Popular Accounts surface.
/// Kept separate from [DiscoveryRepository] (which powers the personalized
/// "Suggested For You" graph) so the two concerns stay independent.
///
/// Ranking is the canonical `followersCount` (descending) for All / Verified /
/// Creators, and join date (`createdAt`) for New. Self, deactivated, and any
/// explicitly excluded (already-followed / pending-request) accounts are
/// dropped. Cursor pagination advances by raw documents so category filtering
/// never skips or repeats rows.
/// ============================================================================
class PopularAccountsRepository {
  PopularAccountsRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  String get _currentUserId => _auth.currentUser?.uid ?? '';

  Future<PopularAccountsPage> getPopularAccountsPage({
    required String category,
    int limit = 20,
    DocumentSnapshot? after,
    Set<String> excludeUids = const {},
  }) async {
    // Fetch a buffer so that after client-side category filtering + exclusions
    // we still usually return a full page.
    final fetchSize = (limit * 3).clamp(limit, 120);
    try {
      Query<Map<String, dynamic>> query =
          _firestore.collection(AppConstants.usersCollection);
      final isNew = category == 'New';
      query = isNew
          ? query.orderBy('createdAt', descending: true)
          : query.orderBy('followersCount', descending: true);
      if (after != null) {
        query = query.startAfterDocument(after);
      }
      query = query.limit(fetchSize);

      final snapshot = await query.get();
      if (snapshot.docs.isEmpty) {
        return const PopularAccountsPage(
          users: [],
          cursor: null,
          hasMore: false,
        );
      }

      final out = <UserSuggestionModel>[];
      for (final doc in snapshot.docs) {
        if (out.length >= limit) break;
        final data = doc.data();
        final id = doc.id;
        if (id.isEmpty || id == _currentUserId) continue;
        if (data['isDeactivated'] == true) continue;
        if ((data['username'] ?? '').toString().isEmpty) continue;
        if (excludeUids.contains(id)) continue;

        final model = UserSuggestionModel.fromMap({...data, 'id': id});
        switch (category) {
          case 'Verified':
            if (!model.isVerified) continue;
            break;
          case 'Creators':
            if ((model.bio ?? '').trim().isEmpty) continue;
            break;
          default:
            break;
        }
        out.add(model.copyWith(reason: SuggestionReason.popular));
      }

      // Advance the cursor by the last RAW document fetched so the next page
      // continues exactly where this one stopped.
      final lastRaw = snapshot.docs.last;
      final hasMore = snapshot.docs.length == fetchSize;

      return PopularAccountsPage(
        users: out,
        cursor: lastRaw,
        hasMore: hasMore,
      );
    } catch (_) {
      // Fallback: an unranked first page so the surface is never hard-broken.
      try {
        final fallback = await _firestore
            .collection(AppConstants.usersCollection)
            .limit(limit)
            .get();
        final users = fallback.docs
            .map((doc) =>
                UserSuggestionModel.fromMap({...doc.data(), 'id': doc.id}))
            .where((u) =>
                u.id.isNotEmpty &&
                u.id != _currentUserId &&
                !u.isDeactivated &&
                u.username.isNotEmpty &&
                !excludeUids.contains(u.id))
            .take(limit)
            .toList();
        return PopularAccountsPage(
          users: users,
          cursor: null,
          hasMore: false,
        );
      } catch (_) {
        return const PopularAccountsPage(
          users: [],
          cursor: null,
          hasMore: false,
        );
      }
    }
  }
}
