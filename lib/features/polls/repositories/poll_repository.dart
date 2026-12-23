import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/config/app_constants.dart';
import 'package:postgram/features/creator/repositories/creator_stats_ledger.dart';
import 'package:postgram/features/notifications/repositories/notification_repository.dart';
import 'package:postgram/features/polls/models/poll_model.dart';
import 'package:postgram/shared/models/notification_model.dart';
import 'package:postgram/shared/models/post_model.dart' show PostModel;

/// Firestore backed polls. A poll lives in `polls`; every vote is recorded in
/// the `voters` map and counted inside one transaction.
class PollRepository {
  PollRepository({FirebaseFirestore? firestore}) : _firestoreInstance = firestore;

  final FirebaseFirestore? _firestoreInstance;

  /// Resolved on first use so the repository can be created before Firebase is
  /// ready.
  FirebaseFirestore get _firestore =>
      _firestoreInstance ?? FirebaseFirestore.instance;
  static const String collection = 'polls';

  String get _uid => FirebaseAuth.instance.currentUser?.uid ?? '';
  CollectionReference<Map<String, dynamic>> get _polls =>
      _firestore.collection(collection);

  Future<String> createPoll({
    required String question,
    required List<PollOption> options,
    Duration duration = const Duration(hours: 24),
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Sign in to create a poll');
    final cleaned =
        options.where((option) => option.text.trim().isNotEmpty).toList();
    if (question.trim().isEmpty) {
      throw ArgumentError('Poll question is required');
    }
    if (cleaned.length < 2) {
      throw ArgumentError('A poll needs at least two options');
    }
    final now = DateTime.now();
    final doc = _polls.doc();
    await doc.set({
      'userId': user.uid,
      'username': user.displayName ?? '',
      'userAvatar': user.photoURL,
      'question': question.trim(),
      'options': [
        for (var i = 0; i < cleaned.length; i++)
          {
            'id': 'option_$i',
            'text': cleaned[i].text.trim(),
            'emoji': cleaned[i].emoji,
            'voteCount': 0,
          },
      ],
      'durationHours': duration.inHours,
      'durationMinutes': duration.inMinutes,
      'createdAt': FieldValue.serverTimestamp(),
      'endsAt': Timestamp.fromDate(now.add(duration)),
      'totalVotes': 0,
      'visibility': PollVisibility.public.name,
      'voters': <String, dynamic>{},
    });
    return doc.id;
  }

  /// Creates a poll and its social post in one atomic Firestore batch.
  /// The returned post can be shown immediately on the publish-success screen.
  Future<({String pollId, PostModel post})> createPollPost({
    required String question,
    required List<PollOption> options,
    required String username,
    required String displayName,
    String? userAvatar,
    Duration duration = const Duration(hours: 24),
    PollVisibility visibility = PollVisibility.public,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Sign in to create a poll');
    final cleaned =
        options.where((option) => option.text.trim().isNotEmpty).toList();
    if (question.trim().isEmpty) {
      throw ArgumentError('Poll question is required');
    }
    if (cleaned.length < 2 || cleaned.length > 4) {
      throw ArgumentError('A poll needs between two and four options');
    }

    final now = DateTime.now();
    final pollDoc = _polls.doc();
    final postDoc = _firestore.collection(AppConstants.postsCollection).doc();
    final post = PostModel(
      id: postDoc.id,
      authorUid: user.uid,
      authorUsername: username.trim().isEmpty ? 'user' : username.trim(),
      authorDisplayName:
          displayName.trim().isEmpty ? 'Postgram User' : displayName.trim(),
      authorPhotoUrl: userAvatar ?? user.photoURL,
      content: '',
      pollId: pollDoc.id,
      pollEndsAt: now.add(duration),
      createdAt: now,
    );
    final batch = _firestore.batch();
    batch.set(pollDoc, {
      'postId': postDoc.id,
      'userId': user.uid,
      'username': post.authorUsername,
      'userAvatar': post.authorPhotoUrl,
      'question': question.trim(),
      'options': [
        for (var i = 0; i < cleaned.length; i++)
          {
            'id': 'option_$i',
            'text': cleaned[i].text.trim(),
            'emoji': cleaned[i].emoji,
            'voteCount': 0,
          },
      ],
      'durationHours': duration.inHours,
      'durationMinutes': duration.inMinutes,
      'createdAt': FieldValue.serverTimestamp(),
      'endsAt': Timestamp.fromDate(now.add(duration)),
      'totalVotes': 0,
      'visibility': visibility.name,
      'voters': <String, dynamic>{},
    });
    batch.set(postDoc, post.toMap());
    batch.set(
      _firestore.collection(AppConstants.usersCollection).doc(user.uid),
      {'postsCount': FieldValue.increment(1)},
      SetOptions(merge: true),
    );
    await batch.commit();
    // Fire-and-forget fan-out so the author's followers get a "shared a new
    // poll" notification, matching the plain post publish path.
    unawaited(_notifyFollowersNewPoll(post));
    return (pollId: pollDoc.id, post: post);
  }

  /// Notifies the author's followers about a newly published poll post.
  /// Batched fan-out, capped at 200 followers, best-effort.
  Future<void> _notifyFollowersNewPoll(PostModel post) async {
    try {
      final followers = await _firestore
          .collection(AppConstants.usersCollection)
          .doc(post.authorUid)
          .collection('followers')
          .limit(200)
          .get();
      await NotificationRepository(_firestore).createNotifications(
        followers.docs
            .map((doc) => doc.id)
            .where((uid) => uid.isNotEmpty && uid != post.authorUid)
            .map(
              (uid) => NotificationModel(
                id: '',
                targetUid: uid,
                actorUid: post.authorUid,
                actorUsername: post.authorUsername,
                actorDisplayName: post.authorDisplayName,
                actorPhotoUrl: post.authorPhotoUrl,
                type: NotificationType.system,
                postId: post.id,
                targetPath: '/post/${post.id}',
                previewText: 'shared a new poll',
                createdAt: DateTime.now(),
              ),
            ),
      );
    } catch (_) {
      // Notification fan-out is best-effort.
    }
  }

  Future<void> vote({
    required String pollId,
    required String optionId,
  }) async {
    final uid = _uid;
    if (uid.isEmpty) throw StateError('Sign in to vote');
    final doc = _polls.doc(pollId);
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(doc);
      if (!snapshot.exists) throw StateError('Poll not found');
      final data = snapshot.data() ?? <String, dynamic>{};
      final endsAt = data['endsAt'];
      if (endsAt is Timestamp && endsAt.toDate().isBefore(DateTime.now())) {
        throw StateError('This poll has ended');
      }
      final rawOptions = (data['options'] as List?) ?? [];
      if (!rawOptions.any((raw) => (raw as Map)['id'] == optionId)) {
        throw ArgumentError('Invalid poll option');
      }
      final voters = Map<String, dynamic>.from(
          (data['voters'] as Map?) ?? <String, dynamic>{});
      final previous = voters[uid];
      if (previous == optionId) return;
      var total = (data['totalVotes'] as int?) ?? 0;
      final updated = <Map<String, dynamic>>[];
      for (final raw in rawOptions) {
        final option = Map<String, dynamic>.from(raw as Map);
        var count = (option['voteCount'] as int?) ?? 0;
        if (option['id'] == optionId) {
          count += 1;
          total += 1;
        }
        if (previous != null && option['id'] == previous && count > 0) {
          count -= 1;
          total -= 1;
        }
        option['voteCount'] = count;
        updated.add(option);
      }
      voters[uid] = optionId;
      transaction.update(doc, {
        'options': updated,
        'voters': voters,
        'totalVotes': total < 0 ? 0 : total,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Stream<List<PollModel>> watchRecentPolls({int limit = 30}) => _polls
      .orderBy('createdAt', descending: true)
      .limit(limit)
      .snapshots()
      .map((snapshot) =>
          snapshot.docs.map((doc) => _toModel(doc.id, doc.data())).toList());

  Stream<PollModel> watchPoll(String pollId) => _polls
      .doc(pollId)
      .snapshots()
      .map((snapshot) => _toModel(snapshot.id, snapshot.data() ?? {}));

  Future<List<PollModel>> getUserPolls(String uid) async {
    final snapshot =
        await _polls.where('userId', isEqualTo: uid).limit(50).get();
    final polls =
        snapshot.docs.map((doc) => _toModel(doc.id, doc.data())).toList();
    polls.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return polls;
  }

  Future<void> closePoll(String pollId) => _polls.doc(pollId).update({
        'endsAt': Timestamp.fromDate(DateTime.now()),
        'updatedAt': FieldValue.serverTimestamp(),
      });

  Future<void> deletePoll(String pollId) async {
    final uid = _uid;
    if (uid.isEmpty) throw StateError('Sign in to delete a poll');
    final pollRef = _polls.doc(pollId);
    final snap = await pollRef.get();
    if (!snap.exists) return;
    final data = snap.data() ?? const <String, dynamic>{};
    if ((data['userId'] ?? '').toString() != uid) {
      throw StateError('You can only delete your own poll');
    }
    final postId = (data['postId'] ?? '').toString().trim();
    final totalVotes = (data['totalVotes'] as num?)?.toInt() ?? 0;
    final batch = _firestore.batch();
    // Archive the poll's votes (and its backing post's counters) to the
    // lifetime ledger so the stats survive deletion in Creator Studio.
    final ledgerRef = CreatorStatsLedger.ref(_firestore, uid);
    batch.set(
      ledgerRef,
      CreatorStatsLedger.pollIncrements(totalVotes),
      SetOptions(merge: true),
    );
    batch.delete(pollRef);
    if (postId.isNotEmpty) {
      final postSnap = await _firestore
          .collection(AppConstants.postsCollection)
          .doc(postId)
          .get();
      if (postSnap.exists) {
        batch.set(
          ledgerRef,
          CreatorStatsLedger.postIncrements(postSnap.data() ?? const {}),
          SetOptions(merge: true),
        );
      }
      batch.delete(_firestore.collection(AppConstants.postsCollection).doc(postId));
      batch.set(
        _firestore.collection(AppConstants.usersCollection).doc(uid),
        {'postsCount': FieldValue.increment(-1)},
        SetOptions(merge: true),
      );
    }
    await batch.commit();
  }

  PollModel _toModel(String id, Map<String, dynamic> data) {
    final createdAtRaw = data['createdAt'];
    final endsAtRaw = data['endsAt'];
    final createdAt =
        createdAtRaw is Timestamp ? createdAtRaw.toDate() : DateTime.now();
    final endsAt = endsAtRaw is Timestamp
        ? endsAtRaw.toDate()
        : createdAt.add(const Duration(hours: 24));
    final voters = (data['voters'] as Map?) ?? {};
    final myVote = voters[_uid];
    return PollModel(
      id: id,
      userId: (data['userId'] ?? '').toString(),
      username: (data['username'] ?? '').toString(),
      userAvatar: data['userAvatar'] as String?,
      question: (data['question'] ?? '').toString(),
      options: [
        for (final raw in (data['options'] as List?) ?? [])
          PollOption(
            id: (raw as Map)['id']?.toString() ?? '',
            text: (raw['text'] ?? '').toString(),
            emoji: raw['emoji'] as String?,
            voteCount: (raw['voteCount'] as int?) ?? 0,
            isSelected: raw['id'] == myVote,
          ),
      ],
      duration: (data['durationMinutes'] as int?) != null
          ? Duration(minutes: data['durationMinutes'] as int)
          : Duration(hours: (data['durationHours'] as int?) ?? 24),
      createdAt: createdAt,
      endsAt: endsAt,
      totalVotes: (data['totalVotes'] as int?) ?? 0,
      visibility: PollVisibility.values.firstWhere(
        (value) => value.name == data['visibility'],
        orElse: () => PollVisibility.public,
      ),
    );
  }
}

final pollRepositoryProvider =
    Provider<PollRepository>((ref) => PollRepository());

final pollStreamProvider = StreamProvider.family<PollModel, String>(
  (ref, pollId) => ref.watch(pollRepositoryProvider).watchPoll(pollId),
);
