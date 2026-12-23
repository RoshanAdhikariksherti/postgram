import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:postgram/core/network/app_back_button_dispatcher.dart';
import 'package:postgram/core/network/app_router.dart';
import 'package:postgram/core/services/permissions/app_permissions_service.dart';
import 'package:postgram/core/theme/app_theme.dart';
import 'package:postgram/core/theme/theme_provider.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/calls/repositories/call_settings_repository.dart';
import 'package:postgram/features/notifications/services/notification_service.dart';
import 'package:postgram/features/presence/services/presence_service.dart';
import 'package:postgram/features/posts/repositories/post_repository.dart';
import 'package:postgram/features/settings/models/user_settings.dart';
import 'package:postgram/features/settings/providers/settings_providers.dart';
import 'package:postgram/features/voice_calling/services/incoming_call_service.dart';

final _globalIncomingCallProvider =
    StreamProvider.autoDispose<Map<String, dynamic>?>((ref) {
      final user = ref.watch(authStateProvider).valueOrNull;
      if (user == null) return Stream.value(null);
      return FirebaseFirestore.instance
          .collection('calls')
          .where('participantUids', arrayContains: user.uid)
          .where('status', isEqualTo: 'ongoing')
          .snapshots()
          .map((snap) {
            final cutoff = DateTime.now().subtract(const Duration(seconds: 60));
            for (final doc in snap.docs) {
              final d = doc.data();
              if (d['callerUid'] == user.uid) continue;
              final rawStart = d['startedAt'];
              DateTime? startedAt;
              if (rawStart is Timestamp) {
                startedAt = rawStart.toDate();
              } else if (rawStart is String) {
                startedAt = DateTime.tryParse(rawStart);
              }
              if (startedAt != null && startedAt.isAfter(cutoff)) {
                return <String, dynamic>{'callId': doc.id, ...d};
              }
            }
            return null;
          });
    });

final Set<String> _globalHandledIncomingCallIds = <String>{};

class PostgramApp extends ConsumerStatefulWidget {
  const PostgramApp({super.key});

  @override
  ConsumerState<PostgramApp> createState() => _PostgramAppState();
}

class _PostgramAppState extends ConsumerState<PostgramApp> {
  final _backButtonDispatcher = AppBackButtonDispatcher();
  late final IncomingCallService _incomingCalls;
  late final PresenceService _presence;
  late final AppLifecycleListener _lifecycle;
  Timer? _scheduleTimer;

  /// Last route the user was on, persisted so the app can restore the exact
  /// screen after the OS kills and relaunches the process (no splash reload).
  static const _lastRouteKey = 'postgram_last_route';
  String? _lastPersistedRoute;

  void _persistCurrentRoute() {
    try {
      final uri =
          AppRouter.router.routerDelegate.currentConfiguration.uri.toString();
      final loggedIn = ref.read(authRepositoryProvider).currentUser != null;
      final publicStart = uri == '/' ||
          uri.startsWith('/login') ||
          uri.startsWith('/welcome') ||
          uri.startsWith('/onboarding');
      if (!loggedIn || uri.isEmpty || publicStart) return;
      if (_lastPersistedRoute == uri) return;
      _lastPersistedRoute = uri;
      unawaited(() async {
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(_lastRouteKey, uri);
        } catch (_) {}
      }());
    } catch (_) {
      // Router not ready yet; the next navigation will persist instead.
    }
  }

  @override
  void initState() {
    super.initState();
    AppRouter.router.routerDelegate.addListener(_persistCurrentRoute);
    _incomingCalls = IncomingCallService(AppRouter.router)..start();
    _presence = PresenceService(FirebaseFirestore.instance);
    _lifecycle = AppLifecycleListener(
      onResume: () {
        final uid = ref.read(authRepositoryProvider).currentUser?.uid;
        if (uid != null) unawaited(_presence.setOnline(uid));
      },
      onInactive: () => unawaited(_presence.setOffline()),
      onDetach: () => unawaited(_presence.setOffline()),
    );
    ref.listenManual<AsyncValue<User?>>(authStateProvider, (_, next) {
      final uid = next.valueOrNull?.uid;
      if (uid != null) {
        unawaited(_presence.setOnline(uid));
        unawaited(
          ref.read(callSettingsRepositoryProvider).ensureDefaultCallPolicy(),
        );
      } else {
        unawaited(_presence.setOffline());
      }
    }, fireImmediately: true);
    // Scheduled posts are published by the client once their time is reached.
    _scheduleTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => unawaited(_publishDueScheduledPosts()),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(AppPermissionsService.requestInitialPermissionsIfNeeded());
      unawaited(ref.read(notificationServiceProvider).start(AppRouter.router));
      unawaited(_publishDueScheduledPosts());
    });
  }

  Future<void> _publishDueScheduledPosts() async {
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null) return;
    try {
      await ref
          .read(postRepositoryProvider)
          .publishDueScheduledPosts(
            ownerUid: user.uid,
            ownerUsername: user.email?.split('@').first ?? 'user',
            ownerDisplayName: user.displayName ?? 'Postgram User',
            ownerPhotoUrl: user.photoURL,
          );
    } catch (_) {
      // Publishing scheduled posts must never break the app.
    }
  }

  @override
  void dispose() {
    AppRouter.router.routerDelegate.removeListener(_persistCurrentRoute);
    _lifecycle.dispose();
    _incomingCalls.dispose();
    _scheduleTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);
    final designMode = ref.watch(designModeProvider);
    final activeAccent = ref.watch(accentColorProvider);
    final settings = ref.watch(userSettingsProvider).valueOrNull;

    // Listen for incoming Firestore calls globally across ALL routes (not just
    // ShellRoute tabs) so calls arrive on Messages, Chat, Posts, Settings, etc.
    ref.listen<AsyncValue<Map<String, dynamic>?>>(_globalIncomingCallProvider, (
      _,
      next,
    ) {
      final call = next.valueOrNull;
      if (call == null) return;
      final callId = (call['callId'] ?? '').toString();
      final callerUid = (call['callerUid'] ?? '').toString();
      if (callId.isEmpty ||
          callerUid.isEmpty ||
          !_globalHandledIncomingCallIds.add(callId)) {
        return;
      }
      final isVideo = (call['type'] ?? 'video').toString() == 'video';
      AppRouter.router.push(
        '/calls/incoming',
        extra: {'callId': callId, 'callerUid': callerUid, 'video': isVideo},
      );
    });

    // Keep the local theme & accent controllers in sync with the persisted
    // account settings so choices apply seamlessly across all user devices.
    ref.listen<AsyncValue<UserSettings>>(userSettingsProvider, (_, next) {
      if (ref.read(authStateProvider).valueOrNull == null) return;
      final stored = next.valueOrNull;
      if (stored == null) return;

      final mode = stored.themeMode;
      if (mode.isNotEmpty) {
        final mapped = switch (mode) {
          'light' => AppearanceSetting.light,
          'dark' => AppearanceSetting.dark,
          'oled' => AppearanceSetting.oled,
          'system' => AppearanceSetting.system,
          _ => null,
        };
        if (mapped != null && ref.read(themeControllerProvider) != mapped) {
          ref.read(themeControllerProvider.notifier).setFromRemote(mapped);
        }
      }

      if (stored.accentColor.isNotEmpty) {
        final remoteAccent = _parseAccent(stored.accentColor);
        if (ref.read(accentColorProvider) != remoteAccent) {
          ref.read(accentColorProvider.notifier).setFromRemote(remoteAccent);
        }
      }
    });

    final accent = activeAccent;
    final textScale = (settings?.textScale ?? 1.0).clamp(0.8, 1.4);

    return MaterialApp.router(
      title: 'Postgram',
      restorationScopeId: 'postgram_root',
      debugShowCheckedModeBanner: false,
      routeInformationProvider: AppRouter.router.routeInformationProvider,
      routeInformationParser: AppRouter.router.routeInformationParser,
      routerDelegate: AppRouter.router.routerDelegate,
      backButtonDispatcher: _backButtonDispatcher,
      // One theme factory for all three modes; the accent the user picked in
      // Appearance is folded into light, dark and OLED so nothing else has to
      // patch the ThemeData afterwards.
      theme: AppTheme.build(DesignMode.light, accent: accent),
      darkTheme: AppTheme.build(
        designMode == DesignMode.oled ? DesignMode.oled : DesignMode.dark,
        accent: accent,
      ),
      themeMode: themeMode,
      themeAnimationDuration: const Duration(milliseconds: 220),
      themeAnimationCurve: Curves.easeOutCubic,
      locale:
          settings?.languageCode != null && settings!.languageCode.isNotEmpty
          ? Locale(settings.languageCode)
          : null,
      builder: (context, child) {
        final media = MediaQuery.of(context);
        // System chrome (status bar + nav bar icons) has to follow the theme
        // that is actually rendered, including "follow system" flips.
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: AppTheme.overlayStyleFor(Theme.of(context).brightness),
          child: MediaQuery(
            data: media.copyWith(
              textScaler: TextScaler.linear(textScale),
              boldText: settings?.boldText ?? false,
              disableAnimations: settings?.reduceMotion ?? false,
              highContrast: settings?.highContrast ?? false,
            ),
            child: child ?? const SizedBox.shrink(),
          ),
        );
      },
    );
  }

  static Color _parseAccent(String? hex) {
    if (hex == null || hex.isEmpty) return AppTheme.defaultAccent;
    final normalized = hex.startsWith('#') ? hex.substring(1) : hex;
    final value = int.tryParse(normalized, radix: 16);
    if (value == null) return AppTheme.defaultAccent;
    return Color(normalized.length == 6 ? 0xFF000000 | value : value);
  }
}
