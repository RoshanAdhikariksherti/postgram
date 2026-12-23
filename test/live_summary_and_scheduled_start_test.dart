import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/live/models/live_stream_model.dart';
import 'package:postgram/features/live/repositories/live_stream_repository.dart';
import 'package:postgram/features/live/screens/live_extra_screens.dart';
import 'package:postgram/features/live/screens/live_summary_screen.dart';
import 'test_setup.dart';

/// Unit + widget tests for the two fixed live-tab flows:
/// 1. LiveSummaryScreen renders real aggregates from the repository.
/// 2. LiveScheduleScreen offers Start only to the host and routes to
///    /live/go?streamId=<id> so GoLiveScreen adopts that stream.
void main() {
  setUpAll(() async {
    await initializeTestFirebase();
  });

  LiveStreamModel _stream({
    String id = 's1',
    String title = 'Morning Q&A',
    LiveStreamStatus status = LiveStreamStatus.ended,
    int viewerCount = 12,
    int peakViewers = 42,
    bool saveReplay = true,
  }) =>
      LiveStreamModel(
        id: id,
        hostUid: 'alice',
        hostUsername: 'alice',
        hostDisplayName: 'Alice',
        title: title,
        category: LiveStreamCategory.forYou,
        status: status,
        viewerCount: viewerCount,
        peakViewers: peakViewers,
        saveReplay: saveReplay,
        startedAt: DateTime(2026, 12, 18, 10),
        endedAt: DateTime(2026, 12, 18, 11),
      );

  group('LiveSummaryScreen real stats', () {
    testWidgets('shows comments, new followers, peak viewers and gift points',
        (tester) async {
      final repository = _FakeLiveStreamRepository(
        streams: [_stream()],
        commentCount: 7,
        newFollowerCount: 3,
        giftPoints: 250,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            liveStreamRepositoryProvider.overrideWithValue(repository),
          ],
          child: const MaterialApp(home: LiveSummaryScreen(streamId: 's1')),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Morning Q&A'), findsOneWidget);
      // Real aggregates instead of the old "Not tracked" placeholders.
      expect(find.text('Not tracked'), findsNothing);
      expect(find.text('7'), findsOneWidget); // comments
      expect(find.text('3'), findsOneWidget); // new followers
      expect(find.text('42'), findsOneWidget); // peak viewers
      expect(find.text('250'), findsOneWidget); // gift points
      expect(find.text('12'), findsOneWidget); // viewers at end
      // The Replay panel sits below the fold in the lazy ListView.
      await tester.scrollUntilVisible(
        find.textContaining('Replay was enabled'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.textContaining('Replay was enabled'),
        findsOneWidget,
      );
      // The fake was queried with the stream shown on screen.
      expect(repository.countedChatFor, ['s1']);
      expect(repository.countedFollowersFor, ['s1']);
      expect(repository.summedGiftsFor, ['s1']);
    });

    testWidgets('reports replay as unavailable when the host disabled it',
        (tester) async {
      final repository = _FakeLiveStreamRepository(
        streams: [_stream(saveReplay: false)],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [liveStreamRepositoryProvider.overrideWithValue(repository)],
          child: const MaterialApp(home: LiveSummaryScreen(streamId: 's1')),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.textContaining('Replay was disabled'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('Replay was disabled'), findsOneWidget);
    });

    testWidgets('falls back to the latest ended host stream without an id',
        (tester) async {
      final repository = _FakeLiveStreamRepository(
        streams: [
          _stream(id: 'older', peakViewers: 5, title: 'Older live'),
          _stream(id: 'newer', peakViewers: 9, title: 'Newer live'),
        ],
        hostHistory: [
          _stream(id: 'newer', title: 'Newer live'),
          _stream(id: 'older', title: 'Older live'),
          _stream(id: 'future', status: LiveStreamStatus.scheduled),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            liveStreamRepositoryProvider.overrideWithValue(repository),
            authRepositoryProvider.overrideWithValue(
              AuthRepository(_FakeFirebaseAuth()),
            ),
          ],
          child: const MaterialApp(home: LiveSummaryScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // The scheduled stream must be ignored; the newest ended one wins.
      expect(repository.requestedHistoryFor, ['alice']);
      expect(find.text('Newer live'), findsOneWidget);
      expect(find.text('Older live'), findsNothing);
    });
  });

  group('LiveScheduleScreen scheduled start', () {
    testWidgets('Start button appears for own streams and navigates to '
        '/live/go with the stream id', (tester) async {
      final repository = _FakeLiveStreamRepository(
        streams: [
          _stream(
            id: 'mine',
            title: 'My scheduled live',
            status: LiveStreamStatus.scheduled,
          ),
          _stream(
            id: 'theirs',
            title: 'Their scheduled live',
            status: LiveStreamStatus.scheduled,
          ).copyWith(hostUid: 'bob', hostUsername: 'bob'),
        ],
      );

      final adopted = <String>[];
      final router = GoRouter(
        initialLocation: '/live/schedule',
        routes: [
          GoRoute(
            path: '/live/schedule',
            builder: (_, __) => const LiveScheduleScreen(),
          ),
          GoRoute(
            path: '/live/go',
            builder: (_, state) {
              adopted.add(state.uri.queryParameters['streamId'] ?? '');
              return const SizedBox();
            },
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            liveStreamRepositoryProvider.overrideWithValue(repository),
            authRepositoryProvider.overrideWithValue(
              AuthRepository(_FakeFirebaseAuth()),
            ),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      // Only the host's own tile exposes a Start action.
      expect(find.text('Start'), findsOneWidget);
      expect(find.text('Their scheduled live'), findsOneWidget);
      expect(find.text('My scheduled live'), findsOneWidget);

      await tester.tap(find.text('Start'));
      await tester.pumpAndSettle();

      expect(adopted, ['mine']);
    });
  });
}

/// In-memory stand-in used through the provider override. Every method the
/// screens under test call is overridden, so no Firestore traffic happens.
class _FakeLiveStreamRepository extends LiveStreamRepository {
  _FakeLiveStreamRepository({
    List<LiveStreamModel> streams = const [],
    List<LiveStreamModel> hostHistory = const [],
    this.commentCount = 0,
    this.newFollowerCount = 0,
    this.giftPoints = 0,
  })  : _streamsById = {
          for (final stream in streams) stream.id: stream,
        },
        _hostHistory = hostHistory,
        // Never used at runtime: the overrides below short-circuit the store.
        super(FirebaseFirestore.instanceFor(app: Firebase.apps.first));

  final Map<String, LiveStreamModel> _streamsById;
  final List<LiveStreamModel> _hostHistory;

  final int commentCount;
  final int newFollowerCount;
  final int giftPoints;

  final List<String> countedChatFor = [];
  final List<String> countedFollowersFor = [];
  final List<String> summedGiftsFor = [];
  final List<String> requestedHistoryFor = [];

  @override
  Future<LiveStreamModel?> getStream(String streamId) async =>
      _streamsById[streamId];

  @override
  Future<List<LiveStreamModel>> getHostHistory(String hostUid) async {
    requestedHistoryFor.add(hostUid);
    return List.of(_hostHistory);
  }

  @override
  Future<int> countChatMessages(String streamId) async {
    countedChatFor.add(streamId);
    return commentCount;
  }

  @override
  Future<int> countNewFollowers(String streamId) async {
    countedFollowersFor.add(streamId);
    return newFollowerCount;
  }

  @override
  Future<int> sumGiftPoints(String streamId) async {
    summedGiftsFor.add(streamId);
    return giftPoints;
  }

  @override
  Stream<List<LiveStreamModel>> streamScheduled() =>
      Stream.value(_hostHistory.isEmpty
          ? _streamsById.values.toList()
          : _hostHistory);
}

class _FakeFirebaseAuth implements FirebaseAuth {
  @override
  User? get currentUser => const _FakeUser();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeUser implements User {
  const _FakeUser();

  @override
  String get uid => 'alice';

  @override
  String? get email => 'alice@example.com';

  @override
  String? get displayName => 'Alice';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
