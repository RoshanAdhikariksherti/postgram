import 'package:flutter_test/flutter_test.dart';
import 'package:postgram/shared/models/user_profile.dart';

void main() {
  group('Profile & Follow Safety Tests', () {
    test('UserProfile handles empty or null UIDs gracefully', () {
      final now = DateTime.now();
      final profile = UserProfile(
        uid: '',
        email: '',
        username: 'anonymous',
        displayName: 'Guest User',
        createdAt: now,
      );

      expect(profile.uid, '');
      expect(profile.displayName, 'Guest User');
      expect(profile.followersCount, 0);
    });
  });
}
