import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/debug/debug_showcase_repository.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/theme/theme_provider.dart';
import 'package:postgram/core/widgets/app_logo.dart';

/// Debug-only list of every routed screen in the app. Open it from
/// Settings → "Debug: all screens" (only shown when `kDebugMode`).
/// Routes with path parameters are opened with a default `test` parameter.
class ScreensGalleryScreen extends ConsumerStatefulWidget {
  const ScreensGalleryScreen({super.key});

  @override
  ConsumerState<ScreensGalleryScreen> createState() =>
      _ScreensGalleryScreenState();
}

class _ScreensGalleryScreenState extends ConsumerState<ScreensGalleryScreen> {
  bool _constrain360 = false;
  String _query = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openRoute(String path) async {
    await ref.read(debugShowcaseRepositoryProvider).recordRouteVisit(path);
    ref.invalidate(debugDiagnosticsProvider);
    if (!mounted) return;
    context.push(path);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final currentThemeSetting = ref.watch(themeControllerProvider);
    final diagnosticsAsync = ref.watch(debugDiagnosticsProvider);
    final allPaths = _collectPaths(GoRouter.of(context).configuration.routes)
      ..sort();
    final q = _query.trim().toLowerCase();
    final paths = q.isEmpty
        ? allPaths
        : allPaths.where((p) => p.toLowerCase().contains(q)).toList();

    Widget content = Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.bar,
        title: AppBarTitleWithLogo(
          child: Text('All screens (${paths.length}/${allPaths.length})'),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.refresh_rounded, color: palette.textPrimary),
            tooltip: 'Refresh diagnostics',
            onPressed: () => ref.invalidate(debugDiagnosticsProvider),
          ),
          // 360px width test toggle
          IconButton(
            icon: Icon(
              _constrain360 ? Icons.phone_android : Icons.phone_iphone_outlined,
              color: _constrain360 ? palette.brand : palette.textPrimary,
            ),
            tooltip: _constrain360
                ? 'Disable 360px width test'
                : 'Enable 360px width test',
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
      body: Column(
        children: [
          diagnosticsAsync.when(
            data: (diag) => Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: palette.surface,
                border: Border(bottom: BorderSide(color: palette.border)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    children: [
                      _DiagChip(
                        label: diag.isSignedIn
                            ? 'Auth: ${diag.email ?? diag.uid}'
                            : 'Auth: Signed out',
                        ok: diag.isSignedIn,
                      ),
                      _DiagChip(
                        label: diag.firestoreReachable
                            ? 'Firestore: Online'
                            : 'Firestore: Offline',
                        ok: diag.firestoreReachable,
                      ),
                      _DiagChip(
                        label: 'v${diag.systemStatus.latestVersion}',
                        ok: !diag.systemStatus.maintenanceMode,
                      ),
                    ],
                  ),
                  if (diag.recentRoutes.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          Text(
                            'Recent: ',
                            style: TextStyle(
                              color: palette.textSecondary,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          for (final r in diag.recentRoutes)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ActionChip(
                                label: Text(
                                  r,
                                  style: const TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 11,
                                  ),
                                ),
                                onPressed: () => _openRoute(r),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            loading: () => LinearProgressIndicator(
              minHeight: 2,
              color: palette.brand,
              backgroundColor: palette.surface,
            ),
            error: (_, __) => const SizedBox.shrink(),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: TextField(
              controller: _searchController,
              onChanged: (v) => setState(() => _query = v),
              style: TextStyle(color: palette.textPrimary, fontSize: 13.5),
              decoration: InputDecoration(
                hintText: 'Filter routes (e.g. /settings, /reels, /system)...',
                hintStyle: TextStyle(color: palette.textMuted, fontSize: 13),
                prefixIcon: Icon(Icons.search_rounded, color: palette.textMuted),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        icon: Icon(Icons.clear_rounded, color: palette.textMuted),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                      )
                    : null,
                filled: true,
                fillColor: palette.surface,
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: palette.border),
                ),
              ),
            ),
          ),
          Expanded(
            child: ListView.separated(
              itemCount: paths.length,
              separatorBuilder: (_, __) =>
                  Divider(height: 1, color: palette.border),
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
                  onTap: () => _openRoute(path),
                );
              },
            ),
          ),
        ],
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

class _DiagChip extends StatelessWidget {
  const _DiagChip({required this.label, required this.ok});

  final String label;
  final bool ok;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final color = ok ? palette.positive : palette.caution;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            ok ? Icons.check_circle_rounded : Icons.info_outline_rounded,
            size: 13,
            color: color,
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Route entry registered only in debug builds (see app_router.dart).
final debugScreenRoutes = <RouteBase>[
  GoRoute(
    path: '/dev/screens',
    builder: (context, state) => const ScreensGalleryScreen(),
  ),
];
