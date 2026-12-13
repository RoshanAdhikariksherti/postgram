import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:postgram/features/posts/models/composer_state.dart';
import 'package:postgram/features/posts/utils/composer_parser.dart';
import 'package:postgram/shared/models/post_model.dart';

void main() {
  group('ComposerParser', () {
    test('extracts hashtags without the marker and keeps the order', () {
      final tags = ComposerParser.extractHashtags(
        'sunset over #the #City #sunset',
      );
      expect(tags, ['the', 'City', 'sunset']);
    });

    test('extracts hashtags written in a non-latin script', () {
      final tags = ComposerParser.extractHashtags('#नेपाली #postgrad');
      expect(tags, ['नेपाली', 'postgrad']);
    });

    test('extracts mentions without the marker', () {
      final mentions = ComposerParser.extractMentions('hi @roshan and @john.doe');
      expect(mentions, ['roshan', 'john.doe']);
    });

    test('normalizes hashtags to a lowercase unique list', () {
      final tags = ComposerParser.normalizeHashtags([
        '#Sunset',
        'sunset',
        ' Beach ',
        '',
      ]);
      expect(tags, ['sunset', 'beach']);
    });

    test('query variants match both stored hashtag forms', () {
      expect(
        ComposerParser.queryVariants('#Sunset'),
        ['sunset', '#sunset'],
      );
      expect(ComposerParser.queryVariants('  '), isEmpty);
    });
  });

  group('PostModel', () {
    final model = PostModel(
      id: 'post-1',
      authorUid: 'uid-1',
      authorUsername: 'emilychen',
      authorDisplayName: 'Emily Chen',
      content: 'Hello #sunset',
      mediaUrls: ['https://example.com/a.jpg'],
      videoUrl: null,
      hashtags: ['sunset'],
      mentions: ['roshan'],
      taggedUserIds: ['uid-2'],
      taggedUsernames: ['roshan'],
      location: 'Pokhara',
      audience: 'followers',
      pollId: 'poll-1',
      pollQuestion: 'Best time?',
      pollOptions: const [PollOption(text: 'Morning')],
      likesCount: 4,
      commentsCount: 2,
      repostsCount: 1,
      viewsCount: 30,
      saveCount: 3,
      createdAt: DateTime.utc(2026, 1, 2, 3, 4, 5),
    );

    test('survives a Firestore round trip', () {
      final restored = PostModel.fromMap(model.toMap(), 'post-1');

      expect(restored.authorUid, 'uid-1');
      expect(restored.content, 'Hello #sunset');
      expect(restored.hashtags, ['sunset']);
      expect(restored.mentions, ['roshan']);
      expect(restored.taggedUserIds, ['uid-2']);
      expect(restored.taggedUsernames, ['roshan']);
      expect(restored.location, 'Pokhara');
      expect(restored.audience, 'followers');
      expect(restored.pollQuestion, 'Best time?');
      expect(restored.pollOptions?.first.text, 'Morning');
      expect(restored.likesCount, 4);
      expect(restored.saveCount, 3);
      expect(restored.createdAt, model.createdAt);
    });

    test('reads documents written with the legacy field names', () {
      final legacy = PostModel.fromMap(
        {
          'userId': 'uid-9',
          'username': 'legacy',
          'displayName': 'Legacy User',
          'caption': 'Old post',
          'imageUrl': 'https://example.com/old.jpg',
          'likeCount': 7,
          'commentCount': 1,
          'shareCount': 2,
          'viewCount': 20,
          'likedBy': ['uid-9'],
          'createdAt': Timestamp.fromDate(DateTime.utc(2025, 5, 5)),
        },
        'legacy-1',
      );

      expect(legacy.authorUid, 'uid-9');
      expect(legacy.authorUsername, 'legacy');
      expect(legacy.content, 'Old post');
      expect(legacy.mediaUrls, ['https://example.com/old.jpg']);
      expect(legacy.likesCount, 7);
      expect(legacy.commentsCount, 1);
      expect(legacy.repostsCount, 2);
      expect(legacy.viewsCount, 20);
      expect(legacy.likedByUids, ['uid-9']);
      expect(legacy.createdAt.toUtc(), DateTime.utc(2025, 5, 5));
    });

    test('exposes the flags the composer relies on', () {
      expect(model.hasMedia, isTrue);
      expect(model.hasPoll, isTrue);
    });
  });

  group('Composer snapshot', () {
    test('survives a round trip', () {
      final snapshot = PostComposerSnapshot(
        content: 'Draft #content',
        mediaUrls: ['https://example.com/a.jpg'],
        hashtags: ['content'],
        mentions: ['roshan'],
        taggedUserIds: ['uid-2'],
        location: 'Pokhara',
        audience: 'followers',
        scheduledFor: DateTime.utc(2026, 3, 4, 5, 6),
        isSensitive: true,
        spoilerText: 'warning',
        poll: const PostPollDraft(
          question: 'Why?',
          options: ['Because', 'Because not'],
        ),
      );

      final restored = PostComposerSnapshot.fromMap(snapshot.toMap());

      expect(restored.content, 'Draft #content');
      expect(restored.mediaUrls, ['https://example.com/a.jpg']);
      expect(restored.hashtags, ['content']);
      expect(restored.taggedUserIds, ['uid-2']);
      expect(restored.audience, 'followers');
      expect(restored.scheduledFor, DateTime.utc(2026, 3, 4, 5, 6));
      expect(restored.isSensitive, isTrue);
      expect(restored.spoilerText, 'warning');
      expect(restored.poll?.question, 'Why?');
      expect(restored.poll?.cleanedOptions, ['Because', 'Because not']);
    });

    test('a poll needs a question and two options', () {
      expect(const PostPollDraft(question: 'x', options: []).isValid, isFalse);
      expect(
        const PostPollDraft(question: 'x', options: ['a', 'b']).isValid,
        isTrue,
      );
    });
  });

  group('Scheduled post', () {
    test('knows when it is due and survives a round trip', () {
      final scheduled = ScheduledPost(
        id: 'sched-1',
        ownerUid: 'uid-1',
        scheduledFor: DateTime.now().subtract(const Duration(minutes: 1)),
        payload: const PostComposerSnapshot(content: 'later'),
        createdAt: DateTime.now().subtract(const Duration(hours: 1)),
      );

      expect(scheduled.isDue, isTrue);

      final restored = ScheduledPost.fromMap(scheduled.toMap(), 'sched-1');
      expect(restored.id, 'sched-1');
      expect(restored.ownerUid, 'uid-1');
      expect(restored.payload.content, 'later');
      expect(restored.isDue, isTrue);
    });
  });
}
