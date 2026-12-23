import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/services/storage/media_storage_service.dart';
import 'package:postgram/features/audio_library/models/audio_track_model.dart';

final audioLibraryRepositoryProvider = Provider<AudioLibraryRepository>((ref) {
  return AudioLibraryRepository(
      FirebaseFirestore.instance, FirebaseAuth.instance);
});

/// Firestore-backed audio library: browse, search, like, save and use counts.
class AudioLibraryRepository {
  AudioLibraryRepository(this._firestore, this._auth);

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  String get _uid => _auth.currentUser?.uid ?? '';

  CollectionReference<Map<String, dynamic>> get _tracks =>
      _firestore.collection('audio_tracks');

  /// Browse tracks for a tab. Filtering/sorting is client-side on the bounded
  /// fetch so the feature never depends on composite indexes.
  Future<List<AudioTrackModel>> fetchTracks({
    required String tab,
    String query = '',
  }) async {
    final uid = _uid;
    if (uid.isEmpty) throw StateError('Sign in to browse the audio library.');
    var snap =
        await _tracks.orderBy('createdAt', descending: true).limit(200).get();
    var tracks = snap.docs.map(AudioTrackModel.fromFirestore).toList();
    switch (tab) {
      case 'Trending':
        tracks = tracks.where((t) => t.isTrending).toList()
          ..sort((a, b) => b.usesCount.compareTo(a.usesCount));
      case 'Original Audio':
        tracks = tracks.where((t) => t.ownerUid == uid).toList();
      case 'Saved':
        tracks = tracks.where((t) => t.savedByUids.contains(uid)).toList();
      default:
        tracks.sort((a, b) => b.usesCount.compareTo(a.usesCount));
    }
    final q = query.trim().toLowerCase();
    if (q.isNotEmpty) {
      tracks = tracks
          .where((t) =>
              t.title.toLowerCase().contains(q) ||
              t.artist.toLowerCase().contains(q))
          .toList();
    }
    return tracks;
  }

  /// Single track lookup (used by reel sound pages to resolve cover/preview).
  Future<AudioTrackModel?> getTrackById(String id) async {
    if (id.isEmpty) return null;
    try {
      final doc = await _tracks.doc(id).get();
      return doc.exists ? AudioTrackModel.fromFirestore(doc) : null;
    } on FirebaseException catch (error) {
      if (error.code == 'permission-denied' || error.code == 'not-found') {
        return null;
      }
      rethrow;
    }
  }

  /// Per-user like toggle stored on the track document.
  Future<void> toggleLike(AudioTrackModel track) async {
    final uid = _uid;
    if (uid.isEmpty) throw StateError('Sign in to like tracks.');
    final liked = track.likedByUids.contains(uid);
    await _tracks.doc(track.id).update({
      'likedByUids':
          liked ? FieldValue.arrayRemove([uid]) : FieldValue.arrayUnion([uid]),
      'likesCount': FieldValue.increment(liked ? -1 : 1),
    });
  }

  /// Per-user save toggle (Saved tab source).
  Future<void> toggleSave(AudioTrackModel track) async {
    final uid = _uid;
    if (uid.isEmpty) throw StateError('Sign in to save tracks.');
    final saved = track.savedByUids.contains(uid);
    await _tracks.doc(track.id).update({
      'savedByUids':
          saved ? FieldValue.arrayRemove([uid]) : FieldValue.arrayUnion([uid]),
    });
  }

  /// Count a real use (e.g. added to a story or reel).
  Future<void> markUsed(AudioTrackModel track) async {
    await _tracks.doc(track.id).update({'usesCount': FieldValue.increment(1)});
  }

  /// Uploads a user's original audio file to Cloudinary and registers it in Firestore.
  Future<AudioTrackModel> uploadOriginalAudio({
    required String title,
    required String artist,
    required Uint8List audioBytes,
    required String fileName,
    Uint8List? coverBytes,
    Duration duration = const Duration(seconds: 30),
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Sign in to upload audio.');

    final storage = MediaStorageService();
    final audioUpload = await storage.uploadAudioBytes(
      audioBytes,
      folder: 'audio_library/${user.uid}',
      fileName: '${DateTime.now().millisecondsSinceEpoch}_$fileName',
      maxBytes: MediaSizeLimits.libraryMaxAudioBytes,
    );

    String? coverUrl;
    if (coverBytes != null && coverBytes.isNotEmpty) {
      final coverUpload = await storage.uploadImageBytes(
        coverBytes,
        folder: 'audio_library/${user.uid}/covers',
        fileName: '${DateTime.now().millisecondsSinceEpoch}_cover.jpg',
        maxBytes: MediaSizeLimits.postMaxImageBytes,
      );
      coverUrl = coverUpload.url;
    }

    final doc = _tracks.doc();
    final track = AudioTrackModel(
      id: doc.id,
      title: title.trim(),
      artist: artist.trim().isEmpty
          ? (user.displayName ?? user.email?.split('@').first ?? 'Creator')
          : artist.trim(),
      artistPhotoUrl: user.photoURL,
      coverImageUrl: coverUrl,
      audioUrl: audioUpload.url,
      duration: duration,
      isVerified: false,
      isTrending: false,
      likesCount: 0,
      usesCount: 0,
      createdAt: DateTime.now(),
      category: 'original',
      ownerUid: user.uid,
    );
    await doc.set(track.toFirestore());
    return track;
  }

  Future<void> deleteTrack(AudioTrackModel track) async {
    final uid = _uid;
    if (uid.isEmpty || track.ownerUid != uid) {
      throw StateError('You can only delete your own audio tracks.');
    }
    await _tracks.doc(track.id).delete();
  }
}
