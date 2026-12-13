import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/theme/theme_provider.dart';
import 'package:postgram/core/widgets/app_logo.dart';

/// Debug-only list of every routed screen in the app. Open it from
/// Settings → "Debug: all screens" (only shown when `kDebugMode`).
/// Routes with path parameters are opened with the placeholder `test`.
class ScreensGalleryScreen extends ConsumerStatefulWidget {
  const ScreensGalleryScreen({super.key});

  @override
  ConsumerState<ScreensGalleryScreen> createState() =>
      _ScreensGalleryScreenState();
}

class _ScreensGalleryScreenState extends ConsumerState<ScreensGalleryScreen> {
  bool _constrain360 = false;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final currentThemeSetting = ref.watch(themeControllerProvider);
    final paths = _collectPaths(GoRouter.of(context).configuration.routes)
      ..sort();

    Widget content = Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.bar,
        title: AppBarTitleWithLogo(
          child: Text('All screens (${paths.length})'),
        ),
        actions: [
          // 360px width test toggle
          IconButton(
            icon: Icon(
              _constrain360 ? Icons.phone_android : Icons.phone_iphone_outlined,
              color: _constrain360 ? palette.brand : palette.textPrimary,
            ),
            tooltip: _constrain360 ? 'Disable 360px width test' : 'Enable 360px width test',
            onPressed: () => setState(() => _constrain360 = !_constrain360),
          ),
          // Theme mode selector
          PopupMenuButton<AppearanceSetting>(
            icon: Icon(Icons.brightness_6_rounded, color: palette.textPrimary),
            tooltip: 'Toggle Theme Mode',
            initialValue: currentThemeSetting,
            onSelected: (setting) {
              ref.read(themeControllerProvider.notifier).set(setting);
            },
            itemBuilder: (context) => AppearanceSetting.values
                .map((setting) => PopupMenuItem(
                      value: setting,
                      child: Text(setting.label),
                    ))
                .toList(),
          ),
        ],
      ),
      body: ListView.separated(
        itemCount: paths.length,
        separatorBuilder: (_, __) => Divider(height: 1, color: palette.border),
        itemBuilder: (context, index) {
          final path = paths[index];
          return ListTile(
            dense: true,
            title: Text(
              path,
              style: TextStyle(
                color: palette.textPrimary,
                fontFamily: 'monospace',
                fontSize: 13,
              ),
            ),
            trailing: Icon(Icons.chevron_right, color: palette.textMuted),
            onTap: () => context.push(path),
          );
        },
      ),
    );

    if (_constrain360) {
      return Container(
        color: palette.background,
        alignment: Alignment.center,
        child: SizedBox(
          width: 360,
          child: ClipRect(
            child: Material(
              elevation: 8,
              child: content,
            ),
          ),
        ),
      );
    }

    return content;
  }

  static List<String> _collectPaths(List<RouteBase> routes,
      [String parent = '']) {
    final result = <String>[];
    for (final route in routes) {
      if (route is GoRoute) {
        final full = _join(parent, route.path);
        final openable = full
            .split('/')
            .map((s) => s.startsWith(':') ? 'test' : s)
            .join('/');
        if (openable != '/dev/screens') result.add(openable);
        result.addAll(_collectPaths(route.routes, full));
      }
    }
    return result.toSet().toList();
  }

  static String _join(String parent, String path) {
    if (path.startsWith('/')) return path;
    return parent.endsWith('/') ? '$parent$path' : '$parent/$path';
  }
}

/// Route entry registered only in debug builds (see app_router.dart).
final debugScreenRoutes = <RouteBase>[
  GoRoute(
    path: '/dev/screens',
    builder: (context, state) => const ScreensGalleryScreen(),
  ),
];
