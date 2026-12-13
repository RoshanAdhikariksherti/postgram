import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:postgram/core/services/storage/cloudinary_admin_client.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/services/storage/media_storage_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/config/app_constants.dart';
import 'package:postgram/shared/models/message_model.dart';

final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  return ChatRepository(FirebaseFirestore.instance);
});

typedef ChatUserLookup = User? Function();

class ChatMediaAttachment {
  final Uint8List bytes;
  final String fileName;
  final String contentType;
  final bool alreadyCompressed;

  const ChatMediaAttachment({
    required this.bytes,
    required this.fileName,
    required this.contentType,
    this.alreadyCompressed = false,
  });
}

abstract interface class ChatMediaUploader {
  Future<String> upload({
    required String conversationId,
    required ChatMediaAttachment attachment,
  });
}

abstract interface class ChatMessageStore {
  Future<void> writeMessageAndConversation({
    required String conversationId,
    required Map<String, dynamic> conversationData,
    required Map<String, dynamic> messageData,
    Map<String, dynamic>? voiceNoteData,
  });
}

class MediaChatMediaUploader implements ChatMediaUploader {
  @override
  Future<String> upload({
    required String conversationId,
    required ChatMediaAttachment attachment,
  }) async {
    final fileName = attachment.fileName.split(RegExp(r'[/\\]')).last;
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null || userId.isEmpty) {
      throw StateError('Sign in to upload a chat attachment.');
    }
    final storage = MediaStorageService();
    final folder = 'chats/$conversationId/$userId';
    final uniqueName = '${DateTime.now().millisecondsSinceEpoch}_$fileName';
    final ct = attachment.contentType.toLowerCase();
    if (ct.startsWith('video/')) {
      final res = await storage.uploadVideoBytes(
        attachment.bytes,
        folder: folder,
        fileName: uniqueName,
        contentType: attachment.contentType,
        alreadyCompressed: attachment.alreadyCompressed,
        maxBytes: MediaSizeLimits.chatMaxVideoBytes,
      );
      return res.url;
    }
    if (ct.startsWith('audio/')) {
      final res = await storage.uploadAudioBytes(
        attachment.bytes,
        folder: folder,
        fileName: uniqueName,
        contentType: attachment.contentType,
      );
      return res.url;
    }
    if (ct.startsWith('image/')) {
      final res = await storage.uploadImageBytes(
        attachment.bytes,
        folder: folder,
        fileName: uniqueName,
        contentType: attachment.contentType,
        alreadyCompressed: attachment.alreadyCompressed,
        maxBytes: MediaSizeLimits.chatMaxImageBytes,
      );
      return res.url;
    }
    final res = await storage.uploadDocumentBytes(
      attachment.bytes,
      folder: folder,
      fileName: uniqueName,
      contentType: attachment.contentType,
      alreadyCompressed: attachment.alreadyCompressed,
      maxBytes: MediaSizeLimits.chatMaxDocumentBytes,
    );
    return res.url;
  }
}

class FirestoreChatMessageStore implements ChatMessageStore {
  final FirebaseFirestore _firestore;

  FirestoreChatMessageStore(this._firestore);

  @override
  Future<void> writeMessageAndConversation({
    required String conversationId,
    required Map<String, dynamic> conversationData,
    required Map<String, dynamic> messageData,
    Map<String, dynamic>? voiceNoteData,
  }) async {
    final conversationRef = _firestore
        .collection(AppConstants.conversationsCollection)
        .doc(conversationId);
    final messageId = messageData['id'] as String?;
    final messageRef = conversationRef
        .collection(AppConstants.messagesCollection)
        .doc(messageId?.isNotEmpty == true ? messageId : null);
    final batch = _firestore.batch();

    // The rules for messages require the parent conversation to exist. Queue
    // the parent first and commit both documents atomically so a failed first
    // message cannot leave a message without its conversation (or vice versa).
    batch.set(conversationRef, conversationData, SetOptions(merge: true));
    batch.set(messageRef, {...messageData, 'id': messageRef.id});
    if (voiceNoteData != null) {
      final voiceNoteId = voiceNoteData['id'] as String?;
      if (voiceNoteId == null || voiceNoteId.isEmpty) {
        throw ArgumentError('A voice note requires an id.');
      }
      batch.set(
        _firestore.collection('voice_notes').doc(voiceNoteId),
        voiceNoteData,
      );
    }

    await batch.commit();
  }
}

class ChatRepository {
  final FirebaseFirestore _firestore;
  final ChatUserLookup _currentUserLookup;
  final ChatMessageStore _messageStore;
  final ChatMediaUploader _mediaUploader;

  ChatRepository(
    FirebaseFirestore firestore, {
    ChatUserLookup? currentUserLookup,
    ChatMessageStore? messageStore,
    ChatMediaUploader? mediaUploader,
  }) : _firestore = firestore,
       _currentUserLookup =
           currentUserLookup ?? (() => FirebaseAuth.instance.currentUser),
       _messageStore = messageStore ?? FirestoreChatMessageStore(firestore),
       _mediaUploader = mediaUploader ?? MediaChatMediaUploader();

  String getConversationId(String uid1, String uid2) {
    if (uid1.isEmpty || uid2.isEmpty || uid1 == uid2) {
      throw ArgumentError('A direct conversation requires two different UIDs.');
    }
    return uid1.compareTo(uid2) < 0 ? '${uid1}_$uid2' : '${uid2}_$uid1';
  }

  List<String> _sortedParticipants(String firstUid, String secondUid) =>
      firstUid.compareTo(secondUid) < 0
      ? [firstUid, secondUid]
      : [secondUid, firstUid];

  User _requireCurrentUser() {
    final user = _currentUserLookup();
    if (user == null || user.uid.isEmpty) {
      throw StateError('You must be signed in to send messages.');
    }
    return user;
  }

  Future<String> getOtherParticipantUid(String conversationId) async {
    final currentUser = _requireCurrentUser();
    final snapshot = await _firestore
        .collection(AppConstants.conversationsCollection)
        .doc(conversationId)
        .get();
    final participants = List<String>.from(
      snapshot.data()?['participants'] ?? [],
    );
    final otherParticipants = participants
        .where((uid) => uid != currentUser.uid)
        .toList();
    if (!participants.contains(currentUser.uid) ||
        otherParticipants.length != 1) {
      throw StateError(
        'This conversation does not have one other participant.',
      );
    }
    return otherParticipants.single;
  }

  Future<void> sendMessage({
    required String conversationId,
    required String recipientUid,
    required MessageModel message,
    ChatMediaAttachment? media,
    DateTime? expiresAt,
    int? voiceNoteDurationSeconds,
  }) async {
    final currentUser = _requireCurrentUser();
    final senderUid = currentUser.uid;
    if (recipientUid.isEmpty || recipientUid == senderUid) {
      throw ArgumentError('A message requires a different recipient.');
    }
    final expectedConversationId = getConversationId(senderUid, recipientUid);
    if (conversationId != expectedConversationId) {
      throw ArgumentError('Conversation does not match its participants.');
    }
    if (message.conversationId != conversationId) {
      throw ArgumentError('Message belongs to a different conversation.');
    }
    if (message.type == MessageType.text && message.content.trim().isEmpty) {
      throw ArgumentError('A text message cannot be empty.');
    }
    if ({
          MessageType.image,
          MessageType.video,
          MessageType.audio,
          MessageType.document,
        }.contains(message.type) &&
        media == null) {
      throw ArgumentError('This message type requires a media attachment.');
    }
    if (media != null && media.bytes.isEmpty) {
      throw ArgumentError('A media attachment cannot be empty.');
    }

    // For an attachment sent as a chat's first message, establish the direct
    // conversation before uploading; text-only first messages remain one atomic
    // Firestore batch.
    if (media != null) {
      await ensureDirectConversation(
        firstUid: senderUid,
        secondUid: recipientUid,
      );
    }

    final mediaUrl = media == null
        ? null
        : await _mediaUploader.upload(
            conversationId: conversationId,
            attachment: media,
          );
    final emailPrefix = currentUser.email?.split('@').first.trim();
    final senderUsername = (emailPrefix?.isNotEmpty ?? false)
        ? emailPrefix!
        : senderUid;
    final displayName = currentUser.displayName?.trim();
    final senderDisplayName = (displayName?.isNotEmpty ?? false)
        ? displayName!
        : (emailPrefix?.isNotEmpty ?? false)
        ? emailPrefix!
        : 'User';
    final now = DateTime.now();
    final messageRef = _firestore
        .collection(AppConstants.conversationsCollection)
        .doc(conversationId)
        .collection(AppConstants.messagesCollection)
        .doc();
    final effectiveExpiry = message.type == MessageType.audio
        ? (expiresAt ?? now.add(const Duration(hours: 24)))
        : expiresAt;
    final isVoiceNote = message.type == MessageType.audio;
    final voiceNoteData = isVoiceNote && mediaUrl != null
        ? <String, dynamic>{
            'id': messageRef.id,
            'messageId': messageRef.id,
            'conversationId': conversationId,
            'senderId': senderUid,
            'senderName': senderDisplayName,
            'senderPhotoUrl': currentUser.photoURL,
            'audioUrl': mediaUrl,
            'duration': voiceNoteDurationSeconds ?? 0,
            'durationMs': (voiceNoteDurationSeconds ?? 0) * 1000,
            'size': media!.bytes.length,
            'sentAt': Timestamp.fromDate(now),
            'isPlayed': false,
            'expiresAt': Timestamp.fromDate(effectiveExpiry!),
          }
        : null;
    final messageData = message.toMap()
      ..['id'] = messageRef.id
      ..['senderUid'] = senderUid
      ..['senderUsername'] = senderUsername
      ..['senderDisplayName'] = senderDisplayName
      ..['senderPhotoUrl'] = currentUser.photoURL
      ..['mediaUrl'] = mediaUrl
      ..['fileName'] = media?.fileName ?? message.fileName
      ..['fileSize'] = media?.bytes.length ?? message.fileSize
      ..['readByUids'] = [senderUid]
      ..['createdAt'] = now.toIso8601String();
    if (effectiveExpiry != null) {
      messageData['expiresAt'] = Timestamp.fromDate(effectiveExpiry);
    }
    if (isVoiceNote) {
      messageData['voiceNoteId'] = messageRef.id;
      messageData['voiceNoteDurationSeconds'] = voiceNoteDurationSeconds ?? 0;
    }

    await _messageStore.writeMessageAndConversation(
      conversationId: conversationId,
      conversationData: {
        'id': conversationId,
        'type': 'direct',
        'participants': _sortedParticipants(senderUid, recipientUid),
        'lastMessage': message.content.isNotEmpty
            ? message.content
            : 'Sent an attachment',
        'lastMessageTime': now.toIso8601String(),
        'lastMessageSenderUid': senderUid,
        'updatedAt': FieldValue.serverTimestamp(),
      },
      messageData: messageData,
      voiceNoteData: voiceNoteData,
    );
  }

  /// Create the direct conversation document before saving chat settings.
  Future<String> ensureDirectConversation({
    required String firstUid,
    required String secondUid,
  }) async {
    final currentUser = _requireCurrentUser();
    if (firstUid != currentUser.uid && secondUid != currentUser.uid) {
      throw StateError('Only a conversation participant can create a chat.');
    }
    final conversationId = getConversationId(firstUid, secondUid);
    await _firestore
        .collection(AppConstants.conversationsCollection)
        .doc(conversationId)
        .set({
          'id': conversationId,
          'type': 'direct',
          'participants': _sortedParticipants(firstUid, secondUid),
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
    return conversationId;
  }

  /// Remove an expired message and its voice note attachment metadata.
  Future<void> deleteExpiredMessage(MessageModel message) async {
    if (message.expiresAt == null ||
        message.expiresAt!.isAfter(DateTime.now())) {
      return;
    }
    _requireCurrentUser();
    final messageRef = _firestore
        .collection(AppConstants.conversationsCollection)
        .doc(message.conversationId)
        .collection(AppConstants.messagesCollection)
        .doc(message.id);
    final batch = _firestore.batch()..delete(messageRef);
    if (message.voiceNoteId != null && message.voiceNoteId!.isNotEmpty) {
      batch.delete(
        _firestore.collection('voice_notes').doc(message.voiceNoteId),
      );
    }
    await batch.commit();
    if (message.mediaUrl != null && message.mediaUrl!.isNotEmpty) {
      try {
        final admin = await cloudinaryAdminClient();
        await admin.deleteByUrl(message.mediaUrl!, resourceType: 'image');
        await admin.deleteByUrl(message.mediaUrl!, resourceType: 'video');
      } catch (_) {
        // The backend expiry worker also removes expired objects.
      }
    }
  }

  Future<void> addReaction({
    required String conversationId,
    required String messageId,
    required String uid,
    required String emoji,
  }) async {
    final msgRef = _firestore
        .collection(AppConstants.conversationsCollection)
        .doc(conversationId)
        .collection(AppConstants.messagesCollection)
        .doc(messageId);

    await _firestore.runTransaction((transaction) async {
      final doc = await transaction.get(msgRef);
      if (!doc.exists) return;
      final reactions = Map<String, String>.from(
        doc.data()?['reactions'] ?? {},
      );
      reactions[uid] = emoji;
      transaction.update(msgRef, {'reactions': reactions});
    });
  }

  Future<void> editMessage({
    required String conversationId,
    required String messageId,
    required String newContent,
    required String senderUid,
    required String currentUid,
  }) async {
    if (senderUid != currentUid) {
      throw Exception(
        'Unauthorized: Cannot edit messages sent by another user',
      );
    }
    await _firestore
        .collection(AppConstants.conversationsCollection)
        .doc(conversationId)
        .collection(AppConstants.messagesCollection)
        .doc(messageId)
        .update({'content': newContent, 'isEdited': true});
  }

  Future<void> deleteMessage({
    required String conversationId,
    required String messageId,
    required bool deleteForEveryone,
    required String senderUid,
    required String currentUid,
  }) async {
    final msgRef = _firestore
        .collection(AppConstants.conversationsCollection)
        .doc(conversationId)
        .collection(AppConstants.messagesCollection)
        .doc(messageId);

    if (deleteForEveryone) {
      if (senderUid != currentUid) {
        throw Exception(
          'Unauthorized: Cannot delete messages for everyone sent by another user',
        );
      }
      await msgRef.update({
        'isDeleted': true,
        'content': 'This message was deleted',
      });
    } else {
      // Delete for yourself (remove from view or mark hidden)
      await msgRef.update({
        'readByUids': FieldValue.arrayUnion([currentUid]),
      });
    }
  }

  Stream<List<MessageModel>> streamMessages(String conversationId) {
    return _firestore
        .collection(AppConstants.conversationsCollection)
        .doc(conversationId)
        .collection(AppConstants.messagesCollection)
        .orderBy('createdAt', descending: true)
        .limit(AppConstants.messagesPerPage)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => MessageModel.fromMap(doc.data(), doc.id))
              .toList(),
        );
  }

  Stream<List<Map<String, dynamic>>> streamConversations(String currentUid) {
    return _firestore
        .collection(AppConstants.conversationsCollection)
        // No orderBy here: combining arrayContains with orderBy needs a
        // composite index. The chat list sorts by activity time itself.
        .where('participants', arrayContains: currentUid)
        .snapshots()
        .map(
          (snap) =>
              snap.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList(),
        );
  }

  /// Stream a single user document by UID (for online status, display name, etc.)
  Stream<DocumentSnapshot<Map<String, dynamic>>> streamUser(String uid) {
    return _firestore.collection('users').doc(uid).snapshots();
  }

  /// Get a list of users for forwarding (excludes the current user)
  Future<List<Map<String, dynamic>>> getUsersForForward(String currentUid,
      {int limit = 30}) async {
    final snapshot = await _firestore
        .collection('users')
        .where(FieldPath.documentId, isNotEqualTo: currentUid)
        .limit(limit)
        .get();
    return snapshot.docs
        .map((doc) => {'id': doc.id, ...doc.data()})
        .toList();
  }
}
