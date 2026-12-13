import 'package:equatable/equatable.dart';

/// Encryption Status
enum EncryptionStatus {
  initial,
  initializing,
  ready,
  loading,
  saving,
  error,
}

/// Encryption State
class EncryptionState extends Equatable {
  final EncryptionStatus status;
  final List<String> e2eeConversations;
  final String? errorMessage;

  const EncryptionState({
    required this.status,
    this.e2eeConversations = const [],
    this.errorMessage,
  });

  factory EncryptionState.initial() {
    return const EncryptionState(
      status: EncryptionStatus.initial,
    );
  }

  EncryptionState copyWith({
    EncryptionStatus? status,
    List<String>? e2eeConversations,
    String? errorMessage,
  }) {
    return EncryptionState(
      status: status ?? this.status,
      e2eeConversations: e2eeConversations ?? this.e2eeConversations,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }

  @override
  List<Object?> get props => [
        status,
        e2eeConversations,
        errorMessage,
      ];

  // ===========================================================================
  // HELPERS
  // ===========================================================================

  /// Check if initial
  bool get isInitial => status == EncryptionStatus.initial;

  /// Check if initializing
  bool get isInitializing => status == EncryptionStatus.initializing;

  /// Check if ready
  bool get isReady => status == EncryptionStatus.ready;

  /// Check if loading
  bool get isLoading => status == EncryptionStatus.loading;

  /// Check if saving
  bool get isSaving => status == EncryptionStatus.saving;

  /// Check if error
  bool get hasError => status == EncryptionStatus.error;

  /// Check if conversation is E2EE
  bool isConversationE2EE(String conversationId) {
    return e2eeConversations.contains(conversationId);
  }
}
