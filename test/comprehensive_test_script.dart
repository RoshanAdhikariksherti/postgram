/// Comprehensive Test Script for Postgram
///
/// This script validates all major features and components of Postgram.
/// Run with: flutter test test/comprehensive_test_script.dart

import 'package:flutter_test/flutter_test.dart';
import 'package:postgram/shared/models/post_model.dart';
import 'package:postgram/shared/models/user_profile.dart';
import 'package:postgram/features/trending/models/trending_model.dart';
import 'package:postgram/features/voice_notes/models/voice_note_model.dart';
import 'package:postgram/core/utilities/mention_utils.dart';

void main() {
  group('Postgram Comprehensive Test Suite', () {
    // ========================================================================
    // DATA MODEL TESTS
    // ========================================================================

    group('Data Models', () {
      group('UserProfile', () {
        late UserProfile testProfile;

        setUp(() {
          testProfile = UserProfile(
            uid: 'test_user_123',
            email: 'test@postgram.app',
            username: 'testuser',
            displayName: 'Test User',
            createdAt: DateTime.now(),
            bio: 'Test bio',
            photoUrl: 'https://example.com/photo.jpg',
            followersCount: 100,
            followingCount: 50,
            postsCount: 25,
            isVerified: true,
            isPrivate: false,
            website: 'https://example.com',
            location: 'Test City',
          );
        });

        test('UserProfile has all required fields', () {
          expect(testProfile.uid, 'test_user_123');
          expect(testProfile.email, 'test@postgram.app');
          expect(testProfile.username, 'testuser');
          expect(testProfile.displayName, 'Test User');
        });

        test('UserProfile has correct default values', () {
          final defaultProfile = UserProfile(
            uid: 'user_1',
            email: 'user@test.com',
            username: 'user1',
            displayName: 'User 1',
            createdAt: DateTime.now(),
          );

          expect(defaultProfile.followersCount, 0);
          expect(defaultProfile.followingCount, 0);
          expect(defaultProfile.postsCount, 0);
          expect(defaultProfile.isVerified, false);
          expect(defaultProfile.isPrivate, false);
        });

        test('UserProfile copyWith creates new instance with modified values',
            () {
          final modified = testProfile.copyWith(
            displayName: 'Modified Name',
            bio: 'New bio',
            followersCount: 200,
          );

          expect(modified.displayName, 'Modified Name');
          expect(modified.bio, 'New bio');
          expect(modified.followersCount, 200);
          expect(modified.uid, testProfile.uid); // unchanged

          // Original should be unchanged
          expect(testProfile.displayName, 'Test User');
          expect(testProfile.bio, 'Test bio');
          expect(testProfile.followersCount, 100);
        });

        test('UserProfile toMap includes all fields', () {
          final map = testProfile.toMap();

          expect(map['uid'], 'test_user_123');
          expect(map['email'], 'test@postgram.app');
          expect(map['username'], 'testuser');
          expect(map['displayName'], 'Test User');
          expect(map['bio'], 'Test bio');
          expect(map['followersCount'], 100);
        });

        test('UserProfile fromMap reconstructs correctly', () {
          final map = testProfile.toMap();
          final reconstructed = UserProfile.fromMap(map, 'test_user_123');

          expect(reconstructed.uid, testProfile.uid);
          expect(reconstructed.email, testProfile.email);
          expect(reconstructed.username, testProfile.username);
          expect(reconstructed.displayName, testProfile.displayName);
          expect(reconstructed.bio, testProfile.bio);
          expect(reconstructed.followersCount, testProfile.followersCount);
        });
      });

      group('PostModel', () {
        late PostModel testPost;
        final now = DateTime.now();

        setUp(() {
          testPost = PostModel(
            id: 'post_123',
            authorUid: 'user_456',
            authorUsername: 'testuser',
            authorDisplayName: 'Test User',
            authorPhotoUrl: 'https://example.com/photo.jpg',
            authorIsVerified: false,
            content: 'Hello Postgram!',
            hashtags: ['#Flutter', '#WebRTC'],
            mentions: ['@alex'],
            likesCount: 15,
            commentsCount: 3,
            repostsCount: 2,
            createdAt: now,
            mediaUrls: ['https://example.com/image.jpg'],
          );
        });

        test('PostModel has all required fields', () {
          expect(testPost.id, 'post_123');
          expect(testPost.authorUid, 'user_456');
          expect(testPost.content, 'Hello Postgram!');
          expect(testPost.likesCount, 15);
        });

        test('PostModel toMap includes all fields', () {
          final map = testPost.toMap();

          expect(map['id'], 'post_123');
          expect(map['authorUid'], 'user_456');
          expect(map['content'], 'Hello Postgram!');
          expect(map['likesCount'], 15);
          expect(map['hashtags'], ['#Flutter', '#WebRTC']);
        });

        test('PostModel fromMap reconstructs correctly', () {
          final map = testPost.toMap();
          final reconstructed = PostModel.fromMap(map, 'post_123');

          expect(reconstructed.id, testPost.id);
          expect(reconstructed.authorUid, testPost.authorUid);
          expect(reconstructed.content, testPost.content);
          expect(reconstructed.likesCount, testPost.likesCount);
        });
      });

      group('VoiceNoteModel', () {
        late VoiceNoteModel testVoiceNote;
        final now = DateTime.now();

        setUp(() {
          testVoiceNote = VoiceNoteModel(
            id: 'voice_123',
            messageId: 'msg_456',
            conversationId: 'conv_789',
            senderId: 'user_1',
            senderName: 'Test User',
            senderPhotoUrl: 'https://example.com/photo.jpg',
            audioUrl: 'https://example.com/audio.mp3',
            duration: 153,
            durationMs: 153000,
            size: 1.5 * 1024 * 1024,
            waveform: null,
            sentAt: now,
            isPlayed: false,
            playedAt: null,
            waveformData: null,
          );
        });

        test('VoiceNoteModel has all required fields', () {
          expect(testVoiceNote.id, 'voice_123');
          expect(testVoiceNote.messageId, 'msg_456');
          expect(testVoiceNote.senderId, 'user_1');
          expect(testVoiceNote.senderName, 'Test User');
          expect(testVoiceNote.duration, 153);
        });

        test('VoiceNoteModel formattedDuration returns MM:SS', () {
          expect(testVoiceNote.formattedDuration, '02:33');
        });

        test('VoiceNoteModel formattedSize returns human-readable format', () {
          expect(testVoiceNote.formattedSize, '1.5 MB');
        });

        test('VoiceNoteModel formattedSentAt returns relative time', () {
          expect(testVoiceNote.formattedSentAt, isNotEmpty);
        });

        test('VoiceNoteModel copyWith creates new instance', () {
          final modified = testVoiceNote.copyWith(
            isPlayed: true,
            duration: 200,
          );

          expect(modified.isPlayed, true);
          expect(modified.duration, 200);
          expect(testVoiceNote.isPlayed, false);
          expect(testVoiceNote.duration, 153);
        });
      });

      group('Trending Models', () {
        test('TrendingContentType has all expected values', () {
          final expectedTypes = [
            TrendingContentType.post,
            TrendingContentType.hashtag,
            TrendingContentType.user,
            TrendingContentType.topic,
            TrendingContentType.story,
            TrendingContentType.reel,
          ];

          for (final type in expectedTypes) {
            expect(TrendingContentType.values, contains(type));
          }
        });

        test('TrendingTimeRange has all expected values', () {
          final expectedRanges = [
            TrendingTimeRange.hourly,
            TrendingTimeRange.daily,
            TrendingTimeRange.weekly,
            TrendingTimeRange.monthly,
            TrendingTimeRange.allTime,
          ];

          for (final range in expectedRanges) {
            expect(TrendingTimeRange.values, contains(range));
          }
        });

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
          expect(item.rank, 1);
        });

        test('TrendingListModel copyWith works', () {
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
    });

    // ========================================================================
    // UTILITY FUNCTION TESTS
    // ========================================================================

    group('Utility Functions', () {
      group('Mention Utils', () {
        test('extractMentions finds all mentions', () {
          const text = 'Hello @user1 and @user2 @test';
          final mentions = MentionUtils.extractMentions(text);

          expect(mentions.length, 3);
          expect(mentions, contains('user1'));
          expect(mentions, contains('user2'));
          expect(mentions, contains('test'));
        });

        test('extractMentions handles empty string', () {
          const text = '';
          final mentions = MentionUtils.extractMentions(text);

          expect(mentions, isEmpty);
        });

        test('extractMentions handles text without mentions', () {
          const text = 'Hello world';
          final mentions = MentionUtils.extractMentions(text);

          expect(mentions, isEmpty);
        });

        test('extractHashtagsAndMentions finds both', () {
          const text = 'Hello @user #Flutter @test #WebRTC';
          final result = MentionUtils.extractHashtagsAndMentions(text);

          expect(result['hashtags']!.length, 2);
          expect(result['mentions']!.length, 2);
          expect(result['hashtags'], contains('Flutter'));
          expect(result['hashtags'], contains('WebRTC'));
          expect(result['mentions'], contains('user'));
          expect(result['mentions'], contains('test'));
        });
      });
    });

    // ========================================================================
    // SERIALIZATION TESTS
    // ========================================================================

    group('Serialization', () {
      test('UserProfile JSON serialization roundtrip', () {
        final original = UserProfile(
          uid: 'user_1',
          email: 'test@postgram.app',
          username: 'testuser',
          displayName: 'Test User',
          createdAt: DateTime(2024, 1, 1),
          bio: 'Test bio',
        );

        final json = original.toMap();
        final reconstructed = UserProfile.fromMap(json, 'user_1');

        expect(reconstructed.uid, original.uid);
        expect(reconstructed.email, original.email);
        expect(reconstructed.username, original.username);
        expect(reconstructed.displayName, original.displayName);
        expect(reconstructed.bio, original.bio);
      });

      test('PostModel JSON serialization roundtrip', () {
        final original = PostModel(
          id: 'post_1',
          authorUid: 'user_1',
          authorUsername: 'testuser',
          authorDisplayName: 'Test User',
          authorIsVerified: false,
          content: 'Test content',
          hashtags: ['#test'],
          mentions: ['@test'],
          likesCount: 10,
          commentsCount: 0,
          repostsCount: 0,
          createdAt: DateTime(2024, 1, 1),
          mediaUrls: [],
        );

        final json = original.toMap();
        final reconstructed = PostModel.fromMap(json, 'post_1');

        expect(reconstructed.id, original.id);
        expect(reconstructed.content, original.content);
        expect(reconstructed.likesCount, original.likesCount);
        expect(reconstructed.hashtags, original.hashtags);
      });
    });

    // ========================================================================
    // EDGE CASE TESTS
    // ========================================================================

    group('Edge Cases', () {
      test('UserProfile handles null optional fields', () {
        final profile = UserProfile(
          uid: 'user_1',
          email: 'test@test.com',
          username: 'testuser',
          displayName: 'Test User',
          createdAt: DateTime.now(),
          // All optional fields are null
        );

        expect(profile.bio, isNull);
        expect(profile.photoUrl, isNull);
        expect(profile.website, isNull);
        expect(profile.location, isNull);
      });

      test('PostModel handles empty lists', () {
        final post = PostModel(
          id: 'post_1',
          authorUid: 'user_1',
          authorUsername: 'testuser',
          authorDisplayName: 'Test User',
          authorIsVerified: false,
          content: 'Test',
          hashtags: [],
          mentions: [],
          likesCount: 0,
          commentsCount: 0,
          repostsCount: 0,
          createdAt: DateTime.now(),
          mediaUrls: [],
        );

        expect(post.hashtags, isEmpty);
        expect(post.mentions, isEmpty);
      });

      test('VoiceNoteModel handles zero duration', () {
        final voiceNote = VoiceNoteModel(
          id: 'voice_1',
          messageId: 'msg_1',
          conversationId: 'conv_1',
          senderId: 'user_1',
          senderName: 'Test',
          audioUrl: 'https://example.com/audio.mp3',
          duration: 0,
          durationMs: 0,
          size: 0,
          sentAt: DateTime.now(),
          isPlayed: false,
        );

        expect(voiceNote.formattedDuration, '00:00');
        expect(voiceNote.formattedSize, '0 B');
      });

      test('VoiceNoteModel handles large duration', () {
        final voiceNote = VoiceNoteModel(
          id: 'voice_1',
          messageId: 'msg_1',
          conversationId: 'conv_1',
          senderId: 'user_1',
          senderName: 'Test',
          audioUrl: 'https://example.com/audio.mp3',
          duration: 3661, // 1 hour, 1 minute, 1 second
          durationMs: 3661000,
          size: 100 * 1024 * 1024,
          sentAt: DateTime.now(),
          isPlayed: false,
        );

        expect(voiceNote.formattedDuration, '01:01:01');
        expect(voiceNote.formattedSize, '100.0 MB');
      });

      test('VoiceNoteModel handles very large size', () {
        final voiceNote = VoiceNoteModel(
          id: 'voice_1',
          messageId: 'msg_1',
          conversationId: 'conv_1',
          senderId: 'user_1',
          senderName: 'Test',
          audioUrl: 'https://example.com/audio.mp3',
          duration: 60,
          durationMs: 60000,
          size: 2 * 1024 * 1024 * 1024, // 2 GB
          sentAt: DateTime.now(),
          isPlayed: false,
        );

        expect(voiceNote.formattedSize, '2.0 GB');
      });

      test('VoiceNoteModel copyWith preserves all fields', () {
        final original = VoiceNoteModel(
          id: 'voice_1',
          messageId: 'msg_1',
          conversationId: 'conv_1',
          senderId: 'user_1',
          senderName: 'Test User',
          audioUrl: 'https://example.com/audio.mp3',
          duration: 100,
          durationMs: 100000,
          size: 1000000,
          sentAt: DateTime(2024, 1, 1),
          isPlayed: false,
        );

        final modified = original.copyWith(duration: 200);

        expect(modified.id, original.id);
        expect(modified.messageId, original.messageId);
        expect(modified.conversationId, original.conversationId);
        expect(modified.senderId, original.senderId);
        expect(modified.senderName, original.senderName);
        expect(modified.audioUrl, original.audioUrl);
        expect(modified.duration, 200);
        expect(modified.size, original.size);
        expect(modified.sentAt, original.sentAt);
        expect(modified.isPlayed, original.isPlayed);
      });
    });
  });
}
