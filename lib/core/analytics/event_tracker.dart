import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// ============================================================================
/// EVENT TRACKER
/// ============================================================================
///
/// Client-side behavioural-event collection for the feed ranking + analytics
/// system (spec §3). Designed for the **Spark free plan**: there are no Cloud
/// Functions, so events are written directly from the app into Firestore as an
/// append-only log plus atomic `post_analytics` counters.
///
/// Guarantees required by the spec:
///  - **Batching**: events are buffered and committed with a single
///    [WriteBatch] every [batchLimit] events or on an explicit [flush]
///    (e.g. app pause), never one write per event.
///  - **Impression dedup**: an impression for a given post is recorded at most
///    once per session ([_sessionImpressions]), preventing double-count from
///    scroll re-renders / re-sorts.
///  - **Privacy-aware**: only a fixed, non-sensitive field set is written
///    (type, actor uid, target id, content type, timestamp, session id, a
///    whitelisted context map). No location, contact, or free-text PII.
///  - **Allowlist**: unknown event [type]s are dropped so the client can never
///    write a row the security rules would reject.
///
/// NOTE: writes only succeed once the Phase-2 rules
/// (`events`, `post_analytics`, `users/{uid}/impressions`) are deployed to the
/// target project. Until then the service is code-complete and the batch commit
/// surfaces a permission error in the console (never silently swallowed).
class FeedEventType {
  const FeedEventType._();

  static const String impression = 'impression';
  static const String view = 'view';
  static const String open = 'open';
  static const String notInterested = 'not_interested';
  static const String hide = 'hide';
  static const String profileVisit = 'profile_visit';
  static const String search = 'search';

  // Reel-specific behavioural events (spec §4). They share the `events` log with
  // the feed events but carry `contentType == 'reel'` so the dashboard can
  // separate them and the ranker can aggregate watch/completion/replay/skip.
  static const String completion = 'completion';
  static const String replay = 'replay';
  static const String skip = 'skip';
  static const String watchDuration = 'watch_duration';

  /// The exact set the security rules accept. Keep in lock-step with the
  /// `events` create rule in firestore.rules.
  static const Set<String> allowed = <String>{
    impression,
    view,
    open,
    notInterested,
    hide,
    profileVisit,
    search,
    completion,
    replay,
    skip,
    watchDuration,
  };
}

class _PendingEvent {
  const _PendingEvent(
    this.type,
    this.targetId,
    this.contentType,
    this.context,
  );
  final String type;
  final String targetId;
  final String contentType;
  final Map<String, Object?>? context;
}

class EventTracker {
  EventTracker(
    this._firestore, {
    this.batchLimit = 40,
    String? sessionId,
  }) : _sessionId = sessionId ??
            DateTime.now().microsecondsSinceEpoch.toRadixString(36);

  final FirebaseFirestore _firestore;

  /// Number of buffered events that triggers an automatic flush.
  final int batchLimit;

  final String _sessionId;
  final List<_PendingEvent> _buffer = <_PendingEvent>[];
  final Set<String> _sessionImpressions = <String>{};
  bool _flushing = false;

  String get sessionId => _sessionId;

  /// Record a feed impression for [postId]. Deduplicated per session so a post
  /// scrolled past repeatedly is counted once. [position] is its 0-based slot in
  /// the rendered feed (for average-position analytics) and [feedMode] is the
  /// tab name (forYou / following / …).
  void impression(
    String postId, {
    int? position,
    String? feedMode,
  }) {
    if (postId.isEmpty) return;
    if (!_sessionImpressions.add(postId)) return; // already counted this session
    _enqueue(
      FeedEventType.impression,
      postId,
      'post',
      <String, Object?>{'position': position, 'feedMode': feedMode},
    );
  }

  // --- Reel behavioural events (spec §4) ------------------------------------
  // All write to the shared `events` log with `contentType == 'reel'`; the
  // flusher folds them into `reel_analytics/{reelId}` durable counters.

  void reelImpression(String reelId, {int? position, String? feedMode}) {
    if (reelId.isEmpty) return;
    if (!_sessionImpressions.add(reelId)) return; // deduped per session
    _enqueue(
      FeedEventType.impression,
      reelId,
      'reel',
      <String, Object?>{'position': position, 'feedMode': feedMode},
    );
  }

  void reelViewStart(String reelId) =>
      logEvent(FeedEventType.view, reelId, 'reel');

  /// [seconds] is measured foreground playback; [completed] when the viewer
  /// reached the end. Also folds [seconds] into the reel's aggregate watch time.
  void reelWatchDuration(
    String reelId,
    int seconds, {
    int? durationSeconds,
    bool completed = false,
  }) {
    if (reelId.isEmpty || seconds <= 0) return;
    _enqueue(
      FeedEventType.watchDuration,
      reelId,
      'reel',
      <String, Object?>{
        'seconds': seconds,
        'duration': durationSeconds,
        'completed': completed,
      },
    );
  }

  void reelCompletion(String reelId) =>
      logEvent(FeedEventType.completion, reelId, 'reel');

  void reelReplay(String reelId) =>
      logEvent(FeedEventType.replay, reelId, 'reel');

  void reelSkip(String reelId) => logEvent(FeedEventType.skip, reelId, 'reel');

  void reelNotInterested(String reelId) =>
      logAndFlush(FeedEventType.notInterested, reelId, 'reel');

  void reelProfileVisit(String creatorId) =>
      logAndFlush(FeedEventType.profileVisit, creatorId, 'reel');

  /// Record an arbitrary allowed event. Returns false if the type is not in the
  /// allowlist (dropped rather than written and rejected by rules).
  bool logEvent(
    String type,
    String targetId,
    String contentType, {
    Map<String, Object?>? context,
  }) {
    if (!FeedEventType.allowed.contains(type)) return false;
    _enqueue(type, targetId, contentType, context);
    return true;
  }

  /// Log an event and schedule a background flush (fire-and-forget). Used by
  /// one-off UI actions (open / profile_visit / search / not_interested / hide)
  /// so a single tap is persisted without the caller managing the batch.
  void logAndFlush(
    String type,
    String targetId,
    String contentType, {
    Map<String, Object?>? context,
  }) {
    if (!logEvent(type, targetId, contentType, context: context)) return;
    unawaited(flush());
  }

  /// Record one feed-generation request into the daily rollup (spec §4 "Feed
  /// Analytics": feed requests, candidates generated/filtered, empty-feed
  /// frequency, feed latency). Aggregated into `feed_rollups/{day}` so the
  /// dashboard reads a handful of docs instead of scanning the event log.
  void recordFeedRequest({
    required int candidates,
    required int filtered,
    required bool empty,
    required int latencyMs,
  }) {
    unawaited(_incrementRollup(<String, num>{
      'requests': 1,
      'candidates': candidates,
      'filtered': filtered,
      'emptyCount': empty ? 1 : 0,
      'sumLatencyMs': latencyMs,
    }));
  }

  static String _dayId([DateTime? now]) {
    final d = now ?? DateTime.now().toUtc();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)}';
  }

  /// Atomic increment of the current day's rollup doc. Never throws to the
  /// caller; failures are logged (spec: no silent failure).
  Future<void> _incrementRollup(Map<String, num> fields) async {
    if (FirebaseAuth.instance.currentUser == null) return;
    try {
      await _firestore
          .collection('feed_rollups')
          .doc(_dayId())
          .set(<String, Object?>{
        ...fields.map((k, v) => MapEntry(k, FieldValue.increment(v))),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (err) {
      debugPrint('EventTracker._incrementRollup failed: $err');
    }
  }

  /// Fold the batched events into a single daily-rollup increment write
  /// (impressions/opens/negative counts + average-position inputs).
  void _applyRollups(WriteBatch batch, List<_PendingEvent> pending) {
    final counts = <String, int>{};
    var sumPosition = 0;
    var positionCount = 0;
    for (final e in pending) {
      counts[e.type] = (counts[e.type] ?? 0) + 1;
      final pos = e.context?['position'];
      if (e.type == FeedEventType.impression && pos is num) {
        sumPosition += pos.toInt();
        positionCount += 1;
      }
    }
    final rollup = <String, num>{
      if (counts[FeedEventType.impression] != null)
        'impressions': counts[FeedEventType.impression]!,
      if (counts[FeedEventType.open] != null) 'opens': counts[FeedEventType.open]!,
      if (counts[FeedEventType.notInterested] != null)
        'notInterested': counts[FeedEventType.notInterested]!,
      if (counts[FeedEventType.hide] != null) 'hidden': counts[FeedEventType.hide]!,
      if (positionCount > 0) 'sumPosition': sumPosition,
      if (positionCount > 0) 'positionCount': positionCount,
    };
    if (rollup.isEmpty) return;
    batch.set(
      _firestore.collection('feed_rollups').doc(_dayId()),
      <String, Object?>{
        ...rollup.map((k, v) => MapEntry(k, FieldValue.increment(v))),
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  void _enqueue(
    String type,
    String targetId,
    String contentType,
    Map<String, Object?>? context,
  ) {
    if (targetId.isEmpty) return;
    _buffer.add(_PendingEvent(type, targetId, contentType, context));
    if (_buffer.length >= batchLimit) {
      // Fire-and-forget; flush logs its own failures.
      unawaited(flush());
    }
  }

  /// Commit the buffered events in one batch + bump the matching
  /// `post_analytics` counters. Safe to call repeatedly; concurrent calls are
  /// coalesced via [_flushing].
  Future<void> flush() async {
    if (_buffer.isEmpty || _flushing) return;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      // Anonymous: drop, do not attribute events to a non-existent actor.
      _buffer.clear();
      return;
    }
    _flushing = true;
    final pending = List<_PendingEvent>.of(_buffer);
    _buffer.clear();
    try {
      final batch = _firestore.batch();
      for (final e in pending) {
        final data = <String, Object?>{
          'type': e.type,
          'actor': uid,
          'targetId': e.targetId,
          'contentType': e.contentType,
          'sessionId': _sessionId,
          'ts': FieldValue.serverTimestamp(),
          if (e.context != null) 'context': _cleanContext(e.context!),
        };
        batch.set(_firestore.collection('events').doc(), data);

        // Durable per-target aggregate for signals that have no existing counter
        // in the content doc. Posts fold into `post_analytics`, reels into
        // `reel_analytics` (spec §4/§10). Atomic increments only.
        if (e.contentType == 'reel') {
          final agg = _reelAggregate(e);
          if (agg != null) {
            batch.set(
              _firestore.collection('reel_analytics').doc(e.targetId),
              <String, Object?>{
                ...agg.map((k, v) => MapEntry(k, FieldValue.increment(v))),
                'updatedAt': FieldValue.serverTimestamp(),
              },
              SetOptions(merge: true),
            );
          }
        } else {
          final aggField = _aggregateField(e.type);
          if (aggField != null) {
            batch.set(
              _firestore.collection('post_analytics').doc(e.targetId),
              <String, Object?>{
                aggField: FieldValue.increment(1),
                'updatedAt': FieldValue.serverTimestamp(),
              },
              SetOptions(merge: true),
            );
          }
        }
      }
      _applyRollups(batch, pending);
      await batch.commit();
    } catch (err, st) {
      // Never swallow: this is the difference between "tracking works" and a
      // silent no-op. Re-queue so a transient failure can be retried next flush.
      if (_buffer.length < batchLimit * 4) {
        _buffer.insertAll(0, pending);
      }
      debugPrint('EventTracker.flush failed: $err\n$st');
    } finally {
      _flushing = false;
    }
  }

  static String? _aggregateField(String type) {
    switch (type) {
      case FeedEventType.impression:
        return 'impressions';
      case FeedEventType.open:
        return 'opens';
      case FeedEventType.notInterested:
        return 'notInterested';
      case FeedEventType.hide:
        return 'hidden';
      default:
        return null;
    }
  }

  /// Per-reel durable counters folded from a single reel event. Returns the
  /// field→increment map, or null when the event has no aggregate.
  static Map<String, num>? _reelAggregate(_PendingEvent e) {
    switch (e.type) {
      case FeedEventType.impression:
        return const {'impressions': 1};
      case FeedEventType.view:
        return const {'views': 1};
      case FeedEventType.completion:
        return const {'completions': 1};
      case FeedEventType.replay:
        return const {'replays': 1};
      case FeedEventType.skip:
        return const {'skips': 1};
      case FeedEventType.notInterested:
        return const {'notInterested': 1};
      case FeedEventType.profileVisit:
        return const {'profileVisits': 1};
      case FeedEventType.watchDuration:
        final seconds = e.context?['seconds'];
        if (seconds is num && seconds > 0) {
          return {'watchSeconds': seconds};
        }
        return null;
      default:
        return null;
    }
  }

  /// Drop nulls and clamp the context map to primitive, bounded values so the
  /// rules' shape check passes and no oversized blob is written.
  Map<String, Object?> _cleanContext(Map<String, Object?> context) {
    final out = <String, Object?>{};
    context.forEach((k, v) {
      if (v == null) return;
      if (v is num || v is bool) {
        out[k] = v;
      } else if (v is String) {
        out[k] = v.length > 64 ? v.substring(0, 64) : v;
      }
    });
    return out;
  }
}

/// App-wide event tracker (single buffered instance for the whole session).
final eventTrackerProvider = Provider<EventTracker>((ref) {
  return EventTracker(FirebaseFirestore.instance);
});
