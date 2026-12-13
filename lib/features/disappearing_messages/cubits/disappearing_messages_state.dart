import 'package:equatable/equatable.dart';
import 'package:postgram/features/disappearing_messages/models/disappearing_message_model.dart';

/// Disappearing Messages Status
enum DisappearingMessagesStatus {
  initial,
  loading,
  loaded,
  saving,
  error,
}

/// Disappearing Messages State
class DisappearingMessagesState extends Equatable {
  final DisappearingMessagesStatus status;
  final ConversationDisappearingSettings? settings;
  final String? errorMessage;

  const DisappearingMessagesState({
    required this.status,
    this.settings,
    this.errorMessage,
  });

  factory DisappearingMessagesState.initial() {
    return const DisappearingMessagesState(
      status: DisappearingMessagesStatus.initial,
    );
  }

  DisappearingMessagesState copyWith({
    DisappearingMessagesStatus? status,
    ConversationDisappearingSettings? settings,
    String? errorMessage,
  }) {
    return DisappearingMessagesState(
      status: status ?? this.status,
      settings: settings ?? this.settings,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }

  @override
  List<Object?> get props => [
        status,
        settings,
        errorMessage,
      ];

  // ===========================================================================
  // HELPERS
  // ===========================================================================

  /// Check if initial
  bool get isInitial => status == DisappearingMessagesStatus.initial;

  /// Check if loading
  bool get isLoading => status == DisappearingMessagesStatus.loading;

  /// Check if loaded
  bool get isLoaded => status == DisappearingMessagesStatus.loaded;

  /// Check if saving
  bool get isSaving => status == DisappearingMessagesStatus.saving;

  /// Check if error
  bool get hasError => status == DisappearingMessagesStatus.error;

  /// Check if enabled
  bool get isEnabled => settings?.isEnabled == true;

  /// Get timer
  DisappearingMessageTimer get timer =>
      settings?.timer ?? DisappearingMessageTimer.off;

  /// Get display name
  String get displayName => settings?.displayName ?? 'Off';
}
