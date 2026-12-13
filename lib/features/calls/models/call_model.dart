import 'package:cloud_firestore/cloud_firestore.dart';

enum CallType { voice, video }

enum CallStatus {
  missed,
  incoming,
  outgoing,
  completed,
  declined,
  ongoing,
}

enum CallDirection { incoming, outgoing }

/// A call record stored in the `calls` collection.
class CallModel {
  final String id;
  final String callerUid;
  final String callerName;
  final String? callerPhoto;
  final String calleeUid;
  final String calleeName;
  final String? calleePhoto;
  final List<String> participantUids;
  final List<CallParticipant> participants;
  final CallType type;
  final CallStatus status;
  final CallDirection direction;
  final DateTime startedAt;
  final DateTime? endedAt;
  final int durationSeconds;
  final bool isGroupCall;
  final String? groupName;
  final String? roomId;

  const CallModel({
    required this.id,
    required this.callerUid,
    required this.callerName,
    this.callerPhoto,
    this.calleeUid = '',
    this.calleeName = '',
    this.calleePhoto,
    this.participantUids = const [],
    this.participants = const [],
    required this.type,
    required this.status,
    required this.direction,
    required this.startedAt,
    this.endedAt,
    this.durationSeconds = 0,
    this.isGroupCall = false,
    this.groupName,
    this.roomId,
  });

  String get durationLabel {
    final total = durationSeconds;
    if (total <= 0) return '0:00';
    final m = total ~/ 60;
    final s = total % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  String peerUidFor(String uid) => uid == callerUid ? calleeUid : callerUid;

  String peerNameFor(String uid) {
    if (isGroupCall && (groupName?.isNotEmpty ?? false)) return groupName!;
    return uid == callerUid
        ? (calleeName.isEmpty ? 'Call participant' : calleeName)
        : callerName;
  }

  String? peerPhotoFor(String uid) =>
      uid == callerUid ? calleePhoto : callerPhoto;

  CallDirection directionFor(String uid) =>
      uid == callerUid ? CallDirection.outgoing : CallDirection.incoming;

  factory CallModel.fromMap(Map<String, dynamic> map, String docId) {
    return CallModel(
      id: docId,
      callerUid: map['callerUid'] ?? '',
      callerName: map['callerName'] ?? '',
      callerPhoto: map['callerPhoto'],
      calleeUid: map['calleeUid'] ?? '',
      calleeName: map['calleeName'] ?? '',
      calleePhoto: map['calleePhoto'],
      participantUids: List<String>.from(map['participantUids'] ?? []),
      participants: (map['participants'] as List<dynamic>? ?? [])
          .map((e) => CallParticipant.fromMap(Map<String, dynamic>.from(e)))
          .toList(),
      type: map['type'] == 'video' ? CallType.video : CallType.voice,
      status: CallStatus.values.firstWhere(
        (s) => s.name == map['status'],
        orElse: () => CallStatus.completed,
      ),
      direction: map['direction'] == 'outgoing'
          ? CallDirection.outgoing
          : CallDirection.incoming,
      startedAt: _readDate(map['startedAt']) ?? DateTime.now(),
      endedAt: _readDate(map['endedAt']),
      durationSeconds: (map['durationSeconds'] as num?)?.toInt() ?? 0,
      isGroupCall: map['isGroupCall'] == true,
      groupName: map['groupName'] as String?,
      roomId: map['roomId'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'callerUid': callerUid,
      'callerName': callerName,
      'callerPhoto': callerPhoto,
      'calleeUid': calleeUid,
      'calleeName': calleeName,
      'calleePhoto': calleePhoto,
      'participantUids': participantUids,
      'participants': participants.map((p) => p.toMap()).toList(),
      'type': type.name,
      'status': status.name,
      'direction': direction.name,
      'startedAt': Timestamp.fromDate(startedAt),
      'endedAt': endedAt == null ? null : Timestamp.fromDate(endedAt!),
      'durationSeconds': durationSeconds,
      'isGroupCall': isGroupCall,
      'groupName': groupName,
      'roomId': roomId,
    };
  }

  static DateTime? _readDate(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is String) return DateTime.tryParse(value);
    return null;
  }
}

class CallParticipant {
  final String uid;
  final String name;
  final String? photoUrl;
  final bool muted;
  final bool cameraOn;

  const CallParticipant({
    required this.uid,
    required this.name,
    this.photoUrl,
    this.muted = false,
    this.cameraOn = true,
  });

  factory CallParticipant.fromMap(Map<String, dynamic> map) {
    return CallParticipant(
      uid: map['uid'] ?? '',
      name: map['name'] ?? '',
      photoUrl: map['photoUrl'],
      muted: map['muted'] == true,
      cameraOn: map['cameraOn'] != false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'name': name,
      'photoUrl': photoUrl,
      'muted': muted,
      'cameraOn': cameraOn,
    };
  }
}
