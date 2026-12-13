import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:postgram/core/utils/constants.dart';
import 'package:postgram/core/widgets/avatar_widget.dart';
import 'package:postgram/features/voice_notes/cubits/cubits.dart';
import 'package:postgram/features/voice_notes/models/voice_note_model.dart';

/// Voice Player Widget - Voice note player with waveform visualization
class VoicePlayerWidget extends StatelessWidget {
  final VoiceNoteModel voiceNote;
  final bool showSenderInfo;
  final bool showDuration;
  final bool isPlayed;
  final VoidCallback? onPlayPressed;

  const VoicePlayerWidget({
    super.key,
    required this.voiceNote,
    this.showSenderInfo = true,
    this.showDuration = true,
    this.isPlayed = false,
    this.onPlayPressed,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => VoiceNotePlayerCubit(),
      child: _VoicePlayerWidgetContent(
        voiceNote: voiceNote,
        showSenderInfo: showSenderInfo,
        showDuration: showDuration,
        isPlayed: isPlayed,
        onPlayPressed: onPlayPressed,
      ),
    );
  }
}

class _VoicePlayerWidgetContent extends StatefulWidget {
  final VoiceNoteModel voiceNote;
  final bool showSenderInfo;
  final bool showDuration;
  final bool isPlayed;
  final VoidCallback? onPlayPressed;

  const _VoicePlayerWidgetContent({
    required this.voiceNote,
    required this.showSenderInfo,
    required this.showDuration,
    required this.isPlayed,
    this.onPlayPressed,
  });

  @override
  State<_VoicePlayerWidgetContent> createState() =>
      _VoicePlayerWidgetContentState();
}

class _VoicePlayerWidgetContentState extends State<_VoicePlayerWidgetContent> {
  late VoiceNotePlayerCubit _playerCubit;

  @override
  void initState() {
    super.initState();
    _playerCubit = context.read<VoiceNotePlayerCubit>();
  }

  @override
  void dispose() {
    _playerCubit.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return BlocBuilder<VoiceNotePlayerCubit, VoiceNotePlayerState>(
      builder: (context, state) {
        final isPlaying =
            state.isPlaying && state.voiceNote?.id == widget.voiceNote.id;
        final isPaused =
            state.isPaused && state.voiceNote?.id == widget.voiceNote.id;
        final isLoading =
            state.isLoading && state.voiceNote?.id == widget.voiceNote.id;

        return GestureDetector(
          onTap: () {
            if (isPlaying) {
              _playerCubit.pause();
            } else if (isPaused) {
              _playerCubit.resume();
            } else {
              _playerCubit.playVoiceNote(widget.voiceNote);
            }
            if (widget.onPlayPressed != null) {
              widget.onPlayPressed!();
            }
          },
          child: Container(
            constraints: const BoxConstraints(
              maxWidth: 320,
              minWidth: 180,
            ),
            decoration: BoxDecoration(
              color: colorScheme.surface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: widget.isPlayed || isPlaying || isPaused
                    ? colorScheme.outline.withValues(alpha: 0.5)
                    : colorScheme.primary,
                width: widget.isPlayed || isPlaying || isPaused ? 1 : 2,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Play button
                  _PlayButton(
                    isPlaying: isPlaying,
                    isPaused: isPaused,
                    isLoading: isLoading,
                    isPlayed: widget.isPlayed,
                    colorScheme: colorScheme,
                  ),

                  const SizedBox(width: AppSpacing.sm),

                  // Waveform
                  Expanded(
                    child: _VoiceWaveform(
                      isPlaying: isPlaying,
                      amplitude: state.isPlaying ? 0.8 : 0.3,
                      colorScheme: colorScheme,
                    ),
                  ),

                  const SizedBox(width: AppSpacing.sm),

                  // Duration
                  if (widget.showDuration) ...[
                    Text(
                      widget.voiceNote.formattedDuration,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: colorScheme.secondary,
                          ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Play Button
class _PlayButton extends StatelessWidget {
  final bool isPlaying;
  final bool isPaused;
  final bool isLoading;
  final bool isPlayed;
  final ColorScheme colorScheme;

  const _PlayButton({
    required this.isPlaying,
    required this.isPaused,
    required this.isLoading,
    required this.isPlayed,
    required this.colorScheme,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: isPlaying || isPaused || isLoading
            ? colorScheme.primary
            : isPlayed
                ? colorScheme.surface
                : colorScheme.primary,
        shape: BoxShape.circle,
      ),
      child: Center(
        child: isLoading
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : isPlaying
                ? const Icon(
                    Icons.pause,
                    size: 16,
                    color: Colors.white,
                  )
                : isPaused
                    ? const Icon(
                        Icons.play_arrow,
                        size: 16,
                        color: Colors.white,
                      )
                    : Icon(
                        Icons.play_arrow,
                        size: 16,
                        color: isPlayed ? colorScheme.primary : Colors.white,
                      ),
      ),
    );
  }
}

/// Voice Waveform
class _VoiceWaveform extends StatelessWidget {
  final bool isPlaying;
  final double amplitude;
  final ColorScheme colorScheme;

  const _VoiceWaveform({
    required this.isPlaying,
    required this.amplitude,
    required this.colorScheme,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 30,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(15, (index) {
          return _WaveBar(
            amplitude: amplitude,
            isActive: isPlaying,
            delay: index * 100,
            colorScheme: colorScheme,
          );
        }),
      ),
    );
  }
}

/// Wave Bar
class _WaveBar extends StatelessWidget {
  final double amplitude;
  final bool isActive;
  final int delay;
  final ColorScheme colorScheme;

  const _WaveBar({
    required this.amplitude,
    required this.isActive,
    required this.delay,
    required this.colorScheme,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: 4,
      height: (amplitude * 30) + (isActive ? 10 : 0),
      margin: const EdgeInsets.symmetric(horizontal: 2),
      decoration: BoxDecoration(
        color: isActive
            ? colorScheme.primary
            : colorScheme.secondary.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }
}

/// Voice Note with Sender Info
class VoiceNoteWithSenderWidget extends StatelessWidget {
  final VoiceNoteModel voiceNote;
  final bool isPlayed;

  const VoiceNoteWithSenderWidget({
    super.key,
    required this.voiceNote,
    this.isPlayed = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Avatar
        AvatarWidget(
          photoUrl: voiceNote.senderPhotoUrl,
          name: voiceNote.senderName,
          radius: 20,
        ),

        const SizedBox(width: AppSpacing.md),

        // Voice player
        Expanded(
          child: VoicePlayerWidget(
            voiceNote: voiceNote,
            showSenderInfo: false,
            isPlayed: isPlayed,
          ),
        ),

        const SizedBox(width: AppSpacing.sm),

        // Play indicator
        if (!isPlayed) ...[
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary,
              shape: BoxShape.circle,
            ),
          ),
        ],
      ],
    );
  }
}
