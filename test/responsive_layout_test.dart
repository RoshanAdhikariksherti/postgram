import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:postgram/core/widgets/responsive_layout.dart';

void main() {
  testWidgets('uses mobile layout at phone widths', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(platform: TargetPlatform.android));

    expect(find.text('mobile'), findsOneWidget);
  });

  testWidgets('uses tablet layout for a wide Android device', (tester) async {
    tester.view.physicalSize = const Size(900, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(platform: TargetPlatform.android));

    expect(find.text('tablet'), findsOneWidget);
  });

  testWidgets('uses desktop layout only when enough width is available', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(platform: TargetPlatform.windows));

    expect(find.text('desktop'), findsOneWidget);
  });

  testWidgets('uses parent constraints rather than the wider viewport', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        home: Center(
          child: SizedBox(
            width: 900,
            child: ResponsiveLayout(
              mobile: Text('mobile'),
              tablet: Text('tablet'),
              desktop: Text('desktop'),
            ),
          ),
        ),
      ),
    );

    expect(find.text('tablet'), findsOneWidget);
  });
}

Widget _app({required TargetPlatform platform}) {
  return MaterialApp(
    theme: ThemeData(platform: platform),
    home: const ResponsiveLayout(
      mobile: Text('mobile'),
      tablet: Text('tablet'),
      desktop: Text('desktop'),
    ),
  );
}
