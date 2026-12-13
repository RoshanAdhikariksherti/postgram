import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// A third-party service the user connected to their account.
@immutable
class ConnectedApp {
  const ConnectedApp({
    required this.id,
    required this.name,
    required this.connectedAt,
    this.scopes = const <String>[],
    this.accountLabel,
  });

  final String id;
  final String name;
  final DateTime connectedAt;
  final List<String> scopes;
  final String? accountLabel;

  factory ConnectedApp.fromMap(Map<String, dynamic> map) {
    return ConnectedApp(
      id: (map['id'] ?? map['appId'] ?? '').toString(),
      name: (map['name'] ?? map['appName'] ?? '').toString(),
      connectedAt: _parseDate(map['connectedAt']),
      scopes: (map['scopes'] is List)
          ? (map['scopes'] as List).map((e) => e.toString()).toList()
          : <String>[],
      accountLabel: map['accountLabel']?.toString(),
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'connectedAt': connectedAt.toIso8601String(),
        'scopes': scopes,
        if (accountLabel != null) 'accountLabel': accountLabel,
      };
}

/// A device the user chose to trust (skips 2FA prompts).
@immutable
class TrustedDevice {
  const TrustedDevice({
    required this.id,
    required this.deviceName,
    required this.trustedAt,
    this.lastUsedAt,
    this.location,
  });

  final String id;
  final String deviceName;
  final DateTime trustedAt;
  final DateTime? lastUsedAt;
  final String? location;

  factory TrustedDevice.fromMap(Map<String, dynamic> map) {
    return TrustedDevice(
      id: (map['id'] ?? '').toString(),
      deviceName: (map['deviceName'] ?? map['name'] ?? 'Unknown device').toString(),
      trustedAt: _parseDate(map['trustedAt']),
      lastUsedAt:
          map['lastUsedAt'] == null ? null : _parseDate(map['lastUsedAt']),
      location: map['location']?.toString(),
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'deviceName': deviceName,
        'trustedAt': trustedAt.toIso8601String(),
        if (lastUsedAt != null) 'lastUsedAt': lastUsedAt!.toIso8601String(),
        if (location != null) 'location': location,
      };
}

DateTime _parseDate(Object? value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  final parsed = DateTime.tryParse(value?.toString() ?? '');
  return parsed ?? DateTime.now();
}

bool _bool(Object? value, bool fallback) {
  if (value is bool) return value;
  if (value is String) return value == 'true';
  return fallback;
}

double _double(Object? value, double fallback) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value) ?? fallback;
  return fallback;
}

/// The complete, persisted account settings document for a user.
///
/// Everything in here is stored in Firestore under
/// `users/{uid}/preferences/app` and is readable/writable only by the owner.
@immutable
class UserSettings {
  const UserSettings({
    // Appearance
    this.themeMode = 'light',
    this.accentColor = '#7C3AED',
    this.textScale = 1.0,
    this.boldText = false,
    this.reduceMotion = false,
    this.highContrast = false,
    this.reduceTransparency = false,
    this.screenReaderHints = true,
    this.captionsAlwaysOn = false,
    // Content
    this.autoplayVideos = true,
    this.showSensitiveContent = false,
    this.hideCommentCount = false,
    this.filterComments = true,
    // Privacy
    this.activityStatus = 'everyone',
    this.mentions = 'everyone',
    this.messages = 'everyone',
    this.allowTagging = true,
    this.storyDefaultAudience = 'everyone',
    // Language & region
    this.languageCode = 'en',
    this.regionCode = 'US',
    this.autoTranslate = false,
    this.translateTo = 'en',
    // Data usage
    this.autoDownloadMedia = true,
    this.lowDataMode = false,
    this.captionsSize = 'medium',
  });

  // Appearance
  final String themeMode;
  final String accentColor;
  final double textScale;
  final bool boldText;
  final bool reduceMotion;
  final bool highContrast;
  final bool reduceTransparency;
  final bool screenReaderHints;
  final bool captionsAlwaysOn;

  // Content
  final bool autoplayVideos;
  final bool showSensitiveContent;
  final bool hideCommentCount;
  final bool filterComments;

  // Privacy
  final String activityStatus;
  final String mentions;
  final String messages;
  final bool allowTagging;
  final String storyDefaultAudience;

  // Language & region
  final String languageCode;
  final String regionCode;
  final bool autoTranslate;
  final String translateTo;

  // Data usage
  final bool autoDownloadMedia;
  final bool lowDataMode;
  final String captionsSize;

  factory UserSettings.fromMap(Map<String, dynamic> map) {
    if (map.isEmpty) return const UserSettings();
    return UserSettings(
      themeMode: (map['themeMode'] ?? 'light').toString(),
      accentColor: (map['accentColor'] ?? '#7C3AED').toString(),
      textScale: _double(map['textScale'], 1.0).clamp(0.8, 1.4),
      boldText: _bool(map['boldText'], false),
      reduceMotion: _bool(map['reduceMotion'], false),
      highContrast: _bool(map['highContrast'], false),
      reduceTransparency: _bool(map['reduceTransparency'], false),
      screenReaderHints: _bool(map['screenReaderHints'], true),
      captionsAlwaysOn: _bool(map['captionsAlwaysOn'], false),
      autoplayVideos: _bool(map['autoplayVideos'], true),
      showSensitiveContent: _bool(map['showSensitiveContent'], false),
      hideCommentCount: _bool(map['hideCommentCount'], false),
      filterComments: _bool(map['filterComments'], true),
      activityStatus: (map['activityStatus'] ?? 'everyone').toString(),
      mentions: (map['mentions'] ?? 'everyone').toString(),
      messages: (map['messages'] ?? 'everyone').toString(),
      allowTagging: _bool(map['allowTagging'], true),
      storyDefaultAudience: (map['storyDefaultAudience'] ?? 'everyone').toString(),
      languageCode: (map['languageCode'] ?? 'en').toString(),
      regionCode: (map['regionCode'] ?? 'US').toString(),
      autoTranslate: _bool(map['autoTranslate'], false),
      translateTo: (map['translateTo'] ?? 'en').toString(),
      autoDownloadMedia: _bool(map['autoDownloadMedia'], true),
      lowDataMode: _bool(map['lowDataMode'], false),
      captionsSize: (map['captionsSize'] ?? 'medium').toString(),
    );
  }

  Map<String, dynamic> toMap() => {
        'themeMode': themeMode,
        'accentColor': accentColor,
        'textScale': textScale,
        'boldText': boldText,
        'reduceMotion': reduceMotion,
        'highContrast': highContrast,
        'reduceTransparency': reduceTransparency,
        'screenReaderHints': screenReaderHints,
        'captionsAlwaysOn': captionsAlwaysOn,
        'autoplayVideos': autoplayVideos,
        'showSensitiveContent': showSensitiveContent,
        'hideCommentCount': hideCommentCount,
        'filterComments': filterComments,
        'activityStatus': activityStatus,
        'mentions': mentions,
        'messages': messages,
        'allowTagging': allowTagging,
        'storyDefaultAudience': storyDefaultAudience,
        'languageCode': languageCode,
        'regionCode': regionCode,
        'autoTranslate': autoTranslate,
        'translateTo': translateTo,
        'autoDownloadMedia': autoDownloadMedia,
        'lowDataMode': lowDataMode,
        'captionsSize': captionsSize,
        'updatedAt': FieldValue.serverTimestamp(),
      };

  UserSettings copyWith({
    String? themeMode,
    String? accentColor,
    double? textScale,
    bool? boldText,
    bool? reduceMotion,
    bool? highContrast,
    bool? reduceTransparency,
    bool? screenReaderHints,
    bool? captionsAlwaysOn,
    bool? autoplayVideos,
    bool? showSensitiveContent,
    bool? hideCommentCount,
    bool? filterComments,
    String? activityStatus,
    String? mentions,
    String? messages,
    bool? allowTagging,
    String? storyDefaultAudience,
    String? languageCode,
    String? regionCode,
    bool? autoTranslate,
    String? translateTo,
    bool? autoDownloadMedia,
    bool? lowDataMode,
    String? captionsSize,
  }) {
    return UserSettings(
      themeMode: themeMode ?? this.themeMode,
      accentColor: accentColor ?? this.accentColor,
      textScale: textScale ?? this.textScale,
      boldText: boldText ?? this.boldText,
      reduceMotion: reduceMotion ?? this.reduceMotion,
      highContrast: highContrast ?? this.highContrast,
      reduceTransparency: reduceTransparency ?? this.reduceTransparency,
      screenReaderHints: screenReaderHints ?? this.screenReaderHints,
      captionsAlwaysOn: captionsAlwaysOn ?? this.captionsAlwaysOn,
      autoplayVideos: autoplayVideos ?? this.autoplayVideos,
      showSensitiveContent: showSensitiveContent ?? this.showSensitiveContent,
      hideCommentCount: hideCommentCount ?? this.hideCommentCount,
      filterComments: filterComments ?? this.filterComments,
      activityStatus: activityStatus ?? this.activityStatus,
      mentions: mentions ?? this.mentions,
      messages: messages ?? this.messages,
      allowTagging: allowTagging ?? this.allowTagging,
      storyDefaultAudience:
          storyDefaultAudience ?? this.storyDefaultAudience,
      languageCode: languageCode ?? this.languageCode,
      regionCode: regionCode ?? this.regionCode,
      autoTranslate: autoTranslate ?? this.autoTranslate,
      translateTo: translateTo ?? this.translateTo,
      autoDownloadMedia: autoDownloadMedia ?? this.autoDownloadMedia,
      lowDataMode: lowDataMode ?? this.lowDataMode,
      captionsSize: captionsSize ?? this.captionsSize,
    );
  }
}

/// Per-category push/in-app notification preferences.
///
/// Stored in `users/{uid}/preferences/notifications`.
@immutable
class NotificationSettings {
  const NotificationSettings({
    this.pushEnabled = true,
    this.inAppEnabled = true,
    this.notifyLikes = true,
    this.notifyComments = true,
    this.notifyFollows = true,
    this.notifyMentions = true,
    this.notifyMessages = true,
    this.notifyLive = true,
    this.notifyScheduled = true,
    this.notifyCreator = false,
    this.notifyDigest = false,
    this.quietHoursEnabled = false,
    this.quietStartHour = 22,
    this.quietEndHour = 7,
  });

  final bool pushEnabled;
  final bool inAppEnabled;
  final bool notifyLikes;
  final bool notifyComments;
  final bool notifyFollows;
  final bool notifyMentions;
  final bool notifyMessages;
  final bool notifyLive;
  final bool notifyScheduled;
  final bool notifyCreator;
  final bool notifyDigest;
  final bool quietHoursEnabled;
  final int quietStartHour;
  final int quietEndHour;

  factory NotificationSettings.fromMap(Map<String, dynamic> map) {
    if (map.isEmpty) return const NotificationSettings();
    return NotificationSettings(
      pushEnabled: _bool(map['pushEnabled'], true),
      inAppEnabled: _bool(map['inAppEnabled'], true),
      notifyLikes: _bool(map['notifyLikes'], true),
      notifyComments: _bool(map['notifyComments'], true),
      notifyFollows: _bool(map['notifyFollows'], true),
      notifyMentions: _bool(map['notifyMentions'], true),
      notifyMessages: _bool(map['notifyMessages'], true),
      notifyLive: _bool(map['notifyLive'], true),
      notifyScheduled: _bool(map['notifyScheduled'], true),
      notifyCreator: _bool(map['notifyCreator'], false),
      notifyDigest: _bool(map['notifyDigest'], false),
      quietHoursEnabled: _bool(map['quietHoursEnabled'], false),
      quietStartHour: (map['quietStartHour'] is num)
          ? (map['quietStartHour'] as num).toInt().clamp(0, 23)
          : 22,
      quietEndHour: (map['quietEndHour'] is num)
          ? (map['quietEndHour'] as num).toInt().clamp(0, 23)
          : 7,
    );
  }

  Map<String, dynamic> toMap() => {
        'pushEnabled': pushEnabled,
        'inAppEnabled': inAppEnabled,
        'notifyLikes': notifyLikes,
        'notifyComments': notifyComments,
        'notifyFollows': notifyFollows,
        'notifyMentions': notifyMentions,
        'notifyMessages': notifyMessages,
        'notifyLive': notifyLive,
        'notifyScheduled': notifyScheduled,
        'notifyCreator': notifyCreator,
        'notifyDigest': notifyDigest,
        'quietHoursEnabled': quietHoursEnabled,
        'quietStartHour': quietStartHour,
        'quietEndHour': quietEndHour,
        'updatedAt': FieldValue.serverTimestamp(),
      };

  NotificationSettings copyWith({
    bool? pushEnabled,
    bool? inAppEnabled,
    bool? notifyLikes,
    bool? notifyComments,
    bool? notifyFollows,
    bool? notifyMentions,
    bool? notifyMessages,
    bool? notifyLive,
    bool? notifyScheduled,
    bool? notifyCreator,
    bool? notifyDigest,
    bool? quietHoursEnabled,
    int? quietStartHour,
    int? quietEndHour,
  }) {
    return NotificationSettings(
      pushEnabled: pushEnabled ?? this.pushEnabled,
      inAppEnabled: inAppEnabled ?? this.inAppEnabled,
      notifyLikes: notifyLikes ?? this.notifyLikes,
      notifyComments: notifyComments ?? this.notifyComments,
      notifyFollows: notifyFollows ?? this.notifyFollows,
      notifyMentions: notifyMentions ?? this.notifyMentions,
      notifyMessages: notifyMessages ?? this.notifyMessages,
      notifyLive: notifyLive ?? this.notifyLive,
      notifyScheduled: notifyScheduled ?? this.notifyScheduled,
      notifyCreator: notifyCreator ?? this.notifyCreator,
      notifyDigest: notifyDigest ?? this.notifyDigest,
      quietHoursEnabled: quietHoursEnabled ?? this.quietHoursEnabled,
      quietStartHour: quietStartHour ?? this.quietStartHour,
      quietEndHour: quietEndHour ?? this.quietEndHour,
    );
  }

  /// True when the given notification type should be delivered right now.
  bool allows(String type) {
    if (!inAppEnabled) return false;
    switch (type) {
      case 'like':
        return notifyLikes;
      case 'comment':
        return notifyComments;
      case 'follow':
        return notifyFollows;
      case 'mention':
        return notifyMentions;
      case 'message':
        return notifyMessages;
      case 'live':
        return notifyLive;
      case 'scheduled':
        return notifyScheduled;
      case 'creator':
        return notifyCreator;
      default:
        return true;
    }
  }

  /// True when the current time falls inside the configured quiet window.
  bool get isQuietNow {
    if (!quietHoursEnabled) return false;
    final hour = DateTime.now().hour;
    if (quietStartHour == quietEndHour) return true;
    if (quietStartHour < quietEndHour) {
      return hour >= quietStartHour && hour < quietEndHour;
    }
    return hour >= quietStartHour || hour < quietEndHour;
  }
}
