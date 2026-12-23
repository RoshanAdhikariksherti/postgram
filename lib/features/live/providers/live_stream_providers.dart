import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/followers/repositories/follow_repository.dart';
import 'package:postgram/features/live/models/live_stream_model.dart';
import 'package:postgram/features/live/repositories/live_stream_repository.dart';

/// Data-layer providers for the Live feature (real Firestore streams).

/// Live streams happening right now.
final liveNowProvider = StreamProvider<List<LiveStreamModel>>((ref) {
  return ref.watch(liveStreamRepositoryProvider).streamLiveNow();
});

/// Upcoming scheduled streams.
final scheduledStreamsProvider = StreamProvider<List<LiveStreamModel>>((ref) {
  return ref.watch(liveStreamRepositoryProvider).streamScheduled();
});

/// One stream by id.
final liveStreamByIdProvider =
    StreamProvider.autoDispose.family<LiveStreamModel?, String>((ref, id) {
  return ref.watch(liveStreamRepositoryProvider).streamById(id);
});

/// Current live broadcast of a host (if any).
final hostLiveStreamProvider = StreamProvider.family<LiveStreamModel?, String>((
  ref,
  hostUid,
) {
  return ref.watch(liveStreamRepositoryProvider).streamByHost(hostUid);
});

/// Ended streams history for a host (summary/replay).
final liveHostHistoryProvider =
    FutureProvider.family<List<LiveStreamModel>, String>((ref, hostUid) {
      return ref.watch(liveStreamRepositoryProvider).getHostHistory(hostUid);
    });

/// Real-time chat for a stream.
final liveChatProvider =
    StreamProvider.autoDispose.family<List<LiveChatMessage>, String>((
  ref,
  streamId,
) {
  return ref.watch(liveStreamRepositoryProvider).streamChat(streamId);
});

/// Recent gifts delivered to a live room.
final liveGiftEventsProvider =
    StreamProvider.autoDispose.family<List<LiveGiftEvent>, String>((
  ref,
  streamId,
) {
  return ref.watch(liveStreamRepositoryProvider).streamGiftEvents(streamId);
});

/// UIDs that the signed-in user currently follows, used to prioritize live
/// streams from followed hosts when opening the Live tab.
final liveFollowingUidsProvider = StreamProvider<Set<String>>((ref) {
  final uid = ref.watch(authRepositoryProvider).currentUser?.uid;
  if (uid == null || uid.isEmpty) {
    return Stream<Set<String>>.value(const <String>{});
  }
  return ref.watch(followRepositoryProvider).streamFollowingUids(uid);
});

/// Orders live streams for direct-join playback:
/// 1. Live streams from users in [followingUids] (shuffled).
/// 2. Other live streams in random order (shuffled).
/// 3. Own stream (if any) last so a user doesn't auto-join themselves first.
List<LiveStreamModel> prioritizeLiveStreams({
  required List<LiveStreamModel> streams,
  required Set<String> followingUids,
  String? currentUid,
  math.Random? random,
}) {
  final rng = random ?? math.Random();
  final followed = <LiveStreamModel>[];
  final others = <LiveStreamModel>[];
  final own = <LiveStreamModel>[];

  for (final stream in streams) {
    if (stream.status != LiveStreamStatus.live) continue;
    if (currentUid != null &&
        currentUid.isNotEmpty &&
        stream.hostUid == currentUid) {
      own.add(stream);
    } else if (followingUids.contains(stream.hostUid)) {
      followed.add(stream);
    } else {
      others.add(stream);
    }
  }

  followed.shuffle(rng);
  others.shuffle(rng);
  return [...followed, ...others, ...own];
}
