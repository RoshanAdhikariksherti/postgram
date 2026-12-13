import 'package:cloud_firestore/cloud_firestore.dart';

/// An Instagram-style 24-hour status note attached to a user's avatar in
/// Messages. Each user has at most one active note stored at `notes/{uid}`.
class NoteModel {
  const NoteModel({
    required this.uid,
    required this.username,
    required this.displayName,
    this.photoUrl,
    required this.text,
    this.emoji,
    this.audience = 'followers',
    required this.createdAt,
    required this.expiresAt,
  });

  static const int maxLength = 60;
  static const Duration noteDuration = Duration(hours: 24);

  final String uid;
  final String username;
  final String displayName;
  final String? photoUrl;
  final String text;
  final String? emoji;
  final String audience;
  final DateTime createdAt;
  final DateTime expiresAt;

  bool get isExpired => DateTime.now().isAfter(expiresAt);

  Duration get remainingTime {
    final diff = expiresAt.difference(DateTime.now());
    return diff.isNegative ? Duration.zero : diff;
  }

  String get displayText {
    final trimmedEmoji = emoji?.trim() ?? '';
    if (trimmedEmoji.isEmpty) return text;
    return '$trimmedEmoji $text';
  }

  factory NoteModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    return NoteModel.fromMap(data, fallbackUid: doc.id);
  }

  factory NoteModel.fromMap(
    Map<String, dynamic> map, {
    String fallbackUid = '',
  }) {
    DateTime parseTime(dynamic value, DateTime fallback) {
      if (value is Timestamp) return value.toDate();
      if (value is DateTime) return value;
      if (value is String) return DateTime.tryParse(value) ?? fallback;
      return fallback;
    }

    final now = DateTime.now();
    final createdAt = parseTime(map['createdAt'], now);
    final expiresAt = parseTime(
      map['expiresAt'],
      createdAt.add(noteDuration),
    );

    return NoteModel(
      uid: (map['uid'] ?? fallbackUid).toString(),
      username: (map['username'] ?? '').toString(),
      displayName: (map['displayName'] ?? '').toString(),
      photoUrl: map['photoUrl']?.toString(),
      text: (map['text'] ?? '').toString(),
      emoji: map['emoji']?.toString(),
      audience: (map['audience'] ?? 'followers').toString(),
      createdAt: createdAt,
      expiresAt: expiresAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'username': username,
      'displayName': displayName,
      if (photoUrl != null && photoUrl!.isNotEmpty) 'photoUrl': photoUrl,
      'text': text,
      if (emoji != null && emoji!.isNotEmpty) 'emoji': emoji,
      'audience': audience,
      'createdAt': Timestamp.fromDate(createdAt),
      'expiresAt': Timestamp.fromDate(expiresAt),
    };
  }
}
