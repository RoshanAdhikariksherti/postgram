/// Postgram Integration Tests
///
/// Comprehensive integration tests for Postgram features
/// Run with: flutter test test/integration_tests.dart

import 'package:flutter_test/flutter_test.dart';
import 'package:postgram/shared/models/post_model.dart';
import 'package:postgram/shared/models/user_profile.dart';
import 'package:postgram/features/trending/models/trending_model.dart';
import 'package:postgram/features/voice_notes/models/voice_note_model.dart';

void main() {
  group('Postgram Integration Tests', () {

    // ==========================================================================
    // USER PROFILE TESTS
    // ==========================================================================

    group('User Profile', () {
      test('UserProfile can be created with required fields', () {
        final now = DateTime.now();
        final profile = UserProfile(
          uid: 'usr_789',
          email: 'user@postgram.app',
          username: 'dev_user',
          displayName: 'Dev User',
          createdAt: now,
        );

        expect(profile.uid, 'usr_789');
        expect(profile.email, 'user@postgram.app');
        expect(profile.username, 'dev_user');
        expect(profile.displayName, 'Dev User');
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

      test('UserProfile copyWith creates a new instance', () {
        final now = DateTime.now();
        final original = UserProfile(
          uid: 'usr_1',
          email: 'test@postgram.app',
          username: 'testuser',
          displayName: 'Test User',
          createdAt: now,
        );

        final modified = original.copyWith(
          displayName: 'Modified User',
          bio: 'New bio',
        );

        expect(modified.uid, original.uid);
        expect(modified.displayName, 'Modified User');
        expect(modified.bio, 'New bio');
        expect(original.displayName, 'Test User');
        expect(original.bio, null);
      });
    });

    // ==========================================================================
    // POST MODEL TESTS
    // ==========================================================================

    group('Post Model', () {
      test('PostModel can be created with required fields', () {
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

        expect(post.id, 'post_123');
        expect(post.authorUid, 'user_456');
        expect(post.content, 'Hello Postgram! #Flutter #WebRTC @alex');
        expect(post.likesCount, 15);
      });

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
    });

    // ==========================================================================
    // TRENDING MODEL TESTS
    // ==========================================================================

    group('Trending Model', () {
      test('TrendingItemModel can be created', () {
        final item = TrendingItemModel(
          id: 'trending_1',
          contentType: TrendingContentType.post,
          contentId: 'post_1',
          title: 'Test Post',
          score: 100,
          rank: 1,
          trendingAt: DateTime.now(),
        );

        expect(item.id, 'trending_1');
        expect(item.contentType, TrendingContentType.post);
        expect(item.title, 'Test Post');
        expect(item.score, 100);
      });

      test('TrendingListModel copyWith works correctly', () {
        final original = TrendingListModel(
          id: 'list_1',
          title: 'Test List',
          contentType: TrendingContentType.post,
          timeRange: TrendingTimeRange.daily,
          updatedAt: DateTime.now(),
        );

        final modified = original.copyWith(
          title: 'Modified List',
          contentType: TrendingContentType.user,
        );

        expect(modified.id, original.id);
        expect(modified.title, 'Modified List');
        expect(modified.contentType, TrendingContentType.user);
      });
    });

    // ==========================================================================
    // VOICE NOTE MODEL TESTS
    // ==========================================================================

    group('Voice Note Model', () {
      test('VoiceNoteModel can be created with required fields', () {
        final voiceNote = VoiceNoteModel(
          id: 'voice_1',
          messageId: 'msg_1',
          conversationId: 'conv_1',
          senderId: 'user_1',
          senderName: 'Test User',
          audioUrl: 'https://example.com/audio.mp3',
          duration: 30,
          sentAt: DateTime.now(),
        );

        expect(voiceNote.id, 'voice_1');
        expect(voiceNote.senderId, 'user_1');
        expect(voiceNote.senderName, 'Test User');
        expect(voiceNote.duration, 30);
      });

      test('VoiceNoteModel formattedDuration returns MM:SS format', () {
        final voiceNote = VoiceNoteModel(
          id: 'voice_2',
          messageId: 'msg_2',
          conversationId: 'conv_2',
          senderId: 'user_2',
          senderName: 'User 2',
          audioUrl: 'https://example.com/audio2.mp3',
          duration: 153, // 2 minutes 33 seconds
          sentAt: DateTime.now(),
        );

        expect(voiceNote.formattedDuration, '02:33');
      });

      test('VoiceNoteModel formattedSize returns human-readable format', () {
        // 1.5 MB
        final voiceNote = VoiceNoteModel(
          id: 'voice_3',
          messageId: 'msg_3',
          conversationId: 'conv_3',
          senderId: 'user_3',
          senderName: 'User 3',
          audioUrl: 'https://example.com/audio3.mp3',
          duration: 30,
          size: 1.5 * 1024 * 1024,
          sentAt: DateTime.now(),
        );

        expect(voiceNote.formattedSize, '1.5 MB');
      });

      test('VoiceNoteModel formattedSentAt returns relative time', () {
        final now = DateTime.now();
        final voiceNote = VoiceNoteModel(
          id: 'voice_4',
          messageId: 'msg_4',
          conversationId: 'conv_4',
          senderId: 'user_4',
          senderName: 'User 4',
          audioUrl: 'https://example.com/audio4.mp3',
          duration: 30,
          sentAt: now.subtract(const Duration(minutes: 5)),
        );

        expect(voiceNote.formattedSentAt, contains('5'));
        expect(voiceNote.formattedSentAt, contains('m'));
      });
    });

    // ==========================================================================
    // ENUM TESTS
    // ==========================================================================

    group('Enum Values', () {
      test('TrendingContentType has all expected values', () {
        expect(TrendingContentType.values, contains(TrendingContentType.post));
        expect(TrendingContentType.values, contains(TrendingContentType.hashtag));
        expect(TrendingContentType.values, contains(TrendingContentType.user));
        expect(TrendingContentType.values, contains(TrendingContentType.topic));
        expect(TrendingContentType.values, contains(TrendingContentType.story));
        expect(TrendingContentType.values, contains(TrendingContentType.reel));
      });

      test('TrendingTimeRange has all expected values', () {
        expect(TrendingTimeRange.values, contains(TrendingTimeRange.hourly));
        expect(TrendingTimeRange.values, contains(TrendingTimeRange.daily));
        expect(TrendingTimeRange.values, contains(TrendingTimeRange.weekly));
        expect(TrendingTimeRange.values, contains(TrendingTimeRange.monthly));
        expect(TrendingTimeRange.values, contains(TrendingTimeRange.allTime));
      });
    });

    // ==========================================================================
    // DATE FORMATTING TESTS
    // ==========================================================================

    group('Date Formatting', () {
      test('Date formatting for recent dates', () {
        final now = DateTime.now();

        // Just now
        final justNow = now;
        final diff1 = now.difference(justNow);
        final result1 = diff1.inMinutes == 0 ? 'Just now' : '${diff1.inMinutes}m ago';
        expect(result1, 'Just now');

        // 5 minutes ago
        final fiveMinAgo = now.subtract(const Duration(minutes: 5));
        final diff2 = now.difference(fiveMinAgo);
        final result2 = '${diff2.inMinutes}m ago';
        expect(result2, '5m ago');

        // 2 hours ago
        final twoHoursAgo = now.subtract(const Duration(hours: 2));
        final diff3 = now.difference(twoHoursAgo);
        final result3 = '${diff3.inHours}h ago';
        expect(result3, '2h ago');

        // 3 days ago
        final threeDaysAgo = now.subtract(const Duration(days: 3));
        final diff4 = now.difference(threeDaysAgo);
        final result4 = '${diff4.inDays}d ago';
        expect(result4, '3d ago');
      });
    });
  });
}
