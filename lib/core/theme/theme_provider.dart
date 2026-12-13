import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:postgram/core/theme/app_theme.dart';

/// User-selectable appearance setting persisted in shared_preferences.
enum AppearanceSetting {
  system('Follow system'),
  light('Light'),
  dark('Dark'),
  oled('True black (OLED)');

  final String label;
  const AppearanceSetting(this.label);
}

class ThemeController extends Notifier<AppearanceSetting> {
  static const _prefKey = 'postgram.appearance';
  int _revision = 0;
  Future<void> _pendingWrite = Future<void>.value();

  @override
  AppearanceSetting build() {
    _restore();
    return AppearanceSetting.light;
  }

  Future<void> _restore() async {
    final revision = _revision;
    final prefs = await SharedPreferences.getInstance();
    if (revision != _revision) return;
    final stored = prefs.getString(_prefKey);
    if (stored != null) {
      final match =
          AppearanceSetting.values.where((v) => v.name == stored).firstOrNull;
      if (match != null && match != state) {
        state = match;
      }
    }
  }

  Future<void> set(AppearanceSetting setting) async {
    _revision++;
    state = setting;
    _pendingWrite = _pendingWrite.catchError((Object _) {}).then((_) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, setting.name);
    });
    await _pendingWrite;
  }

  void setFromRemote(AppearanceSetting setting) {
    if (state != setting) {
      state = setting;
      set(setting);
    }
  }
}

final themeControllerProvider =
    NotifierProvider<ThemeController, AppearanceSetting>(ThemeController.new);

/// Accent Color controller persisted locally in shared_preferences.
class AccentColorNotifier extends Notifier<Color> {
  static const _prefKey = 'postgram.accent_color';
  int _revision = 0;
  Future<void> _pendingWrite = Future<void>.value();

  @override
  Color build() {
    _restore();
    return AppTheme.defaultAccent;
  }

  Future<void> _restore() async {
    final revision = _revision;
    final prefs = await SharedPreferences.getInstance();
    if (revision != _revision) return;
    final stored = prefs.getString(_prefKey);
    if (stored != null && stored.isNotEmpty) {
      final parsed = _parseColorHex(stored);
      if (parsed != null && parsed != state) {
        state = parsed;
      }
    }
  }

  Future<void> set(Color color) async {
    _revision++;
    state = color;
    final hexString = color.toARGB32().toRadixString(16).padLeft(8, '0');
    _pendingWrite = _pendingWrite.catchError((Object _) {}).then((_) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, hexString);
    });
    await _pendingWrite;
  }

  void setFromRemote(Color color) {
    if (state != color) {
      state = color;
      set(color);
    }
  }

  static Color? _parseColorHex(String hex) {
    final normalized = hex.startsWith('#') ? hex.substring(1) : hex;
    final value = int.tryParse(normalized, radix: 16);
    if (value == null) return null;
    return Color(normalized.length == 6 ? 0xFF000000 | value : value);
  }
}

final accentColorProvider =
    NotifierProvider<AccentColorNotifier, Color>(AccentColorNotifier.new);

/// Resolves the persisted setting into the concrete [ThemeMode] plus the
/// active [DesignMode] (which distinguishes OLED true-black from normal dark).
final themeModeProvider = Provider<ThemeMode>((ref) {
  final setting = ref.watch(themeControllerProvider);
  return switch (setting) {
    AppearanceSetting.system => ThemeMode.system,
    AppearanceSetting.light => ThemeMode.light,
    AppearanceSetting.dark || AppearanceSetting.oled => ThemeMode.dark,
  };
});

/// Reactively tracks the OS brightness so "follow system" stays live.
final platformBrightnessProvider = ChangeNotifierProvider<BrightnessNotifier>((
  ref,
) {
  return BrightnessNotifier();
});

class BrightnessNotifier extends ChangeNotifier with WidgetsBindingObserver {
  BrightnessNotifier() {
    _value = WidgetsBinding.instance.platformDispatcher.platformBrightness;
    WidgetsBinding.instance.addObserver(this);
  }

  late Brightness _value;
  Brightness get value => _value;

  @override
  void didChangePlatformBrightness() {
    final next = WidgetsBinding.instance.platformDispatcher.platformBrightness;
    if (next != _value) {
      _value = next;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}

final designModeProvider = Provider<DesignMode>((ref) {
  final setting = ref.watch(themeControllerProvider);
  if (setting == AppearanceSetting.light) return DesignMode.light;
  if (setting == AppearanceSetting.dark) return DesignMode.dark;
  if (setting == AppearanceSetting.oled) return DesignMode.oled;
  // System: resolve against the live platform brightness.
  return ref.watch(platformBrightnessProvider).value == Brightness.light
      ? DesignMode.light
      : DesignMode.dark;
});
