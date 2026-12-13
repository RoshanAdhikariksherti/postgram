import 'package:bloc/bloc.dart';
import 'package:postgram/features/disappearing_messages/models/disappearing_message_model.dart';
import 'package:postgram/features/disappearing_messages/services/disappearing_message_service.dart';

import 'disappearing_messages_state.dart';

/// Cubit for managing disappearing messages settings and state
class DisappearingMessagesCubit extends Cubit<DisappearingMessagesState> {
  final DisappearingMessageService _service;

  DisappearingMessagesCubit({
    DisappearingMessageService? service,
  })  : _service = service ?? DisappearingMessageService(),
        super(DisappearingMessagesState.initial());

  // ===========================================================================
  // SETTINGS ACTIONS
  // ===========================================================================

  /// Load conversation settings
  Future<void> loadSettings(String conversationId) async {
    try {
      emit(state.copyWith(status: DisappearingMessagesStatus.loading));

      final settings = await _service.getConversationSettings(conversationId);

      emit(state.copyWith(
        status: DisappearingMessagesStatus.loaded,
        settings: settings,
      ));
    } catch (e) {
      emit(state.copyWith(
        status: DisappearingMessagesStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  /// Enable disappearing messages
  Future<void> enableDisappearingMessages({
    required String conversationId,
    required DisappearingMessageTimer timer,
    DateTime? customExpiry,
  }) async {
    try {
      emit(state.copyWith(status: DisappearingMessagesStatus.saving));

      await _service.enableDisappearingMessages(
        conversationId: conversationId,
        timer: timer,
        customExpiry: customExpiry,
      );

      final settings = ConversationDisappearingSettings(
        conversationId: conversationId,
        timer: timer,
        customExpiry: customExpiry,
        isEnabled: true,
        createdAt: DateTime.now(),
        createdBy: '',
      );

      emit(state.copyWith(
        status: DisappearingMessagesStatus.loaded,
        settings: settings,
      ));
    } catch (e) {
      emit(state.copyWith(
        status: DisappearingMessagesStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  /// Disable disappearing messages
  Future<void> disableDisappearingMessages(String conversationId) async {
    try {
      emit(state.copyWith(status: DisappearingMessagesStatus.saving));

      await _service.disableDisappearingMessages(conversationId);

      final settings = ConversationDisappearingSettings(
        conversationId: conversationId,
        timer: DisappearingMessageTimer.off,
        isEnabled: false,
        createdAt: DateTime.now(),
        createdBy: '',
      );

      emit(state.copyWith(
        status: DisappearingMessagesStatus.loaded,
        settings: settings,
      ));
    } catch (e) {
      emit(state.copyWith(
        status: DisappearingMessagesStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  /// Toggle disappearing messages
  Future<void> toggleDisappearingMessages({
    required String conversationId,
    required DisappearingMessageTimer timer,
  }) async {
    if (state.settings?.isEnabled == true) {
      await disableDisappearingMessages(conversationId);
    } else {
      await enableDisappearingMessages(
        conversationId: conversationId,
        timer: timer,
      );
    }
  }

  // ===========================================================================
  // GETTERS
  // ===========================================================================

  /// Get current status
  DisappearingMessagesStatus get status => state.status;

  /// Get current settings
  ConversationDisappearingSettings? get settings => state.settings;

  /// Get error message
  String? get errorMessage => state.errorMessage;

  /// Check if loading
  bool get isLoading => state.status == DisappearingMessagesStatus.loading;

  /// Check if saving
  bool get isSaving => state.status == DisappearingMessagesStatus.saving;

  /// Check if loaded
  bool get isLoaded => state.status == DisappearingMessagesStatus.loaded;

  /// Check if error
  bool get hasError => state.status == DisappearingMessagesStatus.error;

  /// Check if enabled
  bool get isEnabled => state.settings?.isEnabled == true;

  /// Get timer
  DisappearingMessageTimer get timer =>
      state.settings?.timer ?? DisappearingMessageTimer.off;
}
