import 'dart:typed_data';
import 'package:bloc/bloc.dart';
import 'package:postgram/features/encryption/models/encryption_model.dart';
import 'package:postgram/features/encryption/services/encryption_service.dart';

import 'encryption_state.dart';

/// Cubit for managing encryption state
class EncryptionCubit extends Cubit<EncryptionState> {
  final EncryptionService _service;

  EncryptionCubit({
    EncryptionService? service,
  })  : _service = service ?? EncryptionService(),
        super(EncryptionState.initial());

  // Initialize encryption
  Future<void> initialize(String userId) async {
    try {
      emit(state.copyWith(status: EncryptionStatus.initializing));
      await _service.initialize(userId);
      emit(state.copyWith(status: EncryptionStatus.ready));
    } catch (e) {
      emit(state.copyWith(
        status: EncryptionStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  // ===========================================================================
  // E2EE ACTIONS
  // ===========================================================================

  /// Enable E2EE for a conversation
  Future<void> enableE2EE(String conversationId) async {
    try {
      emit(state.copyWith(status: EncryptionStatus.saving));
      await _service.enableE2EE(conversationId);
      emit(state.copyWith(
        status: EncryptionStatus.ready,
        e2eeConversations: [...state.e2eeConversations, conversationId],
      ));
    } catch (e) {
      emit(state.copyWith(
        status: EncryptionStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  /// Disable E2EE for a conversation
  Future<void> disableE2EE(String conversationId) async {
    try {
      emit(state.copyWith(status: EncryptionStatus.saving));
      await _service.disableE2EE(conversationId);
      emit(state.copyWith(
        status: EncryptionStatus.ready,
        e2eeConversations: state.e2eeConversations
            .where((id) => id != conversationId)
            .toList(),
      ));
    } catch (e) {
      emit(state.copyWith(
        status: EncryptionStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  /// Check if conversation has E2EE enabled
  Future<bool> isE2EEEnabled(String conversationId) async {
    try {
      return await _service.isE2EEEnabled(conversationId);
    } catch (e) {
      return false;
    }
  }

  /// Load E2EE conversations
  Future<void> loadE2EEConversations() async {
    try {
      emit(state.copyWith(status: EncryptionStatus.loading));
      final conversations = await _service.repository.getE2EEConversations();
      emit(state.copyWith(
        status: EncryptionStatus.ready,
        e2eeConversations: conversations,
      ));
    } catch (e) {
      emit(state.copyWith(
        status: EncryptionStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  // ===========================================================================
  // ENCRYPTION ACTIONS
  // ===========================================================================

  /// Encrypt data
  Future<EncryptedData?> encrypt({
    required Uint8List plaintext,
    required String conversationId,
    Uint8List? associatedData,
  }) async {
    try {
      final encrypted = await _service.encrypt(
        plaintext: plaintext,
        conversationId: conversationId,
        associatedData: associatedData,
      );
      return encrypted;
    } catch (e) {
      emit(state.copyWith(
        status: EncryptionStatus.error,
        errorMessage: e.toString(),
      ));
      return null;
    }
  }

  /// Decrypt data
  Future<Uint8List?> decrypt({
    required EncryptedData encryptedData,
    required String conversationId,
  }) async {
    try {
      final decrypted = await _service.decrypt(
        encryptedData: encryptedData,
        conversationId: conversationId,
      );
      return decrypted;
    } catch (e) {
      emit(state.copyWith(
        status: EncryptionStatus.error,
        errorMessage: e.toString(),
      ));
      return null;
    }
  }

  // ===========================================================================
  // KEY EXCHANGE
  // ===========================================================================

  /// Exchange keys with another user
  Future<Uint8List?> exchangeKeys(String otherUserId) async {
    try {
      return await _service.exchangeKeys(otherUserId);
    } catch (e) {
      emit(state.copyWith(
        status: EncryptionStatus.error,
        errorMessage: e.toString(),
      ));
      return null;
    }
  }

  // ===========================================================================
  // GETTERS
  // ===========================================================================

  /// Get current status
  EncryptionStatus get status => state.status;

  /// Get E2EE conversations
  List<String> get e2eeConversations => state.e2eeConversations;

  /// Get error message
  String? get errorMessage => state.errorMessage;

  /// Check if ready
  bool get isReady => state.status == EncryptionStatus.ready;

  /// Check if initializing
  bool get isInitializing => state.status == EncryptionStatus.initializing;

  /// Check if loading
  bool get isLoading => state.status == EncryptionStatus.loading;

  /// Check if saving
  bool get isSaving => state.status == EncryptionStatus.saving;

  /// Check if error
  bool get hasError => state.status == EncryptionStatus.error;

  /// Check if conversation is E2EE
  bool isConversationE2EE(String conversationId) {
    return state.e2eeConversations.contains(conversationId);
  }

  // ===========================================================================
  // DISPOSAL
  // ===========================================================================

  @override
  Future<void> close() {
    _service.dispose();
    return super.close();
  }
}
