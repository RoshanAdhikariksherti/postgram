import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:postgram/core/utils/constants.dart';
import 'package:postgram/features/voice_notes/cubits/cubits.dart';

/// Voice Recorder Widget - Voice recording control widget
class VoiceRecorderWidget extends StatelessWidget {
  final String conversationId;
  final VoidCallback? onSent;
  final VoidCallback? onCancelled;
  final bool showTimer;

  const VoiceRecorderWidget({
    super.key,
    required this.conversationId,
    this.onSent,
    this.onCancelled,
    this.showTimer = true,
  });

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<VoiceRecorderCubit, VoiceRecorderState>(
      listener: (context, state) {
        if (state.status == VoiceRecorderStatus.stopped && state.hasAudioFile) {
          // Auto-send when stopped
          onSent?.call();
        }
      },
      builder: (context, state) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Timer
            if (showTimer) ...[
              Text(
                state.formattedDuration,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: state.isRecording || state.isPaused
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.secondary,
                    ),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],

            // Main button
            _RecorderButton(
              status: state.status,
              onPressed: () => _handleButtonPress(context, state),
            ),

            const SizedBox(height: AppSpacing.md),

            // Action buttons
            if (state.isPaused || state.isStopped) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Cancel button
                  TextButton.icon(
                    onPressed: () {
                      context.read<VoiceRecorderCubit>().cancelRecording();
                      onCancelled?.call();
                    },
                    icon: Icon(Icons.delete,
                        color: Theme.of(context).colorScheme.error),
                    label: Text(
                      'Delete',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.error,
                          ),
                    ),
                  ),

                  const SizedBox(width: AppSpacing.lg),

                  // Send button
                  if (state.isStopped && state.hasAudioFile) ...[
                    FilledButton.icon(
                      onPressed: () {
                        context.read<VoiceRecorderCubit>().stopRecording();
                        onSent?.call();
                      },
                      icon: const Icon(Icons.send),
                      label: const Text('Send'),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.sm,
                        ),
                      ),
                    ),
                  ],

                  if (state.isPaused) ...[
                    FilledButton.icon(
                      onPressed: () {
                        context.read<VoiceRecorderCubit>().resumeRecording();
                      },
                      icon: const Icon(Icons.mic),
                      label: const Text('Resume'),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.sm,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ],
        );
      },
    );
  }

  void _handleButtonPress(BuildContext context, VoiceRecorderState state) {
    final cubit = context.read<VoiceRecorderCubit>();

    if (state.isIdle) {
      cubit.startRecording(conversationId: conversationId);
    } else if (state.isRecording) {
      cubit.stopRecording();
    } else if (state.isPaused) {
      cubit.resumeRecording();
    }
  }
}

/// Recorder Button - Main record/stop button with animation
class _RecorderButton extends StatelessWidget {
  final VoiceRecorderStatus status;
  final VoidCallback onPressed;

  const _RecorderButton({
    required this.status,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final color = status == VoiceRecorderStatus.recording
        ? colorScheme.error
        : colorScheme.primary;

    return GestureDetector(
      onTap: onPressed,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 72,
        height: 72,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.4),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Center(
          child: status == VoiceRecorderStatus.recording
              ? const _RecordingIndicator()
              : const Icon(
                  Icons.mic,
                  size: 32,
                  color: Colors.white,
                ),
        ),
      ),
    );
  }
}

/// Recording Indicator - Animated indicator when recording
class _RecordingIndicator extends StatelessWidget {
  const _RecordingIndicator();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 24,
      height: 24,
      child: CircularProgressIndicator(
        strokeWidth: 3,
        color: Colors.white,
      ),
    );
  }
}

/// Floating Voice Recorder - Floating button for voice recording
class FloatingVoiceRecorder extends StatelessWidget {
  final String conversationId;
  final VoidCallback? onSent;

  const FloatingVoiceRecorder({
    super.key,
    required this.conversationId,
    this.onSent,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => VoiceRecorderCubit(),
      child: _FloatingVoiceRecorderContent(
        conversationId: conversationId,
        onSent: onSent,
      ),
    );
  }
}

class _FloatingVoiceRecorderContent extends StatefulWidget {
  final String conversationId;
  final VoidCallback? onSent;

  const _FloatingVoiceRecorderContent({
    required this.conversationId,
    this.onSent,
  });

  @override
  State<_FloatingVoiceRecorderContent> createState() =>
      _FloatingVoiceRecorderContentState();
}

class _FloatingVoiceRecorderContentState
    extends State<_FloatingVoiceRecorderContent> {
  @override
  void dispose() {
    context.read<VoiceRecorderCubit>().cancelRecording();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<VoiceRecorderCubit, VoiceRecorderState>(
      builder: (context, state) {
        final colorScheme = Theme.of(context).colorScheme;

        if (state.isRecording || state.isPaused) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Timer
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: colorScheme.surface,
                  borderRadius: BorderRadius.circular(AppCorners.md),
                ),
                child: Text(
                  state.formattedDuration,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: colorScheme.primary,
                      ),
                ),
              ),

              const SizedBox(height: AppSpacing.sm),

              // Floating recorder
              FloatingActionButton(
                backgroundColor:
                    state.isRecording ? colorScheme.error : colorScheme.primary,
                onPressed: () {
                  if (state.isRecording) {
                    context
                        .read<VoiceRecorderCubit>()
                        .stopRecording()
                        .then((file) {
                      if (file != null) {
                        widget.onSent?.call();
                      }
                    });
                  } else {
                    context.read<VoiceRecorderCubit>().startRecording(
                          conversationId: widget.conversationId,
                        );
                  }
                },
                child: state.isRecording
                    ? const Icon(Icons.stop, color: Colors.white)
                    : const Icon(Icons.mic, color: Colors.white),
              ),
            ],
          );
        }

        return FloatingActionButton(
          backgroundColor: colorScheme.primary,
          onPressed: () {
            context.read<VoiceRecorderCubit>().startRecording(
                  conversationId: widget.conversationId,
                );
          },
          child: const Icon(Icons.mic, color: Colors.white),
        );
      },
    );
  }
}
