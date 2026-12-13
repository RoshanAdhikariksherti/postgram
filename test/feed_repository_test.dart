import 'package:flutter_test/flutter_test.dart';
import 'package:postgram/features/feed/models/feed_post_model.dart';
import 'package:postgram/features/feed/repositories/feed_repository.dart';

void main() {
  test('FeedPost model creation and adapter works correctly', () {
    final post = FeedPost(
      id: 'test_1',
      userId: 'user_1',
      username: 'testuser',
      caption: 'Hello Postgram #flutter',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      likeCount: 10,
      commentCount: 5,
      shareCount: 2,
      isVerified: true,
    );

    expect(post.id, 'test_1');
    expect(post.username, 'testuser');
    expect(post.formattedLikeCount, '10');
    expect(post.allHashtags, ['#flutter']);

    final shared = post.toSharedPost(currentUserId: 'viewer_1');
    expect(shared.id, 'test_1');
    expect(shared.likesCount, 10);
    expect(shared.hashtags, ['#flutter']);
  });
}
