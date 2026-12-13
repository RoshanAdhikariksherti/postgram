import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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

  /// Creates demo tracks when the library is empty so the screen is usable
  /// right away. Authenticated create only; safe to run repeatedly.
  Future<void> ensureDemoTracks() async {
    final uid = _uid;
    if (uid.isEmpty) throw StateError('Sign in first.');
    final existing = await _tracks.limit(1).get();
    if (existing.docs.isNotEmpty) return;
    final demo = [
      ('SoundHelix Song 1', 'T. Schürger', 372, 'trending', true),
      ('SoundHelix Song 2', 'T. Schürger', 426, 'trending', true),
      ('SoundHelix Song 3', 'T. Schürger', 344, 'for_you', false),
      ('SoundHelix Song 5', 'T. Schürger', 389, 'for_you', false),
      ('SoundHelix Song 8', 'T. Schürger', 411, 'for_you', false),
    ];
    for (var i = 0; i < demo.length; i++) {
      final (title, artist, seconds, category, trending) = demo[i];
      await _tracks.add({
        'title': title,
        'artist': artist,
        'artistPhotoUrl': null,
        'coverImageUrl': 'https://picsum.photos/seed/postgram-audio-$i/300/300',
        'audioUrl':
            'https://www.soundhelix.com/examples/mp3/SoundHelix-Song-${i + 1}.mp3',
        'durationSeconds': seconds,
        'isVerified': true,
        'isTrending': trending,
        'likesCount': 0,
        'usesCount': trending ? 1200 + i * 300 : 40 + i * 10,
        'createdAt': DateTime.now().toIso8601String(),
        'category': category,
        'ownerUid': uid,
        'likedByUids': <String>[],
        'savedByUids': <String>[],
      });
    }
  }
}
