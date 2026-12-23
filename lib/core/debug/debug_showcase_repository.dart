import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/features/media/models/media_item_model.dart';
import 'package:postgram/features/system/repositories/system_status_repository.dart';
import 'package:postgram/shared/models/post_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

final debugShowcaseRepositoryProvider = Provider<DebugShowcaseRepository>((ref) {
  return DebugShowcaseRepository(
    firestore: FirebaseFirestore.instance,
    auth: FirebaseAuth.instance,
    systemStatusRepository: ref.watch(systemStatusRepositoryProvider),
  );
});

final debugDiagnosticsProvider =
    FutureProvider.autoDispose<DebugDiagnostics>((ref) {
  return ref.watch(debugShowcaseRepositoryProvider).loadDiagnostics();
});

class DebugDiagnostics {
  const DebugDiagnostics({
    required this.isSignedIn,
    this.uid,
    this.email,
    required this.firestoreReachable,
    required this.systemStatus,
    this.samplePost,
    this.sampleMedia,
    this.recentRoutes = const [],
  });

  final bool isSignedIn;
  final String? uid;
  final String? email;
  final bool firestoreReachable;
  final SystemStatus systemStatus;
  final PostModel? samplePost;
  final MediaItem? sampleMedia;
  final List<String> recentRoutes;
}

/// Backend helper for [ScreensGalleryScreen] and [CrosscheckShowcaseScreen]:
/// loads live Firebase Auth / Firestore diagnostics, fetches real Cloudinary-backed
/// sample post/media from Firestore when available, and persists debug navigation
/// state in SharedPreferences.
class DebugShowcaseRepository {
  DebugShowcaseRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    SystemStatusRepository? systemStatusRepository,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance,
        _systemStatus = systemStatusRepository ?? SystemStatusRepository();

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  final SystemStatusRepository _systemStatus;

  static const _recentRoutesKey = 'debug_recent_routes';
  static const _showcaseBatchKey = 'crosscheck_last_batch';

  Future<DebugDiagnostics> loadDiagnostics() async {
    final user = _auth.currentUser;
    final reachable = await _systemStatus.checkConnection();
    final status = await _systemStatus.fetchStatusOnce();
    final recent = await getRecentRoutes();

    PostModel? samplePost;
    MediaItem? sampleMedia;
    if (reachable) {
      try {
        final postsSnap = await _firestore
            .collection('posts')
            .orderBy('createdAt', descending: true)
            .limit(1)
            .get()
            .timeout(const Duration(seconds: 4));
        if (postsSnap.docs.isNotEmpty) {
          samplePost = PostModel.fromFirestore(postsSnap.docs.first);
          final firstMedia = samplePost.mediaUrls.isNotEmpty
              ? samplePost.mediaUrls.first
              : '';
          if (firstMedia.isNotEmpty) {
            sampleMedia = MediaItem(
              id: samplePost.id,
              userId: samplePost.authorUid,
              username: samplePost.authorUsername,
              mediaUrl: firstMedia,
              type: MediaType.image,
              createdAt: samplePost.createdAt,
              updatedAt: samplePost.createdAt,
            );
          }
        }
      } catch (_) {
        // Non-blocking fallback when posts collection is empty or restricted.
      }
    }

    return DebugDiagnostics(
      isSignedIn: user != null,
      uid: user?.uid,
      email: user?.email,
      firestoreReachable: reachable,
      systemStatus: status,
      samplePost: samplePost,
      sampleMedia: sampleMedia,
      recentRoutes: recent,
    );
  }

  Future<List<String>> getRecentRoutes() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getStringList(_recentRoutesKey) ?? const [];
    } catch (_) {
      return const [];
    }
  }

  Future<void> recordRouteVisit(String path) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final current = prefs.getStringList(_recentRoutesKey)?.toList() ?? [];
      current.remove(path);
      current.insert(0, path);
      if (current.length > 8) {
        current.removeRange(8, current.length);
      }
      await prefs.setStringList(_recentRoutesKey, current);
    } catch (_) {
      // Ignore persistence errors in debug tools.
    }
  }

  Future<String> getSavedShowcaseBatch() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_showcaseBatchKey) ?? 'All';
    } catch (_) {
      return 'All';
    }
  }

  Future<void> saveShowcaseBatch(String batch) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_showcaseBatchKey, batch);
    } catch (_) {
      // Ignore persistence errors.
    }
  }
}
