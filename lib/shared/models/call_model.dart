enum CallType { audio, video }

enum CallStatus {
  idle,
  outgoing,
  incoming,
  ringing,
  connecting,
  connected,
  ended,
  rejected,
  missed,
  failed,
}

class CallModel {
  final String id;
  final String callerUid;
  final String callerName;
  final String? callerPhotoUrl;
  final String receiverUid;
  final String receiverName;
  final String? receiverPhotoUrl;
  final CallType callType;
  final CallStatus status;
  final bool isGroupCall;
  final String? roomId;
  final List<String> participantUids;
  final DateTime createdAt;
  final DateTime? connectedAt;
  final DateTime? endedAt;

  CallModel({
    required this.id,
    required this.callerUid,
    required this.callerName,
    this.callerPhotoUrl,
    required this.receiverUid,
    required this.receiverName,
    this.receiverPhotoUrl,
    required this.callType,
    required this.status,
    this.isGroupCall = false,
    this.roomId,
    this.participantUids = const [],
    required this.createdAt,
    this.connectedAt,
    this.endedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'callerUid': callerUid,
      'callerName': callerName,
      'callerPhotoUrl': callerPhotoUrl,
      'receiverUid': receiverUid,
      'receiverName': receiverName,
      'receiverPhotoUrl': receiverPhotoUrl,
      'callType': callType.name,
      'status': status.name,
      'isGroupCall': isGroupCall,
      'roomId': roomId,
      'participantUids': participantUids,
      'createdAt': createdAt.toIso8601String(),
      'connectedAt': connectedAt?.toIso8601String(),
      'endedAt': endedAt?.toIso8601String(),
    };
  }

  factory CallModel.fromMap(Map<String, dynamic> map, String docId) {
    return CallModel(
      id: docId,
      callerUid: map['callerUid'] ?? '',
      callerName: map['callerName'] ?? '',
      callerPhotoUrl: map['callerPhotoUrl'],
      receiverUid: map['receiverUid'] ?? '',
      receiverName: map['receiverName'] ?? '',
      receiverPhotoUrl: map['receiverPhotoUrl'],
      callType: map['callType'] == 'video' ? CallType.video : CallType.audio,
      status: CallStatus.values.firstWhere(
        (e) => e.name == map['status'],
        orElse: () => CallStatus.idle,
      ),
      isGroupCall: map['isGroupCall'] ?? false,
      roomId: map['roomId'],
      participantUids: List<String>.from(map['participantUids'] ?? []),
      createdAt: map['createdAt'] != null
          ? DateTime.tryParse(map['createdAt']) ?? DateTime.now()
          : DateTime.now(),
      connectedAt: map['connectedAt'] != null
          ? DateTime.tryParse(map['connectedAt'])
          : null,
      endedAt:
          map['endedAt'] != null ? DateTime.tryParse(map['endedAt']) : null,
    );
  }
}
