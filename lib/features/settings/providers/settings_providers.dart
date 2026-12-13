import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/theme/theme_provider.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/settings/models/user_settings.dart';
import 'package:postgram/features/settings/repositories/settings_repository.dart';

/// Live view of the signed-in user's persisted settings document.
final userSettingsProvider = StreamProvider<UserSettings>((ref) {
  final auth = ref.watch(authStateProvider);
  final user = auth.valueOrNull;
  if (auth.isLoading || user == null) {
    return Stream<UserSettings>.value(const UserSettings());
  }
  return ref.watch(settingsRepositoryProvider).watchSettings();
});

/// Live view of the per-category notification preferences.
final notificationSettingsProvider =
    StreamProvider<NotificationSettings>((ref) {
  return ref.watch(settingsRepositoryProvider).watchNotificationSettings();
});

final blockedWordsProvider = StreamProvider<List<String>>((ref) {
  return ref.watch(settingsRepositoryProvider).watchBlockedWords();
});

final connectedAppsProvider = StreamProvider<List<ConnectedApp>>((ref) {
  return ref.watch(settingsRepositoryProvider).watchConnectedApps();
});

final trustedDevicesProvider = StreamProvider<List<TrustedDevice>>((ref) {
  return ref.watch(settingsRepositoryProvider).watchTrustedDevices();
});

final supportTicketsProvider = StreamProvider<List<SupportTicket>>((ref) {
  return ref.watch(settingsRepositoryProvider).watchSupportTickets();
});

/// Real account + storage facts, refreshed on demand.
final accountSnapshotProvider = FutureProvider<AccountSnapshot>((ref) {
  return ref.watch(settingsRepositoryProvider).loadAccountSnapshot();
});

final storageUsageProvider = FutureProvider<StorageUsageReport>((ref) {
  return ref.watch(settingsRepositoryProvider).loadStorageUsage();
});

/// Writes settings changes back to Firestore.
class SettingsController extends Notifier<void> {
  @override
  void build() {}

  SettingsRepository get _repository => ref.read(settingsRepositoryProvider);

  Future<void> update(Map<String, dynamic> patch) {
    return _repository.updateSettings(patch);
  }

  /// Applies the theme immediately on this device and syncs the account
  /// preference so the same mode is restored on the user's other devices.
  Future<bool> setTheme(AppearanceSetting setting) async {
    await ref.read(themeControllerProvider.notifier).set(setting);
    try {
      await _repository.updateSettings({'themeMode': setting.name});
      return true;
    } catch (_) {
      // The local preference is still saved when the account is offline or
      // unavailable; callers can surface that the cross-device sync failed.
      return false;
    }
  }

  /// Applies the accent colour immediately on this device and syncs to account.
  Future<bool> setAccentColor(dynamic color) async {
    if (color is! Color) return false;
    await ref.read(accentColorProvider.notifier).set(color);
    try {
      final hexString = color.toARGB32().toRadixString(16).padLeft(8, '0');
      await _repository.updateSettings({'accentColor': '#$hexString'});
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> save(UserSettings settings) {
    return _repository.saveSettings(settings);
  }

  Future<void> setNotificationFlag(String field, {bool? value, int? intValue}) {
    return _repository.setNotificationFlag(field,
        value: value, intValue: intValue);
  }

  Future<void> saveNotificationSettings(NotificationSettings settings) {
    return _repository.saveNotificationSettings(settings);
  }

  Future<void> saveBlockedWords(List<String> words) {
    return _repository.saveBlockedWords(words);
  }

  Future<void> saveConnectedApps(List<ConnectedApp> apps) {
    return _repository.saveConnectedApps(apps);
  }

  Future<void> saveTrustedDevices(List<TrustedDevice> devices) {
    return _repository.saveTrustedDevices(devices);
  }
}

final settingsControllerProvider =
    NotifierProvider<SettingsController, void>(SettingsController.new);
