import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';
import 'package:postgram/features/profiles/screens/profile_screen.dart';
import 'package:postgram/shared/models/post_model.dart';
import 'package:postgram/shared/models/user_profile.dart';

void main() {
  testWidgets('renders the routed profile identity and stored counts', (
    tester,
  ) async {
    await _pumpProfile(tester, profile: _profile(), currentUid: 'viewer');

    expect(find.text('Real User'), findsOneWidget);
    expect(find.text('@real_user'), findsWidgets);
    expect(find.text('A real biography'), findsOneWidget);
    expect(find.text('Kathmandu'), findsOneWidget);
    expect(find.text('Joined March 2024'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
    expect(find.text('11'), findsOneWidget);
    expect(find.text('13'), findsOneWidget);
    expect(find.text('John Doe'), findsNothing);
    expect(find.text('@john_doe'), findsNothing);
    expect(find.widgetWithText(OutlinedButton, 'Following'), findsNothing);
    expect(find.widgetWithText(OutlinedButton, 'Follow'), findsOneWidget);
  });

  testWidgets('renders real posts and empty replies, media, and likes states', (
    tester,
  ) async {
    final post = PostModel(
      id: 'real-post',
      authorUid: 'routed-user',
      authorUsername: 'real_user',
      authorDisplayName: 'Real User',
      content: 'A real Firestore post',
      createdAt: DateTime(2026, 11, 27),
    );

    await _pumpProfile(
      tester,
      profile: _profile(),
      posts: [post],
      currentUid: 'routed-user',
    );

    expect(find.text('A real Firestore post'), findsOneWidget);
    expect(find.text('Edit Profile'), findsOneWidget);

    await tester.tap(find.text('Replies'));
    await tester.pumpAndSettle();
    expect(find.text('No replies yet'), findsOneWidget);

    await tester.tap(find.text('Media'));
    await tester.pumpAndSettle();
    expect(find.text('No media yet'), findsOneWidget);

    await tester.tap(find.text('Likes'));
    await tester.pumpAndSettle();
    expect(find.text('No liked posts yet'), findsOneWidget);
  });

  testWidgets('keeps profile content usable at narrow phone widths', (
    tester,
  ) async {
    await _pumpProfile(
      tester,
      profile: _profile(),
      currentUid: 'viewer',
      size: const Size(320, 740),
    );

    expect(find.text('Real User'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows profile loading and not-found states', (tester) async {
    final completer = Completer<UserProfile?>();
    await _pumpProfile(
      tester,
      profileStream: Stream.fromFuture(completer.future),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    completer.complete(null);
    await tester.pumpAndSettle();
    expect(find.text('Profile not found'), findsOneWidget);
  });

  testWidgets('shows a retryable profile error', (tester) async {
    await _pumpProfile(
      tester,
      profileStream: Stream<UserProfile?>.error(Exception('permission denied')),
    );

    expect(find.text('Unable to load profile'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('shows a retryable posts error without sample media', (
    tester,
  ) async {
    await _pumpProfile(
      tester,
      profile: _profile(),
      postsStream: Stream<List<PostModel>>.error(Exception('offline')),
    );

    expect(find.text('Unable to load posts'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.byType(CachedNetworkImage), findsNothing);
  });
}

Future<void> _pumpProfile(
  WidgetTester tester, {
  UserProfile? profile,
  Stream<UserProfile?>? profileStream,
  List<PostModel> posts = const [],
  Stream<List<PostModel>>? postsStream,
  String currentUid = 'viewer',
  Size size = const Size(1080, 1920),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final resolvedProfile = profile ?? _profile();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        currentProfileUserIdProvider.overrideWithValue(currentUid),
        profileStreamProvider.overrideWith(
          (ref, uid) => profileStream ?? Stream.value(resolvedProfile),
        ),
        profilePostsProvider.overrideWith(
          (ref, uid) => postsStream ?? Stream.value(posts),
        ),
        profileRepliesProvider.overrideWith(
          (ref, uid) => Stream.value(const []),
        ),
        profileLikedPostsProvider.overrideWith(
          (ref, uid) => Stream.value(const []),
        ),
        profileFollowProvider.overrideWith((ref, key) => Stream.value(false)),
      ],
      child: const MaterialApp(home: ProfileScreen(uid: 'routed-user')),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 200));
}

UserProfile _profile() {
  return UserProfile(
    uid: 'routed-user',
    email: 'real@example.com',
    username: 'real_user',
    displayName: 'Real User',
    bio: 'A real biography',
    location: 'Kathmandu',
    postsCount: 7,
    followersCount: 11,
    followingCount: 13,
    createdAt: DateTime(2024, 3, 10),
  );
}
