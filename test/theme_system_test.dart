import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:postgram/core/theme/app_theme.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/theme/theme_provider.dart';
import 'package:postgram/core/widgets/postgram_ui_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('theme changes update shared surfaces and restore locally',
      (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: Consumer(builder: (context, ref, _) {
        return MaterialApp(
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: ref.watch(themeModeProvider),
          home: Builder(
              builder: (context) => Pk.page(
                    context: context,
                    title: 'Theme test',
                    children: const [PkCard(child: Text('Content'))],
                  )),
        );
      }),
    ));
    await container
        .read(themeControllerProvider.notifier)
        .set(AppearanceSetting.light);
    await tester.pumpAndSettle();
    var scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(scaffold.backgroundColor, Palette.light.background);
    await container
        .read(themeControllerProvider.notifier)
        .set(AppearanceSetting.dark);
    await tester.pumpAndSettle();
    scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(scaffold.backgroundColor, Palette.dark.background);
    expect(
        (await SharedPreferences.getInstance())
            .getString('postgram.appearance'),
        'dark');
  });

  testWidgets('system theme observes platform brightness changes',
      (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    final container = ProviderContainer();
    await container
        .read(themeControllerProvider.notifier)
        .set(AppearanceSetting.system);
    expect(container.read(designModeProvider), DesignMode.light);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pump(const Duration(milliseconds: 10));
    expect(container.read(designModeProvider), DesignMode.dark);
    await tester.pump(const Duration(milliseconds: 10));
    container.dispose();
    tester.platformDispatcher.clearPlatformBrightnessTestValue();
    await tester.pump(const Duration(milliseconds: 10));
  });

  testWidgets('ui kit cards and labels follow the active palette',
      (tester) async {
    Future<void> pump(Brightness brightness) async {
      await tester.pumpWidget(MaterialApp(
        theme: brightness == Brightness.dark ? AppTheme.darkTheme : AppTheme.lightTheme,
        home: Builder(
          builder: (context) => Scaffold(
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const PkCard(child: Text('Card body')),
                Text('Heading',
                    style: TextStyle(color: context.palette.textPrimary)),
                const SectionLabel('ACCOUNT'),
              ],
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
    }

    await pump(Brightness.light);
    var card = tester.widget<Container>(find
        .descendant(of: find.byType(PkCard), matching: find.byType(Container)).first);
    expect((card.decoration as BoxDecoration).color, Palette.light.card);
    expect(tester.widget<Text>(find.text('Heading')).style?.color,
        Palette.light.textPrimary);

    await pump(Brightness.dark);
    card = tester.widget<Container>(find
        .descendant(of: find.byType(PkCard), matching: find.byType(Container)).first);
    expect((card.decoration as BoxDecoration).color, Palette.dark.card);
    expect(tester.widget<Text>(find.text('Heading')).style?.color,
        Palette.dark.textPrimary);
  });
}
