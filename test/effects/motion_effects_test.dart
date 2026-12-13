import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:postgram/core/effects/floating_heart.dart';
import 'package:postgram/core/effects/press_scale.dart';
import 'package:postgram/core/effects/reaction_burst.dart';
import 'package:postgram/core/effects/skeleton_shimmer.dart';
import 'package:postgram/core/effects/staggered_reveal.dart';
import 'package:postgram/core/motion/motion.dart';

Widget _host(Widget child, {bool reduceMotion = false}) {
  return MediaQuery(
    data: MediaQueryData(disableAnimations: reduceMotion),
    child: MaterialApp(
      home: Scaffold(body: Center(child: child)),
    ),
  );
}

final _burstPaint = find.descendant(
  of: find.byType(ReactionBurst),
  matching: find.byType(CustomPaint),
);

void main() {
  group('Motion tokens', () {
    testWidgets('Motion.of returns zero duration when reduced', (tester) async {
      late BuildContext ctx;
      await tester.pumpWidget(
        _host(
          Builder(
            builder: (c) {
              ctx = c;
              return const SizedBox();
            },
          ),
          reduceMotion: true,
        ),
      );
      expect(Motion.reduced(ctx), isTrue);
      expect(Motion.of(ctx, Motion.medium), Duration.zero);
    });

    testWidgets('Motion.of keeps duration when motion is allowed', (
      tester,
    ) async {
      late BuildContext ctx;
      await tester.pumpWidget(
        _host(
          Builder(
            builder: (c) {
              ctx = c;
              return const SizedBox();
            },
          ),
        ),
      );
      expect(Motion.reduced(ctx), isFalse);
      expect(Motion.of(ctx, Motion.medium), Motion.medium);
    });
  });

  group('PressScale', () {
    testWidgets('scales while pressed and returns after release', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const PressScale(
            child: SizedBox(width: 100, height: 40, child: Text('go')),
          ),
        ),
      );
      final scale = find.byType(AnimatedScale);
      expect(tester.widget<AnimatedScale>(scale).scale, 1.0);

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('go')),
      );
      await tester.pump();
      expect(tester.widget<AnimatedScale>(scale).scale, Motion.pressScale);

      await gesture.up();
      await tester.pump();
      expect(tester.widget<AnimatedScale>(scale).scale, 1.0);
    });

    testWidgets('does not scale when disabled', (tester) async {
      await tester.pumpWidget(
        _host(
          const PressScale(
            enabled: false,
            child: SizedBox(width: 100, height: 40, child: Text('off')),
          ),
        ),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('off')),
      );
      await tester.pump();
      expect(
        tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale,
        1.0,
      );
      await gesture.up();
    });
  });

  group('ReactionBurst', () {
    testWidgets('does not burst on first build', (tester) async {
      await tester.pumpWidget(
        _host(const ReactionBurst(active: true, child: Text('like'))),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(_burstPaint, findsNothing);
    });

    testWidgets('bursts on false -> true transition', (tester) async {
      Widget build(bool active) =>
          ReactionBurst(active: active, child: const Text('like'));

      await tester.pumpWidget(_host(build(false)));
      await tester.pumpWidget(_host(build(true)));
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        find.descendant(
          of: find.byType(ReactionBurst),
          matching: find.byType(CustomPaint),
        ),
        findsWidgets,
      );
      // Let the burst finish so the controller is disposed cleanly.
      await tester.pumpAndSettle();
    });

    testWidgets('is skipped under reduced motion', (tester) async {
      Widget build(bool active) => _host(
        ReactionBurst(active: active, child: const Text('like')),
        reduceMotion: true,
      );

      await tester.pumpWidget(build(false));
      await tester.pumpWidget(build(true));
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        find.descendant(
          of: find.byType(ReactionBurst),
          matching: find.byType(CustomPaint),
        ),
        findsNothing,
      );
    });
  });

  group('SkeletonShimmer', () {
    testWidgets('renders static and without ticker under reduced motion', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(const SkeletonShimmer(width: 80, height: 12), reduceMotion: true),
      );
      expect(find.byType(SkeletonShimmer), findsOneWidget);
      // A static skeleton settles immediately (no endless animation).
      await tester.pumpAndSettle();
    });

    testWidgets('animates when motion is allowed and disposes cleanly', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(const SkeletonShimmer(width: 80, height: 12)),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(SkeletonShimmer), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('StaggeredReveal', () {
    testWidgets('shows child immediately under reduced motion', (tester) async {
      await tester.pumpWidget(
        _host(
          const StaggeredReveal(index: 3, child: Text('hero')),
          reduceMotion: true,
        ),
      );
      final opacity = tester.widget<FadeTransition>(
        find.descendant(
          of: find.byType(StaggeredReveal),
          matching: find.byType(FadeTransition),
        ),
      );
      expect(opacity.opacity.value, 1.0);
    });

    testWidgets('fades in once after mount', (tester) async {
      await tester.pumpWidget(
        _host(const StaggeredReveal(child: Text('hero'))),
      );
      await tester.pumpAndSettle();
      expect(find.text('hero'), findsOneWidget);
    });
  });

  group('FloatingHeart', () {
    testWidgets('calls onDone after its animation completes', (tester) async {
      var done = false;
      await tester.pumpWidget(
        _host(
          FloatingHeart(
            heart: const FloatingHeartData(id: 1, left: 0.5, color: Colors.red),
            onDone: () => done = true,
          ),
        ),
      );
      expect(done, isFalse);
      await tester.pumpAndSettle();
      expect(done, isTrue);
    });
  });
}
