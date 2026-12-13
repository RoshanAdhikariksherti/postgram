import 'package:flutter_test/flutter_test.dart';
import 'package:postgram/shared/models/post_model.dart';
import 'package:postgram/shared/models/user_profile.dart';

void main() {
  group('Postgram Data Model Unit Tests', () {
    test('PostModel converts to and from Map correctly', () {
      final now = DateTime.now();
      final post = PostModel(
        id: 'post_123',
        authorUid: 'user_456',
        authorUsername: 'testuser',
        authorDisplayName: 'Test User',
        content: 'Hello Postgram! #Flutter #WebRTC @alex',
        hashtags: ['#Flutter', '#WebRTC'],
        mentions: ['@alex'],
        likesCount: 15,
        createdAt: now,
      );

      final map = post.toMap();
      expect(map['id'], 'post_123');
      expect(map['authorUsername'], 'testuser');
      expect(map['hashtags'], contains('#Flutter'));

      final reconstructed = PostModel.fromMap(map, 'post_123');
      expect(reconstructed.id, 'post_123');
      expect(reconstructed.content, post.content);
      expect(reconstructed.likesCount, 15);
    });

    test('UserProfile handles default fallback values correctly', () {
      final now = DateTime.now();
      final profile = UserProfile(
        uid: 'usr_789',
        email: 'user@postgram.app',
        username: 'dev_user',
        displayName: 'Dev User',
        createdAt: now,
      );

      expect(profile.followersCount, 0);
      expect(profile.isVerified, false);
      expect(profile.isPrivate, false);
    });
  });
}
