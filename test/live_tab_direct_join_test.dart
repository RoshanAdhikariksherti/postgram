import 'dart:async';
import 'dart:math' as math;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/live/models/live_stream_model.dart';
import 'package:postgram/features/live/providers/live_stream_providers.dart';
import 'package:postgram/features/live/repositories/live_stream_repository.dart';
import 'package:postgram/features/live/screens/live_stream_viewer_screen.dart';
import 'package:postgram/features/live/screens/live_streams_screen.dart';

import 'test_setup.dart';

void main() {
  setUpAll(() async {
    await initializeTestFirebase();
  });

  LiveStreamModel stream({
    required String id,
    required String hostUid,
    required String hostName,
    LiveStreamStatus status = LiveStreamStatus.live,
  }) =>
      LiveStreamModel(
        id: id,
        hostUid: hostUid,
        hostUsername: hostName.toLowerCase(),
        hostDisplayName: hostName,
        title: '$hostName Live',
        category: LiveStreamCategory.forYou,
        status: status,
        startedAt: DateTime(2026, 12, 18, 10),
      );

  group('prioritizeLiveStreams', () {
    test('puts followed live hosts first, then random others, then own', () {
      final streams = [
        stream(id: 's-other-1', hostUid: 'u-other-1', hostName: 'Other1'),
        stream(id: 's-own', hostUid: 'u-me', hostName: 'Me'),
        stream(id: 's-follow-1', hostUid: 'u-follow-1', hostName: 'Followed1'),
        stream(id: 's-other-2', hostUid: 'u-other-2', hostName: 'Other2'),
        stream(id: 's-follow-2', hostUid: 'u-follow-2', hostName: 'Followed2'),
      ];

      final ordered = prioritizeLiveStreams(
        streams: streams,
        followingUids: {'u-follow-1', 'u-follow-2'},
        currentUid: 'u-me',
        random: math.Random(42),
      );

      expect(ordered.length, 5);
      // First two must be followed hosts.
      expect(
        ordered.take(2).map((s) => s.hostUid).toSet(),
        {'u-follow-1', 'u-follow-2'},
      );
      // Next two must be other live hosts.
      expect(
        ordered.skip(2).take(2).map((s) => s.hostUid).toSet(),
        {'u-other-1', 'u-other-2'},
      );
      // Own stream must be last.
      expect(ordered.last.hostUid, 'u-me');
    });

    test('falls back to random live hosts when no followed users are live', () {
      final streams = [
        stream(id: 's-1', hostUid: 'u-1', hostName: 'User1'),
        stream(id: 's-2', hostUid: 'u-2', hostName: 'User2'),
      ];

      final ordered = prioritizeLiveStreams(
        streams: streams,
        followingUids: {'u-not-live'},
        currentUid: 'u-me',
        random: math.Random(7),
      );

      expect(ordered.map((s) => s.id).toSet(), {'s-1', 's-2'});
    });
  });

  group('LiveStreamsScreen direct join & vertical scroll', () {
    testWidgets(
      'directly joins followed host first and switches on vertical scroll',
      (tester) async {
        final followed = stream(
          id: 's-followed',
          hostUid: 'u-followed',
          hostName: 'FollowedHost',
        );
        final other = stream(
          id: 's-other',
          hostUid: 'u-other',
          hostName: 'RandomHost',
        );
        final fakeRepo = _FakeLiveRepo([other, followed]);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              liveStreamRepositoryProvider.overrideWithValue(fakeRepo),
              authRepositoryProvider.overrideWithValue(_FakeAuthRepo()),
              liveNowProvider.overrideWith(
                (ref) => Stream.value([other, followed]),
              ),
              liveFollowingUidsProvider.overrideWith(
                (ref) => Stream.value({'u-followed'}),
              ),
            ],
            child: const MaterialApp(home: LiveStreamsScreen()),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        // Directly renders LiveStreamViewerScreen without any tap-to-join card.
        expect(find.byType(LiveStreamViewerScreen), findsOneWidget);
        expect(find.text('FollowedHost'), findsOneWidget);

        // Scroll vertically to switch to the next live host.
        await tester.drag(find.byType(PageView), const Offset(0, -500));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        expect(find.text('RandomHost'), findsOneWidget);
      },
    );

    testWidgets('shows empty state with Go live and Schedule when none live', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(_FakeAuthRepo()),
            liveNowProvider.overrideWith((ref) => Stream.value(const [])),
            liveFollowingUidsProvider.overrideWith(
              (ref) => Stream.value(const <String>{}),
            ),
          ],
          child: const MaterialApp(home: LiveStreamsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No live streams right now'), findsOneWidget);
      expect(find.text('Go live'), findsWidgets);
      expect(find.text('Schedule'), findsOneWidget);
    });
  });
}

class _FakeAuthRepo implements AuthRepository {
  @override
  User? get currentUser => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeLiveRepo implements LiveStreamRepository {
  _FakeLiveRepo(this._streams);
  final List<LiveStreamModel> _streams;

  @override
  Future<LiveStreamModel?> getFreshLiveStream(String streamId) async {
    for (final s in _streams) {
      if (s.id == streamId) return s;
    }
    return null;
  }

  @override
  Stream<LiveStreamModel?> streamById(String streamId) {
    return Stream.value(_streams.where((s) => s.id == streamId).firstOrNull);
  }

  @override
  Stream<List<LiveChatMessage>> streamChat(String streamId) =>
      Stream.value(const []);

  @override
  Stream<List<LiveGiftEvent>> streamGiftEvents(String streamId) =>
      Stream.value(const []);

  @override
  Future<void> joinStream(String streamId) async {}

  @override
  Future<void> leaveStream(String streamId) async {}

  @override
  Future<void> updatePeakViewers(String streamId, int viewers) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
