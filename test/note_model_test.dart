import 'package:flutter_test/flutter_test.dart';
import 'package:postgram/features/notes/models/note_model.dart';

void main() {
  group('NoteModel (24h Instagram-style Notes)', () {
    test('detects active vs expired notes and formats emoji displayText', () {
      final now = DateTime.now();
      final active = NoteModel(
        uid: 'u1',
        username: 'roshan',
        displayName: 'Roshan',
        text: 'Coding Postgram',
        emoji: '🔥',
        createdAt: now,
        expiresAt: now.add(const Duration(hours: 24)),
      );
      expect(active.isExpired, isFalse);
      expect(active.displayText, '🔥 Coding Postgram');
      expect(active.remainingTime.inHours, greaterThanOrEqualTo(23));

      final expired = NoteModel(
        uid: 'u2',
        username: 'alex',
        displayName: 'Alex',
        text: 'Yesterday note',
        createdAt: now.subtract(const Duration(hours: 25)),
        expiresAt: now.subtract(const Duration(hours: 1)),
      );
      expect(expired.isExpired, isTrue);
      expect(expired.remainingTime, Duration.zero);
    });

    test('serializes and deserializes via toMap / fromMap', () {
      final now = DateTime.now();
      final note = NoteModel(
        uid: 'u1',
        username: 'roshan',
        displayName: 'Roshan',
        photoUrl: 'https://res.cloudinary.com/twxmydyo/image/upload/v1/a.jpg',
        text: 'Listening to music',
        emoji: '🎧',
        createdAt: now,
        expiresAt: now.add(NoteModel.noteDuration),
      );
      final restored = NoteModel.fromMap(note.toMap());
      expect(restored.uid, 'u1');
      expect(restored.username, 'roshan');
      expect(restored.displayText, '🎧 Listening to music');
      expect(restored.isExpired, isFalse);
    });
  });
}
