import 'dart:async' show StreamController, StreamSubscription;
import 'dart:io' show File;
import 'dart:typed_data' show Uint8List;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:postgram/core/services/storage/cloudinary_admin_client.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/services/storage/media_storage_service.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:postgram/core/config/app_constants.dart';
import 'package:postgram/shared/models/story_model.dart';
import 'package:postgram/shared/models/story_question_sticker.dart';

final storiesRepositoryProvider = Provider<StoriesRepository>((ref) {
  return StoriesRepository(
    FirebaseFirestore.instance,
    auth: FirebaseAuth.instance,
  );
});

/// Live, unexpired stories shared by discovery, the home rail, and the viewer.
final activeStoriesProvider =
    StreamProvider.autoDispose<List<StoryModel>>((ref) {
  return ref.watch(storiesRepositoryProvider).streamActiveStories();
});

/// A repository failure with a message that is safe to show in the UI.
class StoryUploadException implements Exception {
  const StoryUploadException(this.message, {this.cause, this.stackTrace});

  final String message;
  final Object? cause;
  final StackTrace? stackTrace;

  @override
  String toString() => message;
}

class StoriesRepository {
  final FirebaseFirestore _firestore;
  final FirebaseAuth? _auth;

  StoriesRepository(this._firestore, {FirebaseAuth? auth}) : _auth = auth;

  String? get _currentUid {
    final auth = _auth;
    if (auth != null) return auth.currentUser?.uid;
    try {
      return FirebaseAuth.instance.currentUser?.uid;
    } catch (_) {
      return null;
    }
  }

  /// Uploads the selected media and only reports success after the story
  /// document containing its download URL and media type has been saved.
  Future<StoryModel> uploadStory({
    required String authorUid,
    required String authorUsername,
    required String authorDisplayName,
    String? authorPhotoUrl,
    required XFile mediaFile,
    required StoryMediaType mediaType,
    String? caption,
    String audience = 'everyone',
    List<String> allowedViewerUids = const [],
    StoryQuestionSticker? questionSticker,
    bool saveToArchive = true,
    void Function(double? progress)? onUploadProgress,
  }) async {
    final extension = _storageExtension(mediaFile, mediaType);
    final contentType = _storageContentType(mediaFile, mediaType, extension);
    final fileName = '${DateTime.now().millisecondsSinceEpoch}.$extension';
    final folder = 'stories/$authorUid';

    late final Uint8List bytes;
    try {
      if (kIsWeb) {
        bytes = await mediaFile.readAsBytes();
      } else {
        final file = File(mediaFile.path);
        if (!await file.exists() || await file.length() == 0) {
          throw const StoryUploadException(
            'The selected media file is missing or empty.',
          );
        }
        bytes = await file.readAsBytes();
      }
      if (bytes.isEmpty) {
        throw const StoryUploadException('The selected media file is empty.');
      }
    } on StoryUploadException {
      rethrow;
    } catch (error, stackTrace) {
      throw StoryUploadException(
        'The selected media could not be read. Please try again.',
        cause: error,
        stackTrace: stackTrace,
      );
    }

    late final MediaUploadResult uploadResult;
    String mediaUrl;
    try {
      final mediaStorage = MediaStorageService();
      uploadResult = mediaType == StoryMediaType.video
          ? await mediaStorage.uploadVideoBytes(
              bytes,
              folder: folder,
              fileName: fileName,
              contentType: contentType,
              maxBytes: MediaSizeLimits.storyMaxVideoBytes,
              onProgress: (p) => onUploadProgress?.call(p),
            )
          : await mediaStorage.uploadImageBytes(
              bytes,
              folder: folder,
              fileName: fileName,
              contentType: contentType,
              maxBytes: MediaSizeLimits.postMaxImageBytes,
              onProgress: (p) => onUploadProgress?.call(p),
            );
      mediaUrl = uploadResult.url;
      onUploadProgress?.call(1);
    } catch (error, stackTrace) {
      throw StoryUploadException(
        'The media upload did not finish. Check your connection and try again.',
        cause: error,
        stackTrace: stackTrace,
      );
    }

    final docRef = _firestore.collection(AppConstants.storiesCollection).doc();
    final now = DateTime.now();
    final expiresAt = now.add(
      const Duration(hours: AppConstants.storyDurationHours),
    );

    var effectiveAllowedUids = allowedViewerUids;
    if (audience == 'closeFriends' && effectiveAllowedUids.isEmpty) {
      try {
        final closeFriendsSnap = await _firestore
            .collection(AppConstants.usersCollection)
            .doc(authorUid)
            .collection('closeFriends')
            .get();
        effectiveAllowedUids = closeFriendsSnap.docs.map((d) => d.id).toList();
      } catch (_) {
        // Fall back to the provided list if closeFriends cannot be read.
      }
    }

    final story = StoryModel(
      id: docRef.id,
      authorUid: authorUid,
      authorUsername: authorUsername,
      authorDisplayName: authorDisplayName,
      authorPhotoUrl: authorPhotoUrl,
      mediaUrl: mediaUrl,
      mediaType: mediaType,
      caption: caption,
      audience: audience,
      allowedViewerUids: effectiveAllowedUids,
      questionSticker: questionSticker,
      createdAt: now,
      expiresAt: expiresAt,
      saveToArchive: saveToArchive,
    );

    try {
      await docRef.set(story.toMap());
    } catch (error, stackTrace) {
      await _deleteUploadedBestEffort(uploadResult.url);
      throw StoryUploadException(
        'The media uploaded, but the story could not be saved. Please try '
        'again.',
        cause: error,
        stackTrace: stackTrace,
      );
    }

    return story;
  }

  /// Best-effort cleanup of media that was uploaded but never published.
  Future<void> _deleteUploadedBestEffort(String url) async {
    if (url.isEmpty) return;
    try {
      final admin = await cloudinaryAdminClient();
      await admin.deleteByUrl(url);
    } catch (_) {
      // Preserve the original publication failure for the UI.
    }
  }

  String _storageExtension(XFile file, StoryMediaType mediaType) {
    final candidates = <String>[file.name, file.path];
    for (final candidate in candidates) {
      final normalized = candidate.split(RegExp(r'[?#]')).first.trim();
      final dotIndex = normalized.lastIndexOf('.');
      if (dotIndex < 0 || dotIndex == normalized.length - 1) continue;
      final extension = normalized.substring(dotIndex + 1).toLowerCase();
      if (RegExp(r'^[a-z0-9]{1,10}$').hasMatch(extension)) return extension;
    }
    return mediaType == StoryMediaType.video ? 'mp4' : 'jpg';
  }

  String _storageContentType(
    XFile file,
    StoryMediaType mediaType,
    String extension,
  ) {
    final pickedMimeType = file.mimeType?.trim().toLowerCase();
    if (pickedMimeType != null &&
        pickedMimeType.isNotEmpty &&
        pickedMimeType != 'application/octet-stream') {
      return pickedMimeType;
    }

    if (mediaType == StoryMediaType.video) {
      return switch (extension) {
        'webm' => 'video/webm',
        'mov' => 'video/quicktime',
        'mkv' => 'video/x-matroska',
        '3gp' => 'video/3gpp',
        'avi' => 'video/x-msvideo',
        _ => 'video/mp4',
      };
    }

    return switch (extension) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      'heic' || 'heif' => 'image/heic',
      'bmp' => 'image/bmp',
      'avif' => 'image/avif',
      _ => 'image/jpeg',
    };
  }

  /// Returns this user's stored stories for the highlight picker. The UI filters
  /// expired stories and preserves Firestore's actual media URLs.
  Future<List<StoryModel>> getCurrentUserStories(String authorUid) async {
    final snapshot = await _firestore
        .collection(AppConstants.storiesCollection)
        .where('authorUid', isEqualTo: authorUid)
        .orderBy('createdAt', descending: true)
        .limit(100)
        .get();
    return snapshot.docs
        .map((doc) => StoryModel.fromMap(doc.data(), doc.id))
        .toList();
  }

  Stream<List<StoryModel>> streamArchivedStories(String authorUid) => _firestore
      .collection('story_archive')
      .where('authorUid', isEqualTo: authorUid)
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((snapshot) => snapshot.docs
          .map((doc) => StoryModel.fromMap(doc.data(), doc.id))
          .toList());

  Future<void> deleteArchivedStory({
    required String storyId,
    required String authorUid,
    required String currentUid,
  }) async {
    if (authorUid != currentUid) {
      throw StateError('Only the story owner can delete an archived story.');
    }
    final archiveRef = _firestore.collection('story_archive').doc(storyId);
    final snapshot = await archiveRef.get();
    final data = snapshot.data();
    if (data == null || data['authorUid'] != currentUid) {
      throw StateError('Archived story was not found.');
    }
    final mediaUrl = data['mediaUrl']?.toString() ?? '';
    if (mediaUrl.isNotEmpty) {
      await _deleteUploadedBestEffort(mediaUrl);
    }
    await archiveRef.delete();
  }

  // ---------------------------------------------------------------------------
  // Dynamic archive system
  // ---------------------------------------------------------------------------

  /// The author's default "save expired stories to archive" preference.
  /// Defaults to true so existing accounts keep archiving.
  Future<bool> getAutoArchivePreference(String authorUid) async {
    final profile = await _firestore.collection('users').doc(authorUid).get();
    final value = profile.data()?['storyAutoArchive'];
    return value is bool ? value : true;
  }

  Future<void> setAutoArchivePreference(String authorUid, bool enabled) async {
    await _firestore
        .collection('users')
        .doc(authorUid)
        .set({'storyAutoArchive': enabled}, SetOptions(merge: true));
  }

  /// Copies an active story into `story_archive` and removes it from the live
  /// collection immediately (no waiting for the cleanup cron). Owner only.
  /// Returns the archived story id; throws if the story is missing or not owned.
  Future<String> archiveStoryNow({
    required String storyId,
    required String authorUid,
    required String currentUid,
  }) async {
    if (authorUid != currentUid) {
      throw StateError('Only the story owner can archive it.');
    }
    final activeRef =
        _firestore.collection(AppConstants.storiesCollection).doc(storyId);
    final snapshot = await activeRef.get();
    final data = snapshot.data();
    if (data == null) {
      // Already archived is a no-op so the UI can stay consistent.
      final existing =
          await _firestore.collection('story_archive').doc(storyId).get();
      if (existing.exists) return storyId;
      throw StateError('Story was not found.');
    }
    final archived = Map<String, dynamic>.from(data)
      ..['archivedAt'] = DateTime.now().toIso8601String()
      ..['saveToArchive'] = true;
    await _firestore.collection('story_archive').doc(storyId).set(archived);
    await activeRef.delete();
    return storyId;
  }

  /// Re-publishes an archived story as a fresh active story (new id, new
  /// expiry window). Keeps the original in the archive. Returns the new id.
  Future<String> reshareFromArchive({
    required String storyId,
    required String authorUid,
    required String currentUid,
  }) async {
    if (authorUid != currentUid) {
      throw StateError('Only the story owner can re-share it.');
    }
    final archivedRef = _firestore.collection('story_archive').doc(storyId);
    final snapshot = await archivedRef.get();
    final data = snapshot.data();
    if (data == null) {
      throw StateError('Archived story was not found.');
    }
    final now = DateTime.now();
    final newRef =
        _firestore.collection(AppConstants.storiesCollection).doc();
    final repost = Map<String, dynamic>.from(data)
      ..remove('archivedAt')
      ..['id'] = newRef.id
      ..['createdAt'] = now.toIso8601String()
      ..['expiresAt'] =
          now.add(const Duration(hours: AppConstants.storyDurationHours))
              .toIso8601String()
      // Viewer stats reset for a fresh share; the archive copy keeps history.
      ..['viewerUids'] = const <String>[];
    await newRef.set(repost);
    return newRef.id;
  }

  /// Client-side sweep: moves any of the author's expired stories into the
  /// archive (or deletes them when `saveToArchive` is false) without waiting
  /// for the scheduled function. Runs when the archive opens so it feels
  /// instant and works even where the cron is not deployed.
  /// Returns the number of stories archived.
  Future<int> autoArchiveExpiredOwn(String authorUid) async {
    final nowISO = DateTime.now().toIso8601String();
    final expired = await _firestore
        .collection(AppConstants.storiesCollection)
        .where('authorUid', isEqualTo: authorUid)
        .where('expiresAt', isLessThanOrEqualTo: nowISO)
        .limit(200)
        .get();
    if (expired.docs.isEmpty) return 0;

    int archivedCount = 0;
    for (final doc in expired.docs) {
      final data = doc.data();
      final save = data['saveToArchive'] is bool
          ? data['saveToArchive'] as bool
          : await getAutoArchivePreference(authorUid);
      if (save) {
        final archived = Map<String, dynamic>.from(data)
          ..['archivedAt'] = DateTime.now().toIso8601String()
          ..['saveToArchive'] = true;
        await _firestore
            .collection('story_archive')
            .doc(doc.id)
            .set(archived);
        archivedCount++;
      }
      await doc.reference.delete();
    }
    return archivedCount;
  }

  Future<String> getPreferredAudience(String authorUid) async {
    final profile = await _firestore.collection('users').doc(authorUid).get();
    final value = profile.data()?['storyAudience']?.toString();
    return {'everyone', 'followers', 'closeFriends', 'custom'}
            .contains(value)
        ? value!
        : 'everyone';
  }

  Future<List<String>> getPreferredAudienceUids(String authorUid) async {
    final profile = await _firestore.collection('users').doc(authorUid).get();
    return List<String>.from(profile.data()?['storyAudienceUids'] ?? []);
  }

  Future<StoryModel?> getStory(String storyId) async {
    var doc = await _firestore
        .collection(AppConstants.storiesCollection)
        .doc(storyId)
        .get();
    if (!doc.exists) {
      doc = await _firestore.collection('story_archive').doc(storyId).get();
    }
    if (!doc.exists || doc.data() == null) return null;
    return StoryModel.fromMap(doc.data()!, doc.id);
  }

  Stream<StoryModel?> streamStory(String storyId) => _firestore
      .collection(AppConstants.storiesCollection)
      .doc(storyId)
      .snapshots()
      .map((doc) => doc.exists && doc.data() != null
          ? StoryModel.fromMap(doc.data()!, doc.id)
          : null);

  Future<List<Map<String, dynamic>>> getStoryViewers(String storyId) async {
    final story = await getStory(storyId);
    if (story == null || story.viewerUids.isEmpty) return [];
    final profiles = await Future.wait(story.viewerUids
        .map((uid) => _firestore.collection('users').doc(uid).get()));
    return profiles.map((profile) {
      final data = profile.data() ?? <String, dynamic>{};
      return <String, dynamic>{
        'uid': profile.id,
        ...data,
      };
    }).toList();
  }

  Future<List<StoryModel>> getOwnStories(String authorUid) async {
    final active = await _firestore
        .collection(AppConstants.storiesCollection)
        .where('authorUid', isEqualTo: authorUid)
        .orderBy('createdAt', descending: true)
        .limit(100)
        .get();
    final archived = await _firestore
        .collection('story_archive')
        .where('authorUid', isEqualTo: authorUid)
        .orderBy('createdAt', descending: true)
        .limit(100)
        .get();
    final stories = [
      ...active.docs.map((doc) => StoryModel.fromMap(doc.data(), doc.id)),
      ...archived.docs.map((doc) => StoryModel.fromMap(doc.data(), doc.id)),
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return stories;
  }

  Future<void> markStoryAsViewed(String storyId, String viewerUid) async {
    final storyRef =
        _firestore.collection(AppConstants.storiesCollection).doc(storyId);
    await _firestore.runTransaction((transaction) async {
      final story = await transaction.get(storyRef);
      if (!story.exists) return;
      final viewers =
          List<String>.from(story.data()?['viewerUids'] ?? []);
      if (viewers.contains(viewerUid)) return;
      transaction.update(storyRef, {
        'viewerUids': [...viewers, viewerUid],
      });
    });
  }

  Future<void> submitQuestionResponse({
    required String storyId,
    required String viewerUid,
    required String answer,
  }) async {
    final cleaned = answer.trim();
    if (cleaned.isEmpty || cleaned.length > 500) {
      throw ArgumentError('Answer must contain 1 to 500 characters.');
    }
    await _firestore
        .collection(AppConstants.storiesCollection)
        .doc(storyId)
        .collection('question_responses')
        .doc(viewerUid)
        .set({
      'uid': viewerUid,
      'answer': cleaned,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<List<Map<String, dynamic>>> getQuestionResponses(
      String storyId) async {
    final responses = await _firestore
        .collection(AppConstants.storiesCollection)
        .doc(storyId)
        .collection('question_responses')
        .orderBy('createdAt', descending: true)
        .limit(100)
        .get();
    final profiles = await Future.wait(responses.docs.map(
      (response) => _firestore.collection('users').doc(response.id).get(),
    ));
    return List<Map<String, dynamic>>.generate(responses.docs.length, (index) {
      final response = responses.docs[index];
      final profile = profiles[index].data() ?? <String, dynamic>{};
      return {
        'uid': response.id,
        'answer': response.data()['answer']?.toString() ?? '',
        'createdAt': response.data()['createdAt'],
        'displayName': profile['displayName']?.toString() ??
            profile['username']?.toString() ??
            'Viewer',
        'username': profile['username']?.toString() ?? '',
        'photoUrl': profile['photoUrl']?.toString() ??
            profile['photoURL']?.toString() ??
            profile['avatarUrl']?.toString(),
      };
    });
  }

  Future<void> deleteStory(
    String storyId,
    String authorUid,
    String currentUid,
  ) async {
    if (authorUid != currentUid) {
      throw Exception('Unauthorized: Cannot delete another user\'s story');
    }
    await _firestore
        .collection(AppConstants.storiesCollection)
        .doc(storyId)
        .delete();
  }

  /// Streams active stories using audience-constrained queries so Firestore
  /// security rules (`canViewStory`) never reject hidden stories.
  Stream<List<StoryModel>> streamActiveStories() {
    final uid = _currentUid;
    final now = DateTime.now();
    final nowISO = now.toIso8601String();
    final storiesRef = _firestore.collection(AppConstants.storiesCollection);

    late final StreamController<List<StoryModel>> controller;
    final buckets = <String, List<StoryModel>>{};
    final subs = <StreamSubscription<dynamic>>[];
    final followerSubs = <StreamSubscription<dynamic>>[];

    void emitMerged() {
      if (controller.isClosed) return;
      final cutoff = DateTime.now();
      final byId = <String, StoryModel>{};
      for (final list in buckets.values) {
        for (final story in list) {
          if (story.expiresAt.isAfter(cutoff)) {
            byId[story.id] = story;
          }
        }
      }
      final merged = byId.values.toList()
        ..sort((a, b) => a.expiresAt.compareTo(b.expiresAt));
      controller.add(merged);
    }

    void listenBucket(String key, Query<Map<String, dynamic>> query) {
      subs.add(
        query.snapshots().listen(
          (snap) {
            buckets[key] = snap.docs
                .map((doc) => StoryModel.fromMap(doc.data(), doc.id))
                .toList();
            emitMerged();
          },
          onError: (Object error, StackTrace stackTrace) {
            if (!controller.isClosed && buckets.isEmpty) {
              controller.addError(error, stackTrace);
            }
          },
        ),
      );
    }

    controller = StreamController<List<StoryModel>>(
      onListen: () {
        // 1. Public stories (everyone)
        listenBucket(
          'everyone',
          storiesRef
              .where('audience', isEqualTo: 'everyone')
              .where('expiresAt', isGreaterThan: nowISO)
              .orderBy('expiresAt'),
        );

        if (uid == null || uid.isEmpty) return;

        // 2. Own stories (any audience)
        listenBucket(
          'own',
          storiesRef
              .where('authorUid', isEqualTo: uid)
              .where('expiresAt', isGreaterThan: nowISO)
              .orderBy('expiresAt'),
        );

        // 3. Custom stories where current user is explicitly allowed
        listenBucket(
          'custom',
          storiesRef
              .where('audience', isEqualTo: 'custom')
              .where('allowedViewerUids', arrayContains: uid)
              .where('expiresAt', isGreaterThan: nowISO)
              .orderBy('expiresAt'),
        );

        // 4. Close-friends stories where current user is in allowedViewerUids
        listenBucket(
          'closeFriends',
          storiesRef
              .where('audience', isEqualTo: 'closeFriends')
              .where('allowedViewerUids', arrayContains: uid)
              .where('expiresAt', isGreaterThan: nowISO)
              .orderBy('expiresAt'),
        );

        // 5. Followers-only stories from accounts the current user follows
        subs.add(
          _firestore
              .collection(AppConstants.usersCollection)
              .doc(uid)
              .collection('following')
              .snapshots()
              .listen(
            (followingSnap) {
              for (final sub in followerSubs) {
                sub.cancel();
              }
              followerSubs.clear();
              buckets.removeWhere((k, _) => k.startsWith('followers_'));

              final followedUids =
                  followingSnap.docs.map((d) => d.id).toList();
              if (followedUids.isEmpty) {
                emitMerged();
                return;
              }

              // Firestore `whereIn` supports up to 30 values per query.
              for (var i = 0; i < followedUids.length; i += 30) {
                final chunk = followedUids.sublist(
                  i,
                  (i + 30 > followedUids.length)
                      ? followedUids.length
                      : i + 30,
                );
                final bucketKey = 'followers_$i';
                followerSubs.add(
                  storiesRef
                      .where('authorUid', whereIn: chunk)
                      .where('audience', isEqualTo: 'followers')
                      .snapshots()
                      .listen(
                    (snap) {
                      buckets[bucketKey] = snap.docs
                          .map((doc) => StoryModel.fromMap(doc.data(), doc.id))
                          .toList();
                      emitMerged();
                    },
                    onError: (Object _, StackTrace __) {
                      // Non-fatal: keep other audience buckets active.
                    },
                  ),
                );
              }
            },
            onError: (Object _, StackTrace __) {
              // Non-fatal: keep other audience buckets active.
            },
          ),
        );
      // An author can list who follows them; reuse that so people who follow us
      // also get their followers-only stories (rules only allow reading
      // /users/{author}/followers/{me} for the caller).
      () async {
        try {
          final followersSnap = await _firestore
              .collection(AppConstants.usersCollection)
              .doc(uid)
              .collection('followers')
              .limit(200)
              .get();
          final followerUids =
              followersSnap.docs.map((d) => d.id).toList();
          if (followerUids.isEmpty || controller.isClosed) return;
          for (var i = 0; i < followerUids.length; i += 30) {
            final end =
                i + 30 > followerUids.length ? followerUids.length : i + 30;
            final chunk = followerUids.sublist(i, end);
            final sub = storiesRef
                .where('authorUid', whereIn: chunk)
                .where('audience', isEqualTo: 'followers')
                .where('expiresAt', isGreaterThan: nowISO)
                .orderBy('expiresAt')
                .snapshots()
                .listen(
              (snap) {
                buckets['followers_of_me_$i'] = snap.docs
                    .map((doc) => StoryModel.fromMap(doc.data(), doc.id))
                    .toList();
                emitMerged();
              },
              onError: (Object _, StackTrace __) {
                // Non-fatal: keep the other audience buckets active.
              },
            );
            followerSubs.add(sub);
          }
        } catch (_) {
          // Best effort: a rules denial must not break the story rail.
        }
      }();
      },
      onCancel: () async {
        for (final sub in subs) {
          await sub.cancel();
        }
        for (final sub in followerSubs) {
          await sub.cancel();
        }
      },
    );

    return controller.stream;
  }
}
