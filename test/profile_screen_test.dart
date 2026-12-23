import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:postgram/core/analytics/event_tracker.dart';
import 'package:postgram/features/followers/repositories/follow_repository.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';
import 'package:postgram/features/profiles/screens/profile_screen.dart';
import 'package:postgram/features/reels/models/reel_model.dart';
import 'package:postgram/features/reels/providers/reel_providers.dart';
import 'package:postgram/shared/models/post_model.dart';
import 'package:postgram/shared/models/user_profile.dart';

import 'test_setup.dart';

void main() {
  // The profile screen logs a `profile_visit` feed-ranking event on mount via
  // [eventTrackerProvider], which reads `FirebaseFirestore.instance`. Register
  // firebase_core's test mock (the project's shared helper) so that instance
  // can be constructed; the tracker itself is overridden with a no-op below.
  setUp(() async => initializeTestFirebase());

  testWidgets('renders the routed profile identity and stored counts', (
    tester,
  ) async {
    await _pumpProfile(tester, profile: _profile(), currentUid: 'viewer');

    expect(find.text('Real User'), findsOneWidget);
    expect(find.text('@real_user'), findsWidgets);
    expect(find.text('A real biography'), findsOneWidget);
    expect(find.text('Kathmandu'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
    expect(find.text('11'), findsOneWidget);
    expect(find.text('13'), findsOneWidget);
    expect(find.text('John Doe'), findsNothing);
    expect(find.text('@john_doe'), findsNothing);
    expect(find.widgetWithText(OutlinedButton, 'Following'), findsNothing);
    expect(find.widgetWithText(OutlinedButton, 'Follow'), findsOneWidget);
  });

  testWidgets('renders real posts and empty replies, media, and followers states', (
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

    // The fourth tab is the live Followers list (the header stats row also
    // labels a value "Followers", so target the Tab itself to disambiguate).
    await tester.tap(find.widgetWithText(Tab, 'Followers'));
    await tester.pumpAndSettle();
    expect(find.text('No followers yet'), findsOneWidget);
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
        // The mount-time profile_visit event must not touch Firestore here.
        eventTrackerProvider.overrideWithValue(_NoOpEventTracker()),
        profileStreamProvider.overrideWith(
          (ref, uid) => profileStream ?? Stream.value(resolvedProfile),
        ),
        // profilePostsProvider is a paginated AsyncNotifierProvider.family, so
        // it is overridden with a notifier stub rather than a stream.
        profilePostsProvider.overrideWith(
          () => _FakePostsNotifier(posts: posts, postsStream: postsStream),
        ),
        // The Media tab merges posts with the user's reels; stub the reels
        // notifier so the tab is deterministic without Firestore.
        userReelsProvider.overrideWith(() => _FakeReelsNotifier()),
        profileRepliesProvider.overrideWith(
          (ref, uid) => Stream.value(const []),
        ),
        // The Followers tab lists real follower profiles; return an empty
        // stream so it renders the "No followers yet" state.
        profileFollowersProvider.overrideWith(
          (ref, uid) => Stream.value(const <UserProfile>[]),
        ),
        profileFollowProvider.overrideWith((ref, key) => Stream.value(false)),
      ],
      child: const MaterialApp(home: ProfileScreen(uid: 'routed-user')),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 200));
}

/// Streams the fixed posts (or the supplied error stream) through the real
/// [ProfilePostsNotifier] contract so the screen drives it exactly as it does
/// in production (watch + loadMore).
class _FakePostsNotifier extends ProfilePostsNotifier {
  _FakePostsNotifier({required this.posts, this.postsStream});

  final List<PostModel> posts;
  final Stream<List<PostModel>>? postsStream;

  @override
  Future<List<PostModel>> build(String arg) async {
    final stream = postsStream;
    if (stream != null) return stream.first;
    return posts;
  }

  @override
  Future<void> loadMore() async {}
}

/// Empty reels notifier so the Media tab never needs a live Firestore handle.
class _FakeReelsNotifier extends UserReelsNotifier {
  @override
  Future<List<ReelModel>> build(String arg) async => const <ReelModel>[];

  @override
  Future<void> loadMore() async {}
}

/// Event tracker stub: the profile screen only calls [EventTracker.logAndFlush]
/// on mount, so make it a no-op. The base constructor still needs a
/// [FirebaseFirestore] handle (never used because logging is overridden); it is
/// taken from the mocked default app registered by [initializeTestFirebase].
class _NoOpEventTracker extends EventTracker {
  _NoOpEventTracker()
    : super(FirebaseFirestore.instanceFor(app: Firebase.apps.first));

  @override
  bool logEvent(
    String type,
    String targetId,
    String contentType, {
    Map<String, Object?>? context,
  }) => false;

  @override
  void logAndFlush(
    String type,
    String targetId,
    String contentType, {
    Map<String, Object?>? context,
  }) {
    // Intentionally does nothing: widget tests must not write to Firestore.
  }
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
