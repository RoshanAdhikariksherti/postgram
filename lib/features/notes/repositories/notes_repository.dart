import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/config/app_constants.dart';
import 'package:postgram/features/notes/models/note_model.dart';

final notesRepositoryProvider = Provider<NotesRepository>((ref) {
  return NotesRepository(FirebaseFirestore.instance);
});

final activeNotesProvider = StreamProvider.autoDispose<List<NoteModel>>((ref) {
  return ref.watch(notesRepositoryProvider).streamActiveNotes();
});

/// Manages Instagram-style 24-hour status notes in Cloud Firestore (`notes/{uid}`).
class NotesRepository {
  NotesRepository([FirebaseFirestore? firestore])
      : _firestoreInstance = firestore;

  final FirebaseFirestore? _firestoreInstance;

  FirebaseFirestore get _firestore =>
      _firestoreInstance ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _notes =>
      _firestore.collection(AppConstants.notesCollection);

  /// Streams all non-expired 24-hour notes ordered by newest first.
  Stream<List<NoteModel>> streamActiveNotes({int limit = 40}) {
    final now = Timestamp.fromDate(DateTime.now());
    return _notes
        .where('expiresAt', isGreaterThan: now)
        .orderBy('expiresAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) {
      return snap.docs
          .map(NoteModel.fromFirestore)
          .where((note) => !note.isExpired && note.text.trim().isNotEmpty)
          .toList();
    });
  }

  /// Publishes or replaces the user's 24-hour note.
  Future<NoteModel> publishNote({
    required String uid,
    required String username,
    required String displayName,
    String? photoUrl,
    required String text,
    String? emoji,
    String audience = 'followers',
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Note text cannot be empty.');
    }
    if (trimmed.length > NoteModel.maxLength) {
      throw ArgumentError(
        'Note text must be at most ${NoteModel.maxLength} characters.',
      );
    }

    final now = DateTime.now();
    final note = NoteModel(
      uid: uid,
      username: username,
      displayName: displayName,
      photoUrl: photoUrl,
      text: trimmed,
      emoji: emoji?.trim().isEmpty == true ? null : emoji?.trim(),
      audience: audience,
      createdAt: now,
      expiresAt: now.add(NoteModel.noteDuration),
    );

    await _notes.doc(uid).set(note.toMap());
    return note;
  }

  /// Deletes the user's active note early.
  Future<void> deleteNote(String uid) async {
    if (uid.trim().isEmpty) return;
    await _notes.doc(uid).delete();
  }
}
