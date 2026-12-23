import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';
import 'package:postgram/core/config/app_constants.dart';
import 'package:postgram/features/creator/repositories/creator_stats_ledger.dart';
import 'package:postgram/features/live/models/live_stream_model.dart';
import 'package:postgram/shared/models/notification_model.dart';

final liveStreamRepositoryProvider = Provider<LiveStreamRepository>((ref) {
  return LiveStreamRepository(FirebaseFirestore.instance);
});

/// A single live viewer resolved from the WebRTC peer presence plus their
/// public profile fields, used by the host's "watching" list.
class LiveViewer {
  final String uid;
  final String displayName;
  final String username;
  final String photoUrl;

  const LiveViewer({
    required this.uid,
    required this.displayName,
    required this.username,
    required this.photoUrl,
  });
}

/// Real Firestore data layer for live streams:
/// stream lifecycle (schedule / go live / end), discovery, viewer
/// presence counters and live chat messages.
class LiveStreamRepository {
  final FirebaseFirestore _firestore;
  final FirebaseFunctions? _functionsOverride;

  LiveStreamRepository(this._firestore, {FirebaseFunctions? functions})
      : _functionsOverride = functions;

  FirebaseFunctions get _functions =>
      _functionsOverride ?? FirebaseFunctions.instance;

  static const String _streamsCollection = 'live_streams';
  static const String _chatSubcollection = 'chat';
  static const String _chatRateSubcollection = 'chat_rate';
  static const String _giftsSubcollection = 'gifts';
  static const int maxChatMessageLength = 500;
  static const Uuid _uuid = Uuid();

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
    bool allowComments = true,
    bool saveReplay = true,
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
      allowComments: allowComments,
      saveReplay: saveReplay,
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

  /// Notifies the host's followers that a live stream just started so they
  /// can join in real time. Fans out one notification document per follower
  /// (batched, capped). The Cloud Function `onNotificationCreated` turns each
  /// of these into an FCM push, so followers are alerted even when the app is
  /// closed. Fire-and-forget: any failure is swallowed so the broadcast never
  /// depends on notifications.
  ///
  /// Uses [NotificationType.live] (distinct from [NotificationType.liveInvite],
  /// which is a personal guest invite) so the push reads "X is live now".
  Future<void> notifyFollowersLive({
    required String hostUid,
    required String hostUsername,
    required String hostDisplayName,
    String? hostPhotoUrl,
    required String streamId,
    int maxFollowers = 500,
  }) async {
    if (hostUid.isEmpty || streamId.isEmpty) return;
    try {
      final followers = await _firestore
          .collection(AppConstants.usersCollection)
          .doc(hostUid)
          .collection('followers')
          .limit(maxFollowers)
          .get();
      if (followers.docs.isEmpty) return;

      final notifications =
          _firestore.collection(AppConstants.notificationsCollection);
      final now = DateTime.now().toIso8601String();
      var batch = _firestore.batch();
      var pending = 0;
      for (final doc in followers.docs) {
        final followerUid = doc.id;
        if (followerUid.isEmpty || followerUid == hostUid) continue;
        batch.set(notifications.doc(), {
          'targetUid': followerUid,
          'actorUid': hostUid,
          'actorUsername': hostUsername,
          'actorDisplayName': hostDisplayName,
          'actorPhotoUrl': hostPhotoUrl,
          'type': NotificationType.live.name,
          'postId': streamId,
          'previewText': 'is live now — join the stream',
          'isRead': false,
          'createdAt': now,
        });
        if (++pending >= 400) {
          await batch.commit();
          batch = _firestore.batch();
          pending = 0;
        }
      }
      if (pending > 0) await batch.commit();
    } catch (error) {
      debugPrint('Live follower notification fan-out failed: $error');
    }
  }

  /// Asks the signaling server (`SIGNALING_URL`) to fan out an FCM push to the
  /// host's followers so they are alerted even when the app is closed. Best
  /// effort: any failure (server not deployed, offline) is logged, never
  /// thrown, and does not affect the broadcast or the in-app notifications.
  Future<void> sendLiveGoLivePush(String streamId) async {
    final rawUrl = AppConstants.defaultSignalingUrl.trim();
    if (rawUrl.isEmpty || streamId.isEmpty) return;
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;
      final token = await user.getIdToken();
      // The signaling URL may be a ws(s):// endpoint; the REST call needs http(s).
      final baseUrl = rawUrl
          .replaceFirst('wss://', 'https://')
          .replaceFirst('ws://', 'http://')
          .replaceAll(RegExp(r'/+$'), '');
      final response = await http
          .post(
            Uri.parse('$baseUrl/api/live/notify'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({'streamId': streamId}),
          )
          .timeout(const Duration(seconds: 15));
      if (response.statusCode >= 400) {
        debugPrint(
          'Live go-live push failed: ${response.statusCode} ${response.body}',
        );
      }
    } catch (error) {
      debugPrint('Live go-live push request failed: $error');
    }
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

  /// Host-side live settings applied mid-broadcast or at creation time.
  Future<void> updateStreamSettings(
    String streamId, {
    bool? allowGifts,
    bool? allowComments,
  }) async {
    await _streams.doc(streamId).update({
      if (allowGifts != null) 'allowGifts': allowGifts,
      if (allowComments != null) 'allowComments': allowComments,
    });
  }

  /// Peak viewer tracking is now server-authoritative inside the
  /// `joinLiveStream` Cloud Function so clients cannot inflate popularity
  /// metrics. Kept as a no-op for source compatibility.
  Future<void> updatePeakViewers(String streamId, int viewers) async {}

  Future<void> deleteStream(String streamId) async {
    // Archive the stream's final viewer count and deleted-live counter to the
    // lifetime ledger BEFORE the doc is deleted. Gift events/points are now
    // credited atomically by the `sendLiveGift` Cloud Function, so they are
    // intentionally NOT re-added here to prevent double counting.
    final snap = await _streams.doc(streamId).get();
    if (snap.exists) {
      final data = snap.data() ?? const <String, dynamic>{};
      final hostUid = (data['hostUid'] ?? '').toString();
      if (hostUid.isNotEmpty) {
        await CreatorStatsLedger.ref(_firestore, hostUid).set(
          CreatorStatsLedger.liveIncrements(
            viewers: (data['viewerCount'] as num?)?.toInt() ?? 0,
          ),
          SetOptions(merge: true),
        );
      }
    }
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

  /// New followers gained while the stream ran: the follow actions are stored
  /// as `kind: 'follow'` chat events, so the aggregate is exact.
  Future<int> countNewFollowers(String streamId) async {
    final result = await _streams
        .doc(streamId)
        .collection(_chatSubcollection)
        .where('kind', isEqualTo: 'follow')
        .count()
        .get();
    return result.count ?? 0;
  }

  /// Total gift points sent to a stream (for the summary screen).
  Future<int> sumGiftPoints(String streamId) async {
    final snap = await _streams
        .doc(streamId)
        .collection(_giftsSubcollection)
        .get();
    var total = 0;
    for (final doc in snap.docs) {
      total += (doc.data()['points'] as int?) ?? 0;
    }
    return total;
  }

  /// Update a scheduled stream's go-live settings before broadcasting it.
  Future<void> adoptScheduledStream(
    String streamId, {
    required String title,
    required String description,
    required LiveStreamCategory category,
    bool allowGifts = true,
    bool allowComments = true,
    bool saveReplay = true,
    String visualEffectId = 'original',
  }) async {
    final now = DateTime.now().toIso8601String();
    await _streams.doc(streamId).update({
      'title': title,
      'description': description,
      'category': category.name,
      'allowGifts': allowGifts,
      'allowComments': allowComments,
      'saveReplay': saveReplay,
      'visualEffectId': visualEffectId,
      'status': LiveStreamStatus.live.name,
      'startedAt': now,
      'heartbeatAt': now,
      'viewerCount': 0,
      'peakViewers': 0,
    });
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

  /// Join: register the authenticated viewer session server-side so
  /// viewerCount and peakViewers are accurate, idempotent, and tamper-proof.
  Future<void> joinStream(String streamId) async {
    if (streamId.isEmpty) return;
    await _functions.httpsCallable('joinLiveStream').call<Map<String, dynamic>>({
      'streamId': streamId,
    });
  }

  /// Leave: deregister the authenticated viewer session server-side
  /// (idempotent, floored at 0, never lowers peakViewers).
  Future<void> leaveStream(String streamId) async {
    if (streamId.isEmpty) return;
    await _functions.httpsCallable('leaveLiveStream').call<Map<String, dynamic>>({
      'streamId': streamId,
    });
  }

  // ===========================================================================
  // LIVE CHAT
  // ===========================================================================

  /// Post a chat message into the stream's chat subcollection atomically with
  /// the sender's per-stream rate-limit timestamp.
  Future<void> sendChatMessage({
    required String streamId,
    required String userId,
    required String username,
    String? photoUrl,
    required String text,
    String kind = 'message',
  }) async {
    final trimmedText = text.trim();
    if (trimmedText.isEmpty) {
      throw ArgumentError('Chat message cannot be empty.');
    }
    if (trimmedText.length > maxChatMessageLength) {
      throw ArgumentError(
        'Chat message exceeds $maxChatMessageLength characters.',
      );
    }
    if (kind != 'message' && kind != 'emoji' && kind != 'follow') {
      throw ArgumentError('Unsupported chat message kind: $kind');
    }
    final safeUsername = username.trim();
    if (safeUsername.isEmpty) {
      throw ArgumentError('Chat username cannot be empty.');
    }

    final streamRef = _streams.doc(streamId);
    final msgRef = streamRef.collection(_chatSubcollection).doc();
    final rateRef = streamRef.collection(_chatRateSubcollection).doc(userId);
    final batch = _firestore.batch();
    batch.set(msgRef, {
      'userId': userId,
      'username': safeUsername.length > 64
          ? safeUsername.substring(0, 64)
          : safeUsername,
      'photoUrl': photoUrl,
      'text': trimmedText,
      'kind': kind,
      'sentAt': FieldValue.serverTimestamp(),
    });
    batch.set(rateRef, {
      'lastMessageAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }

  /// Real-time chat feed for a stream.
  Stream<List<LiveChatMessage>> streamChat(String streamId) {
    return _streams
        .doc(streamId)
        .collection(_chatSubcollection)
        .orderBy('sentAt', descending: true)
        .limit(100)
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
              sentAt: _parseLiveSentAt(data['sentAt']),
            );
          }).toList(),
        );
  }

  /// Live presence: the viewers currently connected via the WebRTC peer docs,
  /// resolved to their public profile fields. Only the host (and each viewer
  /// for their own doc) can read `rtc_peers` per the Firestore rules.
  Stream<List<LiveViewer>> streamViewers(String streamId) {
    return _streams
        .doc(streamId)
        .collection('rtc_peers')
        .snapshots()
        .asyncMap((snap) async {
          final uids = snap.docs.map((d) => d.id).toList();
          if (uids.isEmpty) return const <LiveViewer>[];
          final viewers = await Future.wait(
            uids.map((uid) async {
              try {
                final doc = await _firestore
                    .collection(AppConstants.usersCollection)
                    .doc(uid)
                    .get();
                final data = doc.data() ?? const <String, dynamic>{};
                return LiveViewer(
                  uid: uid,
                  displayName:
                      (data['displayName'] ??
                              data['username'] ??
                              'User')
                          .toString(),
                  username: (data['username'] ?? '').toString(),
                  photoUrl: (data['photoUrl'] ?? '').toString(),
                );
              } catch (_) {
                return LiveViewer(
                  uid: uid,
                  displayName: 'User',
                  username: '',
                  photoUrl: '',
                );
              }
            }),
          );
          return viewers;
        });
  }

  /// Send a gift via the trusted `sendLiveGift` Cloud Function.
  ///
  /// The backend validates [giftId] against the authoritative catalog, verifies
  /// stream eligibility and sender wallet balance, debits the sender wallet,
  /// credits creator earnings, and writes the immutable gift + chat fan-out
  /// documents atomically with idempotency protection.
  Future<Map<String, dynamic>> sendGift({
    required String streamId,
    required String giftId,
    String? idempotencyKey,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw StateError('Sign in to send a live gift.');
    }
    final key = (idempotencyKey != null && idempotencyKey.trim().isNotEmpty)
        ? idempotencyKey.trim()
        : _uuid.v4();
    final result = await _functions
        .httpsCallable('sendLiveGift')
        .call<Map<String, dynamic>>({
      'streamId': streamId,
      'giftId': giftId,
      'idempotencyKey': key,
    });
    return Map<String, dynamic>.from(result.data);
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
      sentAt: _parseLiveSentAt(data['sentAt']),
    );
  }
}

/// Parses a live gift/chat `sentAt` field into a [DateTime].
///
/// New writes use [FieldValue.serverTimestamp] (a Firestore [Timestamp]); older
/// documents may still hold an ISO string. A still-pending server timestamp
/// reads back as `null`, in which case we fall back to the local clock so the
/// sender's own optimistic view keeps working.
DateTime _parseLiveSentAt(Object? value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String && value.isNotEmpty) {
    return DateTime.tryParse(value) ?? DateTime.now();
  }
  return DateTime.now();
}
