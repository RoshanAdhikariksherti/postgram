import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/features/disappearing_messages/models/disappearing_message_model.dart';
import 'package:postgram/features/disappearing_messages/repositories/disappearing_message_repository.dart';

/// Shared, injectable service used by chat screens.
///
/// Keeping construction behind a provider prevents a widget from creating a
/// Firebase-backed repository directly. That makes the service lifecycle
/// explicit and lets tests supply an in-memory implementation.
final disappearingMessageServiceProvider = Provider<DisappearingMessageService>(
  (ref) {
    final service = DisappearingMessageService();
    ref.onDispose(service.dispose);
    return service;
  },
);

/// Disappearing Message Service - Handles all business logic for disappearing messages
class DisappearingMessageService {
  final DisappearingMessageRepository _repository;

  DisappearingMessageService({
    DisappearingMessageRepository? repository,
  }) : _repository = repository ?? DisappearingMessageRepository();

  // Timer for periodic cleanup
  Timer? _cleanupTimer;

  // ===========================================================================
  // CONVERSATION SETTINGS
  // ===========================================================================

  /// Enable disappearing messages for a conversation
  Future<void> enableDisappearingMessages({
    required String conversationId,
    required DisappearingMessageTimer timer,
    DateTime? customExpiry,
  }) async {
    try {
      await _repository.enableDisappearingMessages(
        conversationId: conversationId,
        timer: timer,
        customExpiry: customExpiry,
      );
    } catch (e) {
      rethrow;
    }
  }

  /// Disable disappearing messages for a conversation
  Future<void> disableDisappearingMessages(String conversationId) async {
    try {
      await _repository.disableDisappearingMessages(conversationId);
    } catch (e) {
      rethrow;
    }
  }

  /// Get conversation disappearing settings
  Future<ConversationDisappearingSettings> getConversationSettings(
    String conversationId,
  ) async {
    try {
      return await _repository.getConversationSettings(conversationId);
    } catch (e) {
      return ConversationDisappearingSettings.defaultSettings(conversationId);
    }
  }

  Stream<ConversationDisappearingSettings> streamConversationSettings(
    String conversationId,
  ) =>
      _repository.streamConversationSettings(conversationId);

  /// Check if conversation has disappearing messages enabled
  Future<bool> isEnabled(String conversationId) async {
    try {
      final settings = await getConversationSettings(conversationId);
      return settings.hasDisappearingEnabled;
    } catch (e) {
      return false;
    }
  }

  // ===========================================================================
  // MESSAGE OPERATIONS
  // ===========================================================================

  /// Schedule a message to disappear
  Future<void> scheduleDisappearance(
      String messageId, String conversationId) async {
    try {
      await _repository.scheduleDisappearance(messageId, conversationId);
    } catch (e) {
      // Silently fail - message will not disappear
    }
  }

  /// Get disappearing messages for a conversation
  Future<List<DisappearingMessageModel>> getDisappearingMessages(
    String conversationId, {
    int limit = 50,
    DocumentSnapshot? lastDocument,
  }) async {
    try {
      return await _repository.getDisappearingMessages(
        conversationId,
        limit: limit,
        lastDocument: lastDocument,
      );
    } catch (e) {
      return [];
    }
  }

  /// Get expiring soon messages
  Future<List<DisappearingMessageModel>> getExpiringSoonMessages(
    String conversationId,
  ) async {
    try {
      return await _repository.getExpiringSoonMessages(conversationId);
    } catch (e) {
      return [];
    }
  }

  /// Delete a disappearing message
  Future<void> deleteDisappearingMessage(String messageId) async {
    try {
      await _repository.deleteDisappearingMessage(messageId);
    } catch (e) {
      rethrow;
    }
  }

  // ===========================================================================
  // CLEANUP
  // ===========================================================================

  /// Run cleanup for all expired messages
  Future<int> cleanupDisappearedMessages() async {
    try {
      return await _repository.cleanupDisappearedMessages();
    } catch (e) {
      return 0;
    }
  }

  /// Start periodic cleanup
  void startPeriodicCleanup(Duration interval) {
    _cleanupTimer = Timer.periodic(interval, (timer) async {
      await cleanupDisappearedMessages();
    });
  }

  /// Stop periodic cleanup
  void stopPeriodicCleanup() {
    _cleanupTimer?.cancel();
    _cleanupTimer = null;
  }

  // ===========================================================================
  // STATISTICS
  // ===========================================================================

  /// Get statistics for disappearing messages
  Future<Map<String, dynamic>> getStatistics(String conversationId) async {
    try {
      return await _repository.getStatistics(conversationId);
    } catch (e) {
      return {
        'total': 0,
        'expired': 0,
        'expiringSoon': 0,
        'active': 0,
      };
    }
  }

  // ===========================================================================
  // UTILITIES
  // ===========================================================================

  /// Get all available timer options
  List<DisappearingMessageTimer> getAvailableTimers() {
    return DisappearingMessageTimer.values
        .where((timer) => timer != DisappearingMessageTimer.off)
        .toList();
  }

  /// Get timer from display name
  DisappearingMessageTimer getTimerFromDisplayName(String displayName) {
    for (final timer in DisappearingMessageTimer.values) {
      if (timer.displayName == displayName) {
        return timer;
      }
    }
    return DisappearingMessageTimer.off;
  }

  // ===========================================================================
  // DISPOSAL
  // ===========================================================================

  /// Dispose all resources
  void dispose() {
    stopPeriodicCleanup();
  }
}
