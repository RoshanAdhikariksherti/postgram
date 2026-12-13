import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:postgram/core/utils/constants.dart';
import 'package:postgram/features/voice_notes/cubits/cubits.dart';
import 'package:postgram/features/voice_notes/widgets/voice_recorder_widget.dart';

/// Voice Recorder Screen - Full screen voice note recording
class VoiceRecorderScreen extends StatelessWidget {
  final String conversationId;

  const VoiceRecorderScreen({
    super.key,
    required this.conversationId,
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
        create: (context) => VoiceRecorderCubit(),
        child: _VoiceRecorderScreenContent(conversationId: conversationId),
      ),
    );
  }
}

class _VoiceRecorderScreenContent extends StatefulWidget {
  final String conversationId;

  const _VoiceRecorderScreenContent({
    required this.conversationId,
  });

  @override
  State<_VoiceRecorderScreenContent> createState() =>
      _VoiceRecorderScreenContentState();
}

class _VoiceRecorderScreenContentState
    extends State<_VoiceRecorderScreenContent> {
  late VoiceRecorderCubit _recorderCubit;

  @override
  void initState() {
    super.initState();
    _recorderCubit = context.read<VoiceRecorderCubit>();

    // Start recording when screen opens
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _recorderCubit.startRecording(conversationId: widget.conversationId);
    });
  }

  @override
  void dispose() {
    // Stop recording if still active
    if (_recorderCubit.isRecording || _recorderCubit.isPaused) {
      _recorderCubit.cancelRecording();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Timer display
          BlocBuilder<VoiceRecorderCubit, VoiceRecorderState>(
            builder: (context, state) {
              return Text(
                state.formattedDuration,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: colorScheme.primary,
                      fontWeight: FontWeight.bold,
                    ),
              );
            },
          ),

          const SizedBox(height: AppSpacing.xl),

          // Waveform visualization
          Expanded(
            child: Center(
              child: BlocBuilder<VoiceRecorderCubit, VoiceRecorderState>(
                builder: (context, state) {
                  return _VoiceWaveform(amplitude: state.amplitude);
                },
              ),
            ),
          ),

          const SizedBox(height: AppSpacing.xl),

          // Recorder widget
          VoiceRecorderWidget(
            conversationId: widget.conversationId,
            onSent: () => Navigator.pop(context, true),
          ),

          const SizedBox(height: AppSpacing.md),

          // Instructions
          Text(
            'Slide up to lock and record hands-free',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: colorScheme.secondary,
                ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

/// Voice Waveform - Animated waveform visualization
class _VoiceWaveform extends StatelessWidget {
  final double amplitude;

  const _VoiceWaveform({required this.amplitude});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: MediaQuery.of(context).size.width * 0.8,
      height: 150,
      child: CustomPaint(
        painter: _VoiceWaveformPainter(
            amplitude: amplitude, color: colorScheme.primary),
      ),
    );
  }
}

/// Voice Waveform Painter
class _VoiceWaveformPainter extends CustomPainter {
  final double amplitude;
  final Color color;

  _VoiceWaveformPainter({required this.amplitude, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final centerY = size.height / 2;
    final width = size.width;

    final paint = Paint()
      ..color = color.withValues(alpha: 0.8)
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;

    // Number of bars
    final barCount = 30;
    final barWidth = width / barCount;
    final maxHeight = size.height * 0.8;

    // Draw waveform bars
    for (int i = 0; i < barCount; i++) {
      // Create random variation based on amplitude
      final baseHeight = amplitude * maxHeight;
      final variation = (i % 2 == 0 ? 0.5 : 1.0) * (0.5 + amplitude * 0.5);
      final barHeight = baseHeight * variation;

      final x = i * barWidth + barWidth / 2;
      final y = centerY - barHeight / 2;

      canvas.drawLine(
        Offset(x, y),
        Offset(x, y + barHeight),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
