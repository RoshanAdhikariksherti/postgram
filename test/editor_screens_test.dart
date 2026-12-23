import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:postgram/core/theme/app_theme.dart';
import 'package:postgram/features/editor/screens/photo_editor_screen.dart';
import 'package:postgram/features/editor/screens/video_editor_screen.dart';

void main() {
  group('PhotoEditorScreen', () {
    testWidgets('renders editor controls, flip, text, stickers, and filters',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const PhotoEditorScreen(imageUrl: ''),
        ),
      );
      await tester.pump();

      expect(find.text('Select Photo'), findsOneWidget);
      expect(find.byTooltip('Flip horizontal'), findsOneWidget);
      expect(find.byTooltip('Add text'), findsOneWidget);
      expect(find.byTooltip('Stickers'), findsOneWidget);
      expect(find.text('Filters'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);
      expect(find.text('Original'), findsWidgets);
    });
  });

  group('VideoEditorScreen', () {
    testWidgets('renders video editor tools, flip, cover frame, and Next',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const VideoEditorScreen(),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Select Video'), findsOneWidget);
      expect(find.text('Trim'), findsOneWidget);
      expect(find.text('Text'), findsOneWidget);
      expect(find.text('Sticker'), findsOneWidget);
      expect(find.text('Music'), findsOneWidget);
      expect(find.text('Filters'), findsOneWidget);
      expect(find.text('Adjustments'), findsOneWidget);
      expect(find.text('Cover Frame'), findsOneWidget);
      expect(find.text('Next'), findsOneWidget);

      // Tap Adjustments and verify all 4 sliders render.
      await tester.tap(find.text('Adjustments'));
      await tester.pump();

      expect(find.text('Brightness'), findsOneWidget);
      expect(find.text('Contrast'), findsOneWidget);
      expect(find.text('Saturation'), findsOneWidget);
      expect(find.text('Warmth'), findsOneWidget);
    });
  });
}
