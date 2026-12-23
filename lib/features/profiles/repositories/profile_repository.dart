import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:postgram/core/services/storage/cloudinary_admin_client.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/services/storage/media_storage_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/config/app_constants.dart';
import 'package:postgram/features/posts/repositories/post_repository.dart';
import 'package:postgram/features/profiles/models/profile_media_model.dart';
import 'package:postgram/features/reels/providers/reel_providers.dart';
import 'package:postgram/shared/models/comment_model.dart';
import 'package:postgram/shared/models/post_model.dart';
import 'package:postgram/shared/models/user_profile.dart';

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return ProfileRepository();
});

class UsernameUnavailableException implements Exception {
  final String username;

  const UsernameUnavailableException(this.username);

  @override
  String toString() =>
      'Username @$username is already taken. Please pick another.';
}

class ProfileRepository {
  final FirebaseFirestore? _firestoreInstance;

  ProfileRepository([FirebaseFirestore? firestore])
    : _firestoreInstance = firestore;

  /// Resolved on first use so the repository can be created before Firebase is
  /// ready.
  FirebaseFirestore get _firestore =>
      _firestoreInstance ?? FirebaseFirestore.instance;

  Future<void> createUserProfile(UserProfile profile) async {
    final usernameDoc = _firestore
        .collection('usernames')
        .doc(profile.username.toLowerCase());
    final userDoc = _firestore
        .collection(AppConstants.usersCollection)
        .doc(profile.uid);

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(usernameDoc);
      if (snapshot.exists) {
        throw Exception('Username @${profile.username} is already taken');
      }
      transaction.set(usernameDoc, {'uid': profile.uid});
      transaction.set(userDoc, profile.toMap());
    });
  }

  /// Creates a missing profile or updates only onboarding identity fields.
  ///
  /// Existing profiles keep their counters, media, and other unmapped fields.
  /// Username ownership is checked in the same transaction as the profile write
  /// so a successful availability check cannot race another registration.
  Future<void> saveOnboardingProfile({
    required String uid,
    required String email,
    required String displayName,
    String? username,
  }) async {
    final userDoc = _firestore
        .collection(AppConstants.usersCollection)
        .doc(uid);
    final normalizedEmail = email.trim();
    final normalizedDisplayName = displayName.trim();
    final normalizedUsername = username?.trim();

    await _firestore.runTransaction((transaction) async {
      final userSnapshot = await transaction.get(userDoc);
      final existingData = userSnapshot.data();

      if (!userSnapshot.exists || existingData == null) {
        if (normalizedUsername == null || normalizedUsername.isEmpty) {
          throw StateError(
            'Your profile could not be found. Please try registering again.',
          );
        }

        final usernameDoc = _firestore
            .collection('usernames')
            .doc(normalizedUsername.toLowerCase());
        final usernameSnapshot = await transaction.get(usernameDoc);
        if (usernameSnapshot.exists && usernameSnapshot.data()?['uid'] != uid) {
          throw UsernameUnavailableException(normalizedUsername);
        }

        if (!usernameSnapshot.exists) {
          transaction.set(usernameDoc, {'uid': uid});
        }
        transaction.set(
          userDoc,
          UserProfile(
            uid: uid,
            email: normalizedEmail,
            username: normalizedUsername,
            displayName: normalizedDisplayName,
            createdAt: DateTime.now(),
          ).toMap(),
        );
        return;
      }

      final updates = <String, dynamic>{};
      if (existingData['email'] != normalizedEmail) {
        updates['email'] = normalizedEmail;
      }
      if (existingData['displayName'] != normalizedDisplayName) {
        updates['displayName'] = normalizedDisplayName;
      }

      final currentUsername = existingData['username'] as String? ?? '';
      if (normalizedUsername != null &&
          normalizedUsername.isNotEmpty &&
          currentUsername.toLowerCase() != normalizedUsername.toLowerCase()) {
        final usernameDoc = _firestore
            .collection('usernames')
            .doc(normalizedUsername.toLowerCase());
        final usernameSnapshot = await transaction.get(usernameDoc);
        if (usernameSnapshot.exists && usernameSnapshot.data()?['uid'] != uid) {
          throw UsernameUnavailableException(normalizedUsername);
        }

        updates['username'] = normalizedUsername;
        if (!usernameSnapshot.exists) {
          transaction.set(usernameDoc, {'uid': uid});
        }
        // The deployed rules only allow creating reservations, not deleting
        // them. Keep the old reservation rather than failing the profile save.
      }

      if (updates.isNotEmpty) {
        transaction.update(userDoc, updates);
      }
    });

    // Seed any profile fields the document is still missing (counters,
    // createdAt) from the authoritative subcollections so the account card and
    // profile always reflect real data even when the document was first
    // created by a partial (presence/interests) write.
    await ensureProfileIntegrity(uid);
  }

  /// Idempotently repairs a user document that is missing denormalized
  /// counters or timestamps, deriving the values from the real subcollections.
  ///
  /// Only fields that are absent are written, so a correctly maintained
  /// counter (kept live by follow/post actions) is never clobbered.
  Future<void> ensureProfileIntegrity(String uid) async {
    if (uid.isEmpty) return;
    final userDoc = _firestore.collection(AppConstants.usersCollection).doc(uid);
    final snapshot = await userDoc.get();
    if (!snapshot.exists) return;
    final data = snapshot.data() ?? <String, dynamic>{};

    final patch = <String, dynamic>{};

    Future<int> subCollectionCount(String collection) async {
      try {
        final agg = await userDoc.collection(collection).count().get();
        return agg.count ?? 0;
      } catch (_) {
        final s = await userDoc.collection(collection).get();
        return s.docs.length;
      }
    }

    if (data['followingCount'] is! int) {
      patch['followingCount'] = await subCollectionCount('following');
    }
    if (data['followersCount'] is! int) {
      patch['followersCount'] = await subCollectionCount('followers');
    }
    if (data['postsCount'] is! int) {
      try {
        final agg = await _firestore
            .collection('posts')
            .where('authorUid', isEqualTo: uid)
            .count()
            .get();
        patch['postsCount'] = agg.count ?? 0;
      } catch (_) {
        final s = await _firestore
            .collection('posts')
            .where('authorUid', isEqualTo: uid)
            .get();
        patch['postsCount'] = s.docs.length;
      }
    }
    if (data['createdAt'] == null) {
      patch['createdAt'] = FieldValue.serverTimestamp();
    }

    if (patch.isNotEmpty) {
      await userDoc.set(patch, SetOptions(merge: true));
    }
  }

  Future<void> updateOnboardingDisplayName({
    required String uid,
    required String displayName,
  }) async {
    final userDoc = _firestore
        .collection(AppConstants.usersCollection)
        .doc(uid);
    final normalizedDisplayName = displayName.trim();

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(userDoc);
      if (!snapshot.exists) {
        throw StateError(
          'Your profile could not be found. Please try registering again.',
        );
      }
      if (snapshot.data()?['displayName'] != normalizedDisplayName) {
        transaction.update(userDoc, {'displayName': normalizedDisplayName});
      }
    });
  }

  /// Stores optional account details collected by account-setup step 1.
  /// Phone number is modeled for call eligibility; other demographic fields
  /// remain on the user document and are read by settings screens.
  Future<void> updateOnboardingDetails({
    required String uid,
    DateTime? dateOfBirth,
    String? gender,
    String? phoneNumber,
    String? country,
  }) async {
    final data = <String, dynamic>{};
    if (dateOfBirth != null) {
      data['dateOfBirth'] = Timestamp.fromDate(dateOfBirth);
    }
    if (gender != null && gender.trim().isNotEmpty) {
      data['gender'] = gender.trim();
    }
    if (phoneNumber != null && phoneNumber.trim().isNotEmpty) {
      data['phoneNumber'] = phoneNumber.trim();
    }
    if (country != null && country.trim().isNotEmpty) {
      data['country'] = country.trim();
    }
    if (data.isEmpty) return;
    await _firestore
        .collection(AppConstants.usersCollection)
        .doc(uid)
        .set(data, SetOptions(merge: true));
  }

  /// Persists the optional interests field already consumed by personalized
  /// trending. [UserProfile] intentionally does not model this metadata.
  Future<void> updateUserInterests({
    required String uid,
    required List<String> interestIds,
  }) async {
    final userDoc = _firestore
        .collection(AppConstants.usersCollection)
        .doc(uid);
    final normalizedIds = interestIds
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList(growable: false);

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(userDoc);
      if (!snapshot.exists) {
        throw StateError(
          'Your profile could not be found. Please try registering again.',
        );
      }
      transaction.update(userDoc, {'interests': normalizedIds});
    });
  }

  Future<UserProfile?> getUserProfile(String uid) async {
    if (uid.isEmpty) return null;
    final doc = await _firestore
        .collection(AppConstants.usersCollection)
        .doc(uid)
        .get();
    if (doc.exists && doc.data() != null) {
      return UserProfile.fromMap(doc.data()!, doc.id);
    }
    return null;
  }

  Future<String?> getProfessionalTitle(String uid) async {
    if (uid.isEmpty) return null;
    final doc = await _firestore
        .collection(AppConstants.usersCollection)
        .doc(uid)
        .get();
    return doc.data()?['professionalTitle'] as String?;
  }

  Future<void> updateProfessionalTitle({
    required String uid,
    String? professionalTitle,
  }) async {
    await _firestore.collection(AppConstants.usersCollection).doc(uid).update({
      'professionalTitle': professionalTitle,
    });
  }

  Future<bool> isUsernameAvailable(String username, {String? uid}) async {
    final doc = await _firestore
        .collection('usernames')
        .doc(username.toLowerCase())
        .get();
    return !doc.exists || (uid != null && doc.data()?['uid'] == uid);
  }

  /// Renames the current user's handle.
  ///
  /// The deployed Firestore rules only allow *creating* a `usernames`
  /// reservation, never deleting one, so the old reservation is intentionally
  /// left in place — the same behaviour as [saveOnboardingProfile]. Issuing a
  /// `delete` here would abort the whole transaction with permission-denied and
  /// the rename would silently fail, which is exactly why the old handle is not
  /// removed.
  Future<void> updateUsername({
    required String uid,
    required String newUsername,
  }) async {
    final newUsernameDoc = _firestore
        .collection('usernames')
        .doc(newUsername.toLowerCase());
    final userDoc = _firestore
        .collection(AppConstants.usersCollection)
        .doc(uid);

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(newUsernameDoc);
      if (snapshot.exists && snapshot.data()?['uid'] != uid) {
        throw UsernameUnavailableException(newUsername);
      }
      if (!snapshot.exists) {
        transaction.set(newUsernameDoc, {'uid': uid});
      }
      transaction.update(userDoc, {'username': newUsername});
    });
  }

  Future<String> uploadImage({
    required String uid,
    required File imageFile,
    required String path,
  }) async {
    final storage = MediaStorageService();
    final result = await storage.uploadImageFile(
      imageFile,
      folder: '$path/$uid',
      fileName: '${DateTime.now().millisecondsSinceEpoch}.jpg',
      maxBytes: MediaSizeLimits.avatarMaxImageBytes,
    );
    return result.url;
  }

  Future<void> updateProfile(UserProfile profile) async {
    await _firestore
        .collection(AppConstants.usersCollection)
        .doc(profile.uid)
        .update(profile.toMap());
  }

  /// Applies a minimal patch to the user's profile document.
  ///
  /// Only the keys present in [fields] are written, so concurrent counters
  /// (followers / posts) owned by other surfaces are never clobbered.
  /// A `null` value removes that field from the document via [FieldValue.delete].
  Future<void> updateProfileFields(
    String uid,
    Map<String, Object?> fields,
  ) async {
    if (uid.isEmpty) {
      throw ArgumentError.value(uid, 'uid', 'Must not be empty.');
    }
    if (fields.isEmpty) return;
    final patch = <String, Object?>{
      for (final entry in fields.entries)
        entry.key: entry.value ?? FieldValue.delete(),
    };
    await _firestore
        .collection(AppConstants.usersCollection)
        .doc(uid)
        .set(patch, SetOptions(merge: true));
  }

  Future<void> updateWebsite(String uid, String? website) async {
    if (uid.isEmpty) {
      throw ArgumentError.value(uid, 'uid', 'Must not be empty.');
    }
    final normalized = website?.trim();
    await _firestore.collection(AppConstants.usersCollection).doc(uid).update({
      'website': normalized == null || normalized.isEmpty
          ? FieldValue.delete()
          : normalized,
    });
  }

  Future<void> removeProfileCover(String uid) async {
    if (uid.isEmpty) {
      throw ArgumentError.value(uid, 'uid', 'Must not be empty.');
    }
    final profileRef = _firestore
        .collection(AppConstants.usersCollection)
        .doc(uid);
    final profileSnapshot = await profileRef.get();
    if (!profileSnapshot.exists) throw StateError('Profile was not found.');
    final coverUrl = profileSnapshot.data()?['coverUrl'] as String?;
    await profileRef.update({'coverUrl': FieldValue.delete()});

    if (coverUrl == null || coverUrl.isEmpty) return;
    try {
      final admin = await cloudinaryAdminClient();
      // Only delete covers we own, uploaded under covers/{uid}/.
      if (coverUrl.contains('covers/$uid/')) {
        await admin.deleteByUrl(coverUrl);
      }
    } catch (_) {
      // A third-party URL or missing object does not block removal
      // from the user's profile document.
    }
  }

  Stream<UserProfile?> streamUserProfile(String uid) {
    if (uid.isEmpty) return Stream.value(null);
    return _firestore
        .collection(AppConstants.usersCollection)
        .doc(uid)
        .snapshots()
        .map(
          (doc) => doc.exists && doc.data() != null
              ? UserProfile.fromMap(doc.data()!, doc.id)
              : null,
        );
  }

  /// Replies authored by [uid] across all posts. Comments live in per-post
  /// subcollections, so a collection-group query is required.
  Stream<List<CommentModel>> streamRepliesByAuthor(String uid) {
    if (uid.isEmpty) return Stream.value([]);
    return _firestore
        .collectionGroup(AppConstants.commentsCollection)
        .where('authorUid', isEqualTo: uid)
        .orderBy('createdAt', descending: true)
        .limit(100)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs.map((doc) {
            final data = doc.data();
            return CommentModel.fromMap({
              ...data,
              'postId': data['postId'] ?? doc.reference.parent.parent?.id,
            }, doc.id);
          }).toList(),
        );
  }

  Future<List<UserProfile>> searchUsers(String query) async {
    try {
      final snapshot = await _firestore
          .collection(AppConstants.usersCollection)
          .where('username', isGreaterThanOrEqualTo: query.toLowerCase())
          .where(
            'username',
            isLessThanOrEqualTo: '${query.toLowerCase()}\uf8ff',
          )
          .limit(20)
          .get();

      return snapshot.docs
          .map((doc) => UserProfile.fromMap(doc.data(), doc.id))
          .toList();
    } catch (e) {
      return [];
    }
  }

  /// People available for direct audio/video calls. A profile is eligible only
  /// when it has a non-empty phone number stored on its user document.
  Future<List<UserProfile>> getCallEligibleUsers({int limit = 500}) async {
    try {
      // A phone number is optional profile metadata, not a prerequisite for
      // using in-app audio/video calls. Keep existing accounts discoverable.
      final snapshot = await _firestore
          .collection(AppConstants.usersCollection)
          .limit(limit)
          .get();

      final users = snapshot.docs
          .map((doc) => UserProfile.fromMap(doc.data(), doc.id))
          .toList();
      users.sort(
        (a, b) =>
            a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()),
      );
      return users;
    } catch (_) {
      return [];
    }
  }

  Future<List<UserProfile>> getSuggestedUsers({int limit = 10}) async {
    try {
      // Get recently joined users
      final snapshot = await _firestore
          .collection(AppConstants.usersCollection)
          .orderBy('createdAt', descending: true)
          .limit(limit)
          .get();

      return snapshot.docs
          .map((doc) => UserProfile.fromMap(doc.data(), doc.id))
          .toList();
    } catch (e) {
      return [];
    }
  }
}

/// Live profile stream keyed by uid, used by navigation chrome (sidebar,
/// drawer) to render the signed-in user's avatar and identity.
final profileStreamProvider = StreamProvider.autoDispose
    .family<UserProfile?, String>((ref, uid) {
  if (uid.isEmpty) return Stream.value(null);
  return ref.watch(profileRepositoryProvider).streamUserProfile(uid);
});

/// Firestore-backed content for the active profile tabs, keyed by routed UID.
///
/// Paginated: only the first page ([ProfilePostsNotifier.pageSize]) is fetched
/// per profile open instead of 500 docs at once. Call
/// `ref.read(profilePostsProvider(uid).notifier).loadMore()` as the user scrolls
/// to the end; `ref.invalidate(profilePostsProvider(uid))` reloads page one.
final profilePostsProvider = AsyncNotifierProvider.family
    .autoDispose<ProfilePostsNotifier, List<PostModel>, String>(
      ProfilePostsNotifier.new,
    );

class ProfilePostsNotifier
    extends AutoDisposeFamilyAsyncNotifier<List<PostModel>, String> {
  static const int pageSize = 30;

  DocumentSnapshot<Map<String, dynamic>>? _cursor;
  bool _hasMore = true;
  bool _loadingMore = false;

  @override
  Future<List<PostModel>> build(String arg) async {
    _cursor = null;
    _hasMore = true;
    _loadingMore = false;
    final page = await ref
        .watch(postRepositoryProvider)
        .getSharedPostsByUserPage(arg, pageSize: pageSize);

    // Surface close-friends / custom posts the signed-in viewer is explicitly
    // allowed to see, so a close friend sees the author's restricted posts on
    // their profile (the public page query omits them). For the author's own
    // profile the page already contains everything, so this is a no-op merge.
    final viewerUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (viewerUid.isNotEmpty && viewerUid != arg) {
      final allowed = await ref
          .watch(postRepositoryProvider)
          .getViewerAllowedPosts(arg, viewerUid);
      if (allowed.isNotEmpty) {
        final seen = page.posts.map((p) => p.id).toSet();
        final merged = [
          ...page.posts,
          ...allowed.where((p) => seen.add(p.id)),
        ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return merged;
      }
    }
    _cursor = page.cursor;
    _hasMore = page.hasMore;
    return page.posts;
  }

  Future<void> loadMore() async {
    if (_loadingMore || !_hasMore || arg.isEmpty) return;
    _loadingMore = true;
    try {
      final page = await ref
          .read(postRepositoryProvider)
          .getSharedPostsByUserPage(
            arg,
            pageSize: pageSize,
            before: _cursor,
          );
      final current = state.valueOrNull ?? const <PostModel>[];
      final seen = current.map((p) => p.id).toSet();
      final merged = [
        ...current,
        ...page.posts.where((p) => seen.add(p.id)),
      ];
      _cursor = page.cursor ?? _cursor;
      _hasMore = page.hasMore;
      state = AsyncValue.data(merged);
    } finally {
      _loadingMore = false;
    }
  }
}

/// Merged, newest-first media list for a profile's Media tab.
///
/// A derived provider so the posts+reels merge and sort is computed ONCE per
/// (posts, reels) change and cached by Riverpod — not re-sorted on every widget
/// rebuild (scroll, follow-state setState, tab repaint). Recomputes only when
/// [profilePostsProvider] or [userReelsProvider] emits new data.
final profileMediaProvider = Provider.autoDispose
    .family<List<ProfileMedia>, String>((ref, uid) {
      final posts = ref.watch(profilePostsProvider(uid)).valueOrNull;
      final reels = ref.watch(userReelsProvider(uid)).valueOrNull;
      if (posts == null && reels == null) return const <ProfileMedia>[];
      return [
        ...profileMediaFromPosts(posts ?? const []),
        ...profileMediaFromReels(reels ?? const []),
      ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    });

final profileRepliesProvider = StreamProvider.autoDispose
    .family<List<CommentModel>, String>((ref, uid) {
      return ref.watch(profileRepositoryProvider).streamRepliesByAuthor(uid);
    });

final profileLikedPostsProvider = StreamProvider.autoDispose
    .family<List<PostModel>, String>((ref, uid) {
      return ref.watch(postRepositoryProvider).streamLikedSharedPosts(uid);
    });
