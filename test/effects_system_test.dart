import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:postgram/core/effects/effects.dart';
import 'package:postgram/core/motion/motion.dart';
import 'package:postgram/core/theme/app_theme.dart';

void main() {
  group('Motion & Reduced Motion', () {
    testWidgets('Motion.of returns Duration.zero when disableAnimations is true',
        (tester) async {
      late Duration normalDuration;
      late Duration reducedDuration;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Builder(
            builder: (context) {
              normalDuration = Motion.of(context, Motion.medium);
              return MediaQuery(
                data: const MediaQueryData(disableAnimations: true),
                child: Builder(
                  builder: (innerContext) {
                    reducedDuration = Motion.of(innerContext, Motion.medium);
                    return const SizedBox.shrink();
                  },
                ),
              );
            },
          ),
        ),
      );

      expect(normalDuration, Motion.medium);
      expect(reducedDuration, Duration.zero);
    });
  });

  group('Visual Effects Engine (Light & Dark Themes)', () {
    testWidgets('renders Glass, Gradient, Depth, StoryRing, Pulse, Messaging',
        (tester) async {
      for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: const [
                    GlassCard(child: Text('Glass')),
                    GradientSurface(child: Text('Gradient')),
                    GlowContainer(child: DepthCard(child: Text('Depth'))),
                    AnimatedStoryRing(
                      hasUnseen: true,
                      animate: true,
                      child: SizedBox(width: 40, height: 40),
                    ),
                    LivePulseIndicator(active: true),
                    TypingIndicator(),
                    VoiceWaveform(isPlaying: true, progress: 0.5),
                    ExpandableText(text: 'Short text'),
                    OfflineIndicator(isOffline: true),
                  ],
                ),
              ),
            ),
          ),
        );
        expect(find.text('Glass'), findsOneWidget);
        expect(find.text('Gradient'), findsOneWidget);
        expect(find.text('Depth'), findsOneWidget);
        expect(find.text('You are offline. Showing cached content.'),
            findsOneWidget);
      }
    });
  });
}
