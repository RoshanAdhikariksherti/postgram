import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/config/app_constants.dart';
import 'package:postgram/features/calls/models/call_model.dart';
import 'package:postgram/features/calls/repositories/call_settings_repository.dart';
import 'package:postgram/features/notifications/repositories/notification_repository.dart';
import 'package:postgram/features/call_history/models/call_history_model.dart'
    as legacy;
import 'package:postgram/shared/models/notification_model.dart';

final callRepositoryProvider = Provider<CallRepository>((ref) {
  return CallRepository(FirebaseFirestore.instance, FirebaseAuth.instance);
});

/// Firestore-backed call history and call-session records.
class CallRepository {
  CallRepository(this._firestore, this._auth);

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  String get _uid => _auth.currentUser?.uid ?? '';

  CollectionReference<Map<String, dynamic>> get _calls =>
      _firestore.collection(AppConstants.callsCollection);

  /// Live call history for the signed-in user.
  Stream<List<CallModel>> streamCallHistory({int limit = 50, String? userId}) {
    final uid = userId ?? _uid;
    if (uid.isEmpty) return Stream.value([]);
    final currentCallStream = _calls
        .where('participantUids', arrayContains: uid)
        .orderBy('startedAt', descending: true)
        .limit(limit)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => CallModel.fromMap(doc.data(), doc.id))
              .toList(),
        );
    final legacyCallStream = _firestore
        .collection('users')
        .doc(uid)
        .collection('call_history')
        .orderBy('startedAt', descending: true)
        .limit(limit)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => _fromLegacyCall(doc.id, doc.data(), uid))
              .toList(),
        );

    return _combineCallStreams(currentCallStream, legacyCallStream, limit);
  }

  CallModel _fromLegacyCall(
    String docId,
    Map<String, dynamic> data,
    String currentUid,
  ) {
    final callerUid = data['callerId']?.toString() ?? '';
    final calleeUid = data['receiverId']?.toString() ?? '';
    final rawType = data['callType']?.toString().toLowerCase() ?? 'voice';
    final isGroupCall =
        data['isGroupCall'] == true || rawType.startsWith('group');
    final rawStatus = data['status']?.toString().toLowerCase() ?? '';
    final status = switch (rawStatus) {
      'missed' => CallStatus.missed,
      'declined' => CallStatus.declined,
      'started' || 'ongoing' => CallStatus.ongoing,
      _ => CallStatus.completed,
    };
    final rawDirection = data['direction']?.toString().toLowerCase();
    final direction =
        rawDirection == legacy.CallDirection.incoming.name ||
            (rawDirection != legacy.CallDirection.outgoing.name &&
                calleeUid == currentUid)
        ? CallDirection.incoming
        : CallDirection.outgoing;
    final rawStartedAt = data['startedAt'];
    final startedAt = rawStartedAt is Timestamp
        ? rawStartedAt.toDate()
        : rawStartedAt is String
        ? DateTime.tryParse(rawStartedAt) ?? DateTime.now()
        : DateTime.now();
    final participantUids = <String>{
      ...List<String>.from(data['participants'] ?? const <String>[]),
      if (callerUid.isNotEmpty) callerUid,
      if (calleeUid.isNotEmpty) calleeUid,
    }.toList();
    final callerName = data['callerName']?.toString().trim();
    final calleeName = data['receiverName']?.toString().trim();

    return CallModel(
      // Use the underlying document ID so the merged live and legacy streams
      // collapse copies of the same call into one history row.
      id: docId,
      callerUid: callerUid,
      callerName: callerName?.isNotEmpty == true
          ? callerName!
          : callerUid.isNotEmpty
          ? 'User $callerUid'
          : 'Call participant',
      calleeUid: calleeUid,
      calleeName: calleeName?.isNotEmpty == true
          ? calleeName!
          : calleeUid.isNotEmpty
          ? 'User $calleeUid'
          : 'Call participant',
      participantUids: participantUids,
      type: rawType.contains('video') ? CallType.video : CallType.voice,
      status: status,
      direction: direction,
      startedAt: startedAt,
      endedAt: data['endedAt'] is Timestamp
          ? (data['endedAt'] as Timestamp).toDate()
          : null,
      durationSeconds: (data['durationSeconds'] as num?)?.toInt() ?? 0,
      isGroupCall: isGroupCall,
      groupName: data['groupName']?.toString(),
      roomId: data['callSessionId']?.toString(),
    );
  }

  Stream<List<CallModel>> _combineCallStreams(
    Stream<List<CallModel>> currentCalls,
    Stream<List<CallModel>> legacyCalls,
    int limit,
  ) {
    late final StreamController<List<CallModel>> controller;
    StreamSubscription<List<CallModel>>? currentSubscription;
    StreamSubscription<List<CallModel>>? legacySubscription;
    var currentItems = <CallModel>[];
    var legacyItems = <CallModel>[];
    var currentReady = false;
    var legacyReady = false;
    Object? currentError;
    Object? legacyError;
    StackTrace? currentStackTrace;
    StackTrace? legacyStackTrace;

    void emit() {
      if (controller.isClosed || !currentReady || !legacyReady) return;
      final merged = <String, CallModel>{};
      for (final call in [...currentItems, ...legacyItems]) {
        final previous = merged[call.id];
        if (previous == null || call.startedAt.isAfter(previous.startedAt)) {
          merged[call.id] = call;
        }
      }
      final calls = merged.values.toList()
        ..sort((a, b) => b.startedAt.compareTo(a.startedAt));
      if (calls.isEmpty && (currentError != null || legacyError != null)) {
        controller.addError(
          currentError ?? legacyError!,
          currentStackTrace ?? legacyStackTrace,
        );
        return;
      }
      controller.add(calls.take(limit).toList());
    }

    controller = StreamController<List<CallModel>>(
      onListen: () {
        currentSubscription = currentCalls.listen(
          (items) {
            currentItems = items;
            currentReady = true;
            emit();
          },
          onError: (Object error, StackTrace stackTrace) {
            currentReady = true;
            currentError = error;
            currentStackTrace = stackTrace;
            emit();
          },
        );
        legacySubscription = legacyCalls.listen(
          (items) {
            legacyItems = items;
            legacyReady = true;
            emit();
          },
          onError: (Object error, StackTrace stackTrace) {
            legacyReady = true;
            legacyError = error;
            legacyStackTrace = stackTrace;
            emit();
          },
        );
      },
      onCancel: () async {
        await currentSubscription?.cancel();
        await legacySubscription?.cancel();
      },
    );
    return controller.stream;
  }

  /// Create a call record before connecting. Returns the call document id.
  Future<String> startCall({
    required String calleeUid,
    required String calleeName,
    String? calleePhoto,
    required CallType type,
    bool isGroupCall = false,
    List<CallParticipant> participants = const [],
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Sign in to start a call');
    if (calleeUid.isEmpty || calleeUid == user.uid) {
      throw StateError('Choose another account to call.');
    }
    final calleeProfile = await _firestore
        .collection(AppConstants.usersCollection)
        .doc(calleeUid)
        .get();
    if (!calleeProfile.exists) {
      throw StateError('This account is no longer available.');
    }
    await _assertCalleeAllowsCall(calleeUid, user.uid);
    final doc = _calls.doc();
    final participantList =
        <CallParticipant>[
              CallParticipant(uid: user.uid, name: user.displayName ?? 'You'),
              CallParticipant(
                uid: calleeUid,
                name: calleeName,
                photoUrl: calleePhoto,
              ),
              ...participants,
            ]
            .fold<Map<String, CallParticipant>>({}, (map, participant) {
              map.putIfAbsent(participant.uid, () => participant);
              return map;
            })
            .values
            .toList();
    try {
      await doc.set(
        CallModel(
          id: doc.id,
          callerUid: user.uid,
          callerName: user.displayName ?? 'You',
          callerPhoto: user.photoURL,
          calleeUid: calleeUid,
          calleeName: calleeName,
          calleePhoto: calleePhoto,
          participantUids: participantList.map((p) => p.uid).toSet().toList(),
          participants: participantList,
          type: type,
          status: CallStatus.ongoing,
          direction: CallDirection.outgoing,
          startedAt: DateTime.now(),
          isGroupCall: isGroupCall,
        ).toMap(),
      );
    } on FirebaseException catch (error) {
      if (error.code == 'permission-denied') {
        throw StateError(
          'Could not start the call. The recipient may restrict incoming calls, '
          'or Firestore call rules may need updating.',
        );
      }
      rethrow;
    }
    return doc.id;
  }

  Future<void> _assertCalleeAllowsCall(
    String calleeUid,
    String callerUid,
  ) async {
    DocumentSnapshot<Map<String, dynamic>> policy;
    try {
      policy = await _firestore
          .collection('users')
          .doc(calleeUid)
          .collection('call_privacy')
          .doc('policy')
          .get();
    } catch (_) {
      // If policy cannot be read, do not block calls by default.
      return;
    }
    if (!policy.exists) return;
    final mode = CallSettingsRepository.normalizeWhoCanCallMe(
      policy.data()?['whoCanCallMe'],
    );
    if (mode == 'everyone') return;

    final callee = _firestore.collection('users').doc(calleeUid);
    final callerFollowsCallee = await callee
        .collection('followers')
        .doc(callerUid)
        .get()
        .then((doc) => doc.exists)
        .catchError((_) => false);
    if (mode == 'followers' && callerFollowsCallee) return;

    final calleeFollowsCaller = await callee
        .collection('following')
        .doc(callerUid)
        .get()
        .then((doc) => doc.exists)
        .catchError((_) => false);
    if ((mode == 'following' && calleeFollowsCaller) ||
        (mode == 'mutuals' && callerFollowsCallee && calleeFollowsCaller)) {
      return;
    }
    throw StateError('This person does not accept calls from your account.');
  }

  Future<String> startGroupCall({
    required String roomId,
    required String groupName,
    required CallType type,
    required List<CallParticipant> participants,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Sign in to start a group call');
    final memberMap = <String, CallParticipant>{
      for (final participant in participants) participant.uid: participant,
    };
    memberMap.putIfAbsent(
      user.uid,
      () => CallParticipant(uid: user.uid, name: user.displayName ?? 'You'),
    );
    final memberList = memberMap.values.toList();
    if (memberList.length < 2) {
      throw StateError('A group call requires at least two group members.');
    }
    if (memberList.length > 8) {
      throw StateError(
        'This version supports up to 8 group-call participants.',
      );
    }
    if (!memberMap.containsKey(user.uid)) {
      throw StateError('Join the group before starting its call.');
    }
    for (final participant in memberList.where(
      (member) => member.uid != user.uid,
    )) {
      final policy = await _firestore
          .collection('users')
          .doc(participant.uid)
          .collection('call_privacy')
          .doc('policy')
          .get();
      if (policy.data()?['allowGroupCalls'] == false) {
        throw StateError('${participant.name} does not allow group calls.');
      }
    }
    final peer = memberList.firstWhere(
      (participant) => participant.uid != user.uid,
    );
    final doc = _calls.doc();
    await doc.set(
      CallModel(
        id: doc.id,
        callerUid: user.uid,
        callerName: user.displayName ?? 'You',
        callerPhoto: user.photoURL,
        calleeUid: peer.uid,
        calleeName: groupName,
        participantUids: memberList
            .map((participant) => participant.uid)
            .toList(),
        participants: memberList,
        type: type,
        status: CallStatus.ongoing,
        direction: CallDirection.outgoing,
        startedAt: DateTime.now(),
        isGroupCall: true,
        groupName: groupName,
        roomId: roomId,
      ).toMap(),
    );
    return doc.id;
  }

  /// End a call and persist the final duration/status.
  Future<void> endCall(String callId, {required int durationSeconds}) async {
    await _calls.doc(callId).update({
      'status': CallStatus.completed.name,
      'endedAt': Timestamp.fromDate(DateTime.now()),
      'durationSeconds': durationSeconds,
    });
  }

  Future<void> markMissed(String callId) async {
    await _calls.doc(callId).update({
      'status': CallStatus.missed.name,
      'endedAt': Timestamp.fromDate(DateTime.now()),
    });
    await _notifyMissedCall(callId);
  }

  /// Creates an in-app notification for the callee when a call goes unanswered.
  Future<void> _notifyMissedCall(String callId) async {
    try {
      final doc = await _calls.doc(callId).get();
      if (!doc.exists) return;
      final data = doc.data()!;
      final callerUid = (data['callerUid'] as String?) ?? '';
      final calleeUid = (data['calleeUid'] as String?) ?? '';
      if (callerUid.isEmpty || calleeUid.isEmpty || callerUid == calleeUid) {
        return;
      }
      final callerDoc = await _firestore
          .collection(AppConstants.usersCollection)
          .doc(callerUid)
          .get();
      final callerData = callerDoc.data() ?? <String, dynamic>{};
      await NotificationRepository(_firestore).createNotification(
        NotificationModel(
          id: '',
          targetUid: calleeUid,
          actorUid: callerUid,
          actorUsername: (callerData['username'] as String?) ?? '',
          actorDisplayName:
              (data['callerName'] as String?) ??
              (callerData['displayName'] as String?) ??
              'Someone',
          actorPhotoUrl:
              (data['callerPhoto'] as String?) ??
              callerData['photoUrl'] as String?,
          type: NotificationType.call,
          postId: callId,
          targetPath: '/calls/history',
          previewText: 'missed your call',
          createdAt: DateTime.now(),
        ),
      );
    } catch (_) {
      // Notification is best-effort; the missed-call record is already saved.
    }
  }

  Future<void> markDeclined(String callId) async {
    await _calls.doc(callId).update({
      'status': CallStatus.declined.name,
      'endedAt': Timestamp.fromDate(DateTime.now()),
    });
  }

  Future<void> deleteCall(String callId) async {
    await _calls.doc(callId).delete();
  }
}
