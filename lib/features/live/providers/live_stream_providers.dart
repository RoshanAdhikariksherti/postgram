import 'package:flutter_riverpod/flutter_riverpod.dart';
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
final liveStreamByIdProvider = StreamProvider.family<LiveStreamModel?, String>((
  ref,
  id,
) {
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
final liveChatProvider = StreamProvider.family<List<LiveChatMessage>, String>((
  ref,
  streamId,
) {
  return ref.watch(liveStreamRepositoryProvider).streamChat(streamId);
});

/// Recent gifts delivered to a live room.
final liveGiftEventsProvider =
    StreamProvider.family<List<LiveGiftEvent>, String>((ref, streamId) {
      return ref.watch(liveStreamRepositoryProvider).streamGiftEvents(streamId);
    });
