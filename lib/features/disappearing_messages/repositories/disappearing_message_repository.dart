import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:postgram/features/disappearing_messages/models/disappearing_message_model.dart';

/// Disappearing Message Repository - Handles all data operations for disappearing messages
class DisappearingMessageRepository {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  DisappearingMessageRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  // Collection names
  static const String _disappearingMessagesCollection = 'disappearing_messages';
  static const String _conversationSettingsCollection = 'conversation_settings';

  // Get current user ID
  String get _currentUserId => _auth.currentUser?.uid ?? '';

  // ===========================================================================
  // DISAPPEARING MESSAGES OPERATIONS
  // ===========================================================================

  /// Enable disappearing messages for a conversation
  Future<void> enableDisappearingMessages({
    required String conversationId,
    required DisappearingMessageTimer timer,
    DateTime? customExpiry,
  }) async {
    try {
      final settings = ConversationDisappearingSettings(
        conversationId: conversationId,
        timer: timer,
        customExpiry: customExpiry,
        isEnabled: true,
        createdAt: DateTime.now(),
        createdBy: _currentUserId,
      );

      await _firestore
          .collection(_conversationSettingsCollection)
          .doc(conversationId)
          .set(settings.toFirestore());

      // Update conversation
      await _firestore.collection('conversations').doc(conversationId).update({
        'disappearingTimer': timer.seconds,
        'hasDisappearingMessages': true,
      });
    } catch (e) {
      throw Exception('Failed to enable disappearing messages: $e');
    }
  }

  /// Disable disappearing messages for a conversation
  Future<void> disableDisappearingMessages(String conversationId) async {
    try {
      final settings = ConversationDisappearingSettings(
        conversationId: conversationId,
        timer: DisappearingMessageTimer.off,
        isEnabled: false,
        createdAt: DateTime.now(),
        createdBy: _currentUserId,
      );

      await _firestore
          .collection(_conversationSettingsCollection)
          .doc(conversationId)
          .set(settings.toFirestore());

      // Update conversation
      await _firestore.collection('conversations').doc(conversationId).update({
        'disappearingTimer': 0,
        'hasDisappearingMessages': false,
      });
    } catch (e) {
      throw Exception('Failed to disable disappearing messages: $e');
    }
  }

  /// Get conversation disappearing settings
  Future<ConversationDisappearingSettings> getConversationSettings(
    String conversationId,
  ) async {
    try {
      final doc = await _firestore
          .collection(_conversationSettingsCollection)
          .doc(conversationId)
          .get();

      if (doc.exists) {
        return ConversationDisappearingSettings.fromFirestore(doc);
      }

      return ConversationDisappearingSettings.defaultSettings(conversationId);
    } catch (e) {
      return ConversationDisappearingSettings.defaultSettings(conversationId);
    }
  }

  /// Realtime settings so both chat participants see timer changes.
  Stream<ConversationDisappearingSettings> streamConversationSettings(
    String conversationId,
  ) {
    return _firestore
        .collection(_conversationSettingsCollection)
        .doc(conversationId)
        .snapshots()
        .map((doc) => doc.exists
            ? ConversationDisappearingSettings.fromFirestore(doc)
            : ConversationDisappearingSettings.defaultSettings(conversationId));
  }

  /// Schedule a message to disappear
  Future<void> scheduleDisappearance(
      String messageId, String conversationId) async {
    try {
      // Get conversation settings
      final settings = await getConversationSettings(conversationId);

      if (!settings.hasDisappearingEnabled) return;

      // Calculate disappearance time; custom timers store an absolute expiry.
      final now = DateTime.now();
      final disappearsAt = settings.timer == DisappearingMessageTimer.custom
          ? settings.customExpiry
          : now.add(settings.timer.duration);
      if (disappearsAt == null || !disappearsAt.isAfter(now)) return;

      // Create disappearing message record
      final disappearingMessage = DisappearingMessageModel(
        id: _firestore.collection(_disappearingMessagesCollection).doc().id,
        messageId: messageId,
        conversationId: conversationId,
        disappearsAt: disappearsAt,
        createdAt: now,
        createdBy: _currentUserId,
      );

      final batch = _firestore.batch();
      batch.set(
        _firestore
            .collection(_disappearingMessagesCollection)
            .doc(disappearingMessage.id),
        disappearingMessage.toFirestore(),
      );
      batch.update(
        _firestore
            .collection('conversations')
            .doc(conversationId)
            .collection('messages')
            .doc(messageId),
        {
          'expiresAt': Timestamp.fromDate(disappearingMessage.disappearsAt),
          'isDisappearing': true,
          'disappearingMessageId': disappearingMessage.id,
        },
      );
      await batch.commit();
    } catch (e) {
      throw Exception('Failed to schedule disappearance: $e');
    }
  }

  /// Check and remove disappeared messages
  Future<int> cleanupDisappearedMessages() async {
    try {
      final now = DateTime.now();
      final query = await _firestore
          .collection(_disappearingMessagesCollection)
          .where('disappearsAt', isLessThan: Timestamp.fromDate(now))
          .get();

      int count = 0;
      final batch = _firestore.batch();

      for (final doc in query.docs) {
        final disappearingMessage = DisappearingMessageModel.fromFirestore(doc);

        // Delete the message
        batch.delete(_firestore
            .collection('conversations')
            .doc(disappearingMessage.conversationId)
            .collection('messages')
            .doc(disappearingMessage.messageId));

        // Delete the disappearing message record
        batch.delete(doc.reference);

        count++;
      }

      if (count > 0) {
        await batch.commit();
      }

      return count;
    } catch (e) {
      return 0;
    }
  }

  /// Get disappearing messages for a conversation
  Future<List<DisappearingMessageModel>> getDisappearingMessages(
    String conversationId, {
    int limit = 50,
    DocumentSnapshot? lastDocument,
  }) async {
    try {
      Query query = _firestore
          .collection(_disappearingMessagesCollection)
          .where('conversationId', isEqualTo: conversationId)
          .orderBy('disappearsAt', descending: true)
          .limit(limit);

      if (lastDocument != null) {
        query = query.startAfterDocument(lastDocument);
      }

      final snapshot = await query.get();
      return snapshot.docs
          .map((doc) => DisappearingMessageModel.fromFirestore(doc))
          .toList();
    } catch (e) {
      throw Exception('Failed to get disappearing messages: $e');
    }
  }

  /// Get expiring soon messages (within 1 hour)
  Future<List<DisappearingMessageModel>> getExpiringSoonMessages(
    String conversationId,
  ) async {
    try {
      final now = DateTime.now();
      final oneHourLater = now.add(const Duration(hours: 1));

      final query = await _firestore
          .collection(_disappearingMessagesCollection)
          .where('conversationId', isEqualTo: conversationId)
          .where('disappearsAt', isGreaterThan: Timestamp.fromDate(now))
          .where('disappearsAt', isLessThan: Timestamp.fromDate(oneHourLater))
          .get();

      return query.docs
          .map((doc) => DisappearingMessageModel.fromFirestore(doc))
          .toList();
    } catch (e) {
      return [];
    }
  }

  /// Delete a disappearing message
  Future<void> deleteDisappearingMessage(String messageId) async {
    try {
      final query = await _firestore
          .collection(_disappearingMessagesCollection)
          .where('messageId', isEqualTo: messageId)
          .limit(1)
          .get();

      if (query.docs.isNotEmpty) {
        final record = DisappearingMessageModel.fromFirestore(query.docs.first);
        final batch = _firestore.batch();
        if (!record.disappearsAt.isAfter(DateTime.now())) {
          batch.delete(_firestore
              .collection('conversations')
              .doc(record.conversationId)
              .collection('messages')
              .doc(record.messageId));
        }
        batch.delete(query.docs.first.reference);
        await batch.commit();
      }
    } catch (e) {
      throw Exception('Failed to delete disappearing message: $e');
    }
  }

  // ===========================================================================
  // STATISTICS
  // ===========================================================================

  /// Get statistics for disappearing messages
  Future<Map<String, dynamic>> getStatistics(String conversationId) async {
    try {
      final now = DateTime.now();

      // Total messages
      final totalQuery = await _firestore
          .collection(_disappearingMessagesCollection)
          .where('conversationId', isEqualTo: conversationId)
          .get();

      // Expired messages
      final expiredQuery = await _firestore
          .collection(_disappearingMessagesCollection)
          .where('conversationId', isEqualTo: conversationId)
          .where('disappearsAt', isLessThan: Timestamp.fromDate(now))
          .get();

      // Expiring soon (within 1 hour)
      final oneHourLater = now.add(const Duration(hours: 1));
      final expiringQuery = await _firestore
          .collection(_disappearingMessagesCollection)
          .where('conversationId', isEqualTo: conversationId)
          .where('disappearsAt', isGreaterThan: Timestamp.fromDate(now))
          .where('disappearsAt', isLessThan: Timestamp.fromDate(oneHourLater))
          .get();

      return {
        'total': totalQuery.docs.length,
        'expired': expiredQuery.docs.length,
        'expiringSoon': expiringQuery.docs.length,
        'active': totalQuery.docs.length - expiredQuery.docs.length,
      };
    } catch (e) {
      return {
        'total': 0,
        'expired': 0,
        'expiringSoon': 0,
        'active': 0,
      };
    }
  }
}
