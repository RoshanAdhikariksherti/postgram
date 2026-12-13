import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:postgram/core/utils/constants.dart';
import 'package:postgram/core/widgets/avatar_widget.dart';
import 'package:postgram/features/voice_notes/cubits/cubits.dart';
import 'package:postgram/features/voice_notes/models/voice_note_model.dart';
import 'package:postgram/features/voice_notes/widgets/voice_player_widget.dart';

/// Voice Note Player Screen - Full screen voice note player
class VoiceNotePlayerScreen extends StatelessWidget {
  final VoiceNoteModel voiceNote;

  const VoiceNotePlayerScreen({
    super.key,
    required this.voiceNote,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppBar(
        title: AppBarTitleWithLogo(child: const Text(
          'Voice Message',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        )),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: BlocProvider(
        create: (context) => VoiceNotePlayerCubit(),
        child: _VoiceNotePlayerScreenContent(voiceNote: voiceNote),
      ),
    );
  }
}

class _VoiceNotePlayerScreenContent extends StatefulWidget {
  final VoiceNoteModel voiceNote;

  const _VoiceNotePlayerScreenContent({required this.voiceNote});

  @override
  State<_VoiceNotePlayerScreenContent> createState() =>
      _VoiceNotePlayerScreenContentState();
}

class _VoiceNotePlayerScreenContentState
    extends State<_VoiceNotePlayerScreenContent> {
  late VoiceNotePlayerCubit _playerCubit;

  @override
  void initState() {
    super.initState();
    _playerCubit = context.read<VoiceNotePlayerCubit>();

    // Auto-play when screen opens
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _playerCubit.playVoiceNote(widget.voiceNote);
    });
  }

  @override
  void dispose() {
    _playerCubit.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      children: [
        // Header with sender info
        Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            children: [
              AvatarWidget(
                photoUrl: widget.voiceNote.senderPhotoUrl,
                name: widget.voiceNote.senderName,
                radius: 24,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Voice Message',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      widget.voiceNote.formattedSentAt,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: colorScheme.secondary,
                          ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // Progress indicator
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: BlocBuilder<VoiceNotePlayerCubit, VoiceNotePlayerState>(
            builder: (context, state) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Progress bar
                  LinearProgressIndicator(
                    value: state.progress,
                    backgroundColor: colorScheme.surfaceContainerHighest,
                    color: colorScheme.primary,
                    minHeight: 4,
                  ),

                  const SizedBox(height: AppSpacing.sm),

                  // Time display
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        state.formattedPosition,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: colorScheme.secondary,
                            ),
                      ),
                      Text(
                        state.formattedDuration,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: colorScheme.secondary,
                            ),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),

        const SizedBox(height: AppSpacing.xl),

        // Main player
        Expanded(
          child: Center(
            child: VoicePlayerWidget(
              voiceNote: widget.voiceNote,
              showSenderInfo: false,
            ),
          ),
        ),

        // Additional info
        Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.mic, size: 16, color: colorScheme.secondary),
              const SizedBox(width: AppSpacing.sm),
              Text(
                '${(widget.voiceNote.size / 1024 / 1024).toStringAsFixed(2)} MB',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colorScheme.secondary,
                    ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
