import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/features/live/models/live_stream_model.dart';

final liveStreamRepositoryProvider = Provider<LiveStreamRepository>((ref) {
  return LiveStreamRepository(FirebaseFirestore.instance);
});

/// Real Firestore data layer for live streams:
/// stream lifecycle (schedule / go live / end), discovery, viewer
/// presence counters and live chat messages.
class LiveStreamRepository {
  final FirebaseFirestore _firestore;

  LiveStreamRepository(this._firestore);

  static const String _streamsCollection = 'live_streams';
  static const String _chatSubcollection = 'chat';
  static const String _giftsSubcollection = 'gifts';

  CollectionReference<Map<String, dynamic>> get _streams =>
      _firestore.collection(_streamsCollection);

  // ===========================================================================
  // LIFECYCLE
  // ===========================================================================

  /// Create (schedule) a live stream document and return it with its id.
  Future<LiveStreamModel> createStream({
    required String hostUid,
    required String hostUsername,
    required String hostDisplayName,
    String? hostPhotoUrl,
    required String title,
    String? description,
    LiveStreamCategory category = LiveStreamCategory.forYou,
    bool isPrivate = false,
    bool allowGifts = true,
    DateTime? scheduledStart,
    String visualEffectId = 'original',
  }) async {
    final doc = _streams.doc();
    final stream = LiveStreamModel(
      id: doc.id,
      hostUid: hostUid,
      hostUsername: hostUsername,
      hostDisplayName: hostDisplayName,
      hostPhotoUrl: hostPhotoUrl,
      title: title,
      description: description ?? '',
      category: category,
      status: scheduledStart != null
          ? LiveStreamStatus.scheduled
          : LiveStreamStatus.live,
      startedAt: DateTime.now(),
      scheduledStart: scheduledStart,
      isPrivate: isPrivate,
      allowGifts: allowGifts,
      streamKey: doc.id,
      roomId: doc.id,
      visualEffectId: visualEffectId,
    );
    await doc.set(stream.toFirestore());
    return stream;
  }

  /// Flip a stream to live (go-live button).
  Future<void> goLive(String streamId) async {
    final now = DateTime.now().toIso8601String();
    await _streams.doc(streamId).update({
      'status': LiveStreamStatus.live.name,
      'startedAt': now,
      'heartbeatAt': now,
    });
  }

  /// Host keep-alive. A live doc whose heartbeat is stale means the host
  /// app closed or lost network without ending the stream.
  Future<void> heartbeat(String streamId) async {
    await _streams.doc(streamId).update({
      'heartbeatAt': DateTime.now().toIso8601String(),
    });
  }

  /// Change the rendered camera look for the host and all live viewers.
  Future<void> updateVisualEffect(String streamId, String effectId) async {
    await _streams.doc(streamId).update({'visualEffectId': effectId});
  }

  /// End a live stream.
  Future<void> endStream(String streamId) async {
    await _streams.doc(streamId).update({
      'status': LiveStreamStatus.ended.name,
      'endedAt': DateTime.now().toIso8601String(),
    });
  }

  Future<void> deleteStream(String streamId) async {
    await _streams.doc(streamId).delete();
  }

  // ===========================================================================
  // DISCOVERY
  // ===========================================================================

  /// Currently-live public streams, newest first.
  Stream<List<LiveStreamModel>> streamLiveNow() {
    return _freshLive(
      _streams
          .where('status', isEqualTo: LiveStreamStatus.live.name)
          .where('isPrivate', isEqualTo: false)
          .orderBy('startedAt', descending: true)
          .limit(50),
    );
  }

  /// Streams count as live only while their host heartbeat is recent. The
  /// query is re-filtered periodically so a stale stream drops off the list
  /// even though Firestore sends no new snapshot for it.
  Stream<List<LiveStreamModel>> _freshLive(Query<Map<String, dynamic>> query) {
    late StreamController<List<LiveStreamModel>> controller;
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? sub;
    Timer? timer;
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs = const [];

    void emit() {
      if (controller.isClosed) return;
      final now = DateTime.now();
      controller.add(
        docs
            .where((d) => _isFresh(d.data()['heartbeatAt'], now))
            .map(LiveStreamModel.fromFirestore)
            .toList(),
      );
    }

    controller = StreamController<List<LiveStreamModel>>(
      onListen: () {
        sub = query.snapshots().listen((snap) {
          docs = snap.docs;
          emit();
        }, onError: controller.addError);
        timer = Timer.periodic(const Duration(seconds: 20), (_) => emit());
      },
      onCancel: () async {
        timer?.cancel();
        await sub?.cancel();
      },
    );
    return controller.stream;
  }

  static const Duration _staleAfter = Duration(seconds: 90);

  static bool _isFresh(Object? heartbeat, DateTime now) {
    if (heartbeat is! String) return false;
    final at = DateTime.tryParse(heartbeat);
    return at != null && now.difference(at) < _staleAfter;
  }

  /// Scheduled upcoming streams.
  Stream<List<LiveStreamModel>> streamScheduled() {
    return _streams
        .where('status', isEqualTo: LiveStreamStatus.scheduled.name)
        .where('isPrivate', isEqualTo: false)
        .orderBy('scheduledStart', descending: false)
        .limit(50)
        .snapshots()
        .map((snap) => snap.docs.map(LiveStreamModel.fromFirestore).toList());
  }

  /// One stream by id.
  Future<LiveStreamModel?> getStream(String streamId) async {
    final doc = await _streams.doc(streamId).get();
    if (!doc.exists) return null;
    return LiveStreamModel.fromFirestore(doc);
  }

  /// Returns only streams that are still live and have a recent host heartbeat.
  /// This prevents stale cards from leaving viewers on an endless connect state.
  Future<LiveStreamModel?> getFreshLiveStream(String streamId) async {
    final doc = await _streams.doc(streamId).get();
    final data = doc.data();
    if (!doc.exists ||
        data == null ||
        data['status'] != LiveStreamStatus.live.name) {
      return null;
    }
    final heartbeat = data['heartbeatAt'] ?? data['startedAt'];
    if (!_isFresh(heartbeat, DateTime.now())) return null;
    return LiveStreamModel.fromFirestore(doc);
  }

  /// Live document updates, including the current shared visual effect.
  Stream<LiveStreamModel?> streamById(String streamId) {
    return _streams.doc(streamId).snapshots().map((doc) {
      if (!doc.exists) return null;
      return LiveStreamModel.fromFirestore(doc);
    });
  }

  /// Live stream of one host (their current broadcast, if any).
  Stream<LiveStreamModel?> streamByHost(String hostUid) {
    return _freshLive(
      _streams
          .where('hostUid', isEqualTo: hostUid)
          .where('status', isEqualTo: LiveStreamStatus.live.name)
          .limit(1),
    ).map((list) => list.isEmpty ? null : list.first);
  }

  /// Ended streams for a host (for the summary/replay screen).
  Future<List<LiveStreamModel>> getHostHistory(String hostUid) async {
    final snap = await _streams
        .where('hostUid', isEqualTo: hostUid)
        .orderBy('startedAt', descending: true)
        .limit(20)
        .get();
    return snap.docs.map(LiveStreamModel.fromFirestore).toList();
  }

  /// Total number of chat messages saved for a stream, including older messages
  /// outside the live chat's in-memory display window.
  Future<int> countChatMessages(String streamId) async {
    final result = await _streams
        .doc(streamId)
        .collection(_chatSubcollection)
        .count()
        .get();
    return result.count ?? 0;
  }

  Future<Set<String>> getPendingGuestInviteIds(String streamId) async {
    final snapshot = await _streams
        .doc(streamId)
        .collection('invites')
        .where('status', isEqualTo: 'pending')
        .get();
    return snapshot.docs.map((doc) => doc.id).toSet();
  }

  Future<void> sendGuestInvite({
    required String streamId,
    required String hostUid,
    required String inviteeUid,
  }) async {
    if (hostUid.isEmpty || inviteeUid.isEmpty || hostUid == inviteeUid) {
      throw ArgumentError('Choose another signed-in user to invite.');
    }
    await _streams.doc(streamId).collection('invites').doc(inviteeUid).set({
      'streamId': streamId,
      'hostUid': hostUid,
      'inviteeUid': inviteeUid,
      'status': 'pending',
      'invitedAt': FieldValue.serverTimestamp(),
    });
  }

  // ===========================================================================
  // VIEWERS
  // ===========================================================================

  /// Join: bump the viewer count atomically.
  Future<void> joinStream(String streamId) async {
    await _streams.doc(streamId).update({
      'viewerCount': FieldValue.increment(1),
    });
  }

  /// Leave: bump the viewer count down (floored at 0 by callers' logic).
  Future<void> leaveStream(String streamId) async {
    final ref = _streams.doc(streamId);
    await _firestore.runTransaction((tx) async {
      final doc = await tx.get(ref);
      final current = (doc.data()?['viewerCount'] as int?) ?? 0;
      tx.update(ref, {'viewerCount': current > 0 ? current - 1 : 0});
    });
  }

  // ===========================================================================
  // LIVE CHAT
  // ===========================================================================

  /// Post a chat message into the stream's chat subcollection.
  Future<void> sendChatMessage({
    required String streamId,
    required String userId,
    required String username,
    String? photoUrl,
    required String text,
    String kind = 'message',
  }) async {
    await _streams.doc(streamId).collection(_chatSubcollection).add({
      'userId': userId,
      'username': username,
      'photoUrl': photoUrl,
      'text': text,
      'kind': kind,
      'sentAt': DateTime.now().toIso8601String(),
    });
  }

  /// Real-time chat feed for a stream.
  Stream<List<LiveChatMessage>> streamChat(String streamId) {
    return _streams
        .doc(streamId)
        .collection(_chatSubcollection)
        .orderBy('sentAt', descending: true)
        .snapshots()
        .map(
          (snap) => snap.docs.map((d) {
            final data = d.data();
            return LiveChatMessage(
              id: d.id,
              userId: data['userId'] ?? '',
              username: data['username'] ?? '',
              photoUrl: data['photoUrl'],
              text: data['text'] ?? '',
              kind: data['kind'] as String? ?? 'message',
              sentAt: DateTime.tryParse(data['sentAt'] ?? '') ?? DateTime.now(),
            );
          }).toList(),
        );
  }

  /// Send a gift to everyone watching. The gift event and chat notice are
  /// committed together so viewers never see one without the other.
  Future<void> sendGift({
    required String streamId,
    required String userId,
    required String username,
    String? photoUrl,
    required String giftName,
    required String emoji,
    required int points,
  }) async {
    if (userId.isEmpty) throw StateError('Sign in to send a live gift.');
    final stream = _streams.doc(streamId);
    final gift = stream.collection(_giftsSubcollection).doc();
    final chat = stream.collection(_chatSubcollection).doc();
    final sentAt = DateTime.now().toIso8601String();
    final batch = _firestore.batch();
    batch.set(gift, {
      'userId': userId,
      'username': username,
      'photoUrl': photoUrl,
      'name': giftName,
      'emoji': emoji,
      'points': points,
      'sentAt': sentAt,
    });
    batch.set(chat, {
      'userId': userId,
      'username': username,
      'photoUrl': photoUrl,
      'text': 'sent $emoji $giftName ($points points)',
      'kind': 'gift',
      'sentAt': sentAt,
    });
    await batch.commit();
  }

  /// Recent live gifts used for the shared animation and gift counter.
  Stream<List<LiveGiftEvent>> streamGiftEvents(String streamId) {
    return _streams
        .doc(streamId)
        .collection(_giftsSubcollection)
        .orderBy('sentAt', descending: true)
        .limit(100)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs.map(LiveGiftEvent.fromFirestore).toList(),
        );
  }
}

/// Chat message model used by [LiveStreamRepository.streamChat].
class LiveChatMessage {
  final String id;
  final String userId;
  final String username;
  final String? photoUrl;
  final String text;
  final String kind;
  final DateTime sentAt;

  LiveChatMessage({
    required this.id,
    required this.userId,
    required this.username,
    this.photoUrl,
    required this.text,
    this.kind = 'message',
    required this.sentAt,
  });
}

class LiveGiftEvent {
  final String id;
  final String userId;
  final String username;
  final String? photoUrl;
  final String name;
  final String emoji;
  final int points;
  final DateTime sentAt;

  const LiveGiftEvent({
    required this.id,
    required this.userId,
    required this.username,
    this.photoUrl,
    required this.name,
    required this.emoji,
    required this.points,
    required this.sentAt,
  });

  factory LiveGiftEvent.fromFirestore(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    return LiveGiftEvent(
      id: doc.id,
      userId: data['userId'] as String? ?? '',
      username: data['username'] as String? ?? 'Viewer',
      photoUrl: data['photoUrl'] as String?,
      name: data['name'] as String? ?? 'Gift',
      emoji: data['emoji'] as String? ?? '🎁',
      points: data['points'] as int? ?? 0,
      sentAt:
          DateTime.tryParse(data['sentAt'] as String? ?? '') ?? DateTime.now(),
    );
  }
}
