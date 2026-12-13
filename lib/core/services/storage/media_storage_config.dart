import 'package:shared_preferences/shared_preferences.dart';

/// Configuration for Cloudinary uploads and legacy media URL delivery.
///
/// Every new image, audio file, and video is uploaded to Cloudinary. The
/// Cloudflare values are read-only and only rewrite URLs for older R2 assets.
class MediaStorageConfig {
  const MediaStorageConfig({
    required this.cloudinaryCloudName,
    this.cloudinaryUploadPreset = '',
    this.cloudinaryImagesPreset = _defaultImagesPreset,
    this.cloudinaryMediaPreset = _defaultMediaPreset,
    this.cloudinaryReelsPreset = _defaultReelsPreset,
    this.r2PublicBaseUrl = '',
    this.cloudflareCdnBaseUrl = '',
  });

  /// **Must NOT** be set on the client. Kept here only for server-side
  /// compatibility; any non-empty value on the client will be ignored.
  @Deprecated('Use server-side Cloudinary Admin API; do not store secret on client')
  final String cloudinaryApiSecret = '';

  /// Cloudinary API key. Kept for server-side compatibility only — do not
  /// rely on it from the client; uploads use upload presets instead.
  @Deprecated('Upload presets handle client uploads; key not needed on client')
  final String cloudinaryApiKey = '';

  final String cloudinaryCloudName;
  final String cloudinaryUploadPreset;
  final String cloudinaryImagesPreset;
  final String cloudinaryMediaPreset;
  final String cloudinaryReelsPreset;

  /// Read-only base URL retained to display media uploaded to legacy R2.
  final String r2PublicBaseUrl;

  /// Read-only CDN rewrite for media uploaded to legacy R2.
  final String cloudflareCdnBaseUrl;

  bool get isCloudinaryConfigured =>
      cloudinaryCloudName.trim().isNotEmpty &&
      (cloudinaryUploadPreset.trim().isNotEmpty ||
          cloudinaryImagesPreset.trim().isNotEmpty ||
          cloudinaryMediaPreset.trim().isNotEmpty ||
          cloudinaryReelsPreset.trim().isNotEmpty);

  bool get isCloudflareCdnConfigured => cloudflareCdnBaseUrl.trim().isNotEmpty;

  String get resolvedR2PublicBaseUrl {
    final cdn = cloudflareCdnBaseUrl.trim();
    if (cdn.isNotEmpty) return cdn.replaceFirst(RegExp(r'/+$'), '');
    return r2PublicBaseUrl.trim().replaceFirst(RegExp(r'/+$'), '');
  }

  static const _defaultCloudName = 'twxmydyo';
  static const _defaultImagesPreset = 'postgram_images';
  static const _defaultMediaPreset = 'postgram_media';
  static const _defaultReelsPreset = 'postgram_reels';

  static const _kCloudName = 'postgram_cloudinary_cloud_name';
  static const _kUploadPreset = 'postgram_cloudinary_upload_preset';
  static const _kImagesPreset = 'postgram_cloudinary_images_preset';
  static const _kMediaPreset = 'postgram_cloudinary_media_preset';
  static const _kReelsPreset = 'postgram_cloudinary_reels_preset';
  static const _kApiKey = 'postgram_cloudinary_api_key';
  static const _kApiSecret = 'postgram_cloudinary_api_secret';
  static const _kR2PublicBase = 'postgram_r2_public_base_url';
  static const _kCloudflareCdnBase = 'postgram_cloudflare_cdn_base_url';

  static const String _envCloudName = String.fromEnvironment(
    'CLOUDINARY_CLOUD_NAME',
    defaultValue: _defaultCloudName,
  );
  static const String _envUploadPreset = String.fromEnvironment(
    'CLOUDINARY_UPLOAD_PRESET',
    defaultValue: '',
  );
  static const String _envImagesPreset = String.fromEnvironment(
    'CLOUDINARY_UPLOAD_PRESET_IMAGES',
    defaultValue: _defaultImagesPreset,
  );
  static const String _envMediaPreset = String.fromEnvironment(
    'CLOUDINARY_UPLOAD_PRESET_MEDIA',
    defaultValue: _defaultMediaPreset,
  );
  static const String _envReelsPreset = String.fromEnvironment(
    'CLOUDINARY_UPLOAD_PRESET_REELS',
    defaultValue: _defaultReelsPreset,
  );
  static const String _envApiKey = String.fromEnvironment(
    'CLOUDINARY_API_KEY',
    defaultValue: '',
  );
  static const String _envApiSecret = String.fromEnvironment(
    'CLOUDINARY_API_SECRET',
    defaultValue: '',
  );
  static const String _envR2PublicBase = String.fromEnvironment(
    'R2_PUBLIC_BASE_URL',
    defaultValue: '',
  );
  static const String _envCloudflareCdnBase = String.fromEnvironment(
    'CLOUDFLARE_CDN_BASE_URL',
    defaultValue: '',
  );

  static MediaStorageConfig fromEnvironment() => MediaStorageConfig(
    cloudinaryCloudName: _envCloudName,
    cloudinaryUploadPreset: _envUploadPreset,
    cloudinaryImagesPreset: _envImagesPreset,
    cloudinaryMediaPreset: _envMediaPreset,
    cloudinaryReelsPreset: _envReelsPreset,
    r2PublicBaseUrl: _envR2PublicBase,
    cloudflareCdnBaseUrl: _envCloudflareCdnBase,
  );

  static Future<MediaStorageConfig> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return MediaStorageConfig(
        cloudinaryCloudName: (prefs.getString(_kCloudName) ?? _envCloudName)
            .trim(),
        cloudinaryUploadPreset:
            (prefs.getString(_kUploadPreset) ?? _envUploadPreset).trim(),
        cloudinaryImagesPreset:
            (prefs.getString(_kImagesPreset) ?? _envImagesPreset).trim(),
        cloudinaryMediaPreset:
            (prefs.getString(_kMediaPreset) ?? _envMediaPreset).trim(),
        cloudinaryReelsPreset:
            (prefs.getString(_kReelsPreset) ?? _envReelsPreset).trim(),
        r2PublicBaseUrl: (prefs.getString(_kR2PublicBase) ?? _envR2PublicBase)
            .trim(),
        cloudflareCdnBaseUrl:
            (prefs.getString(_kCloudflareCdnBase) ?? _envCloudflareCdnBase)
                .trim(),
      );
    } catch (_) {
      return fromEnvironment();
    }
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kCloudName, cloudinaryCloudName.trim());
    await prefs.setString(_kUploadPreset, cloudinaryUploadPreset.trim());
    await prefs.setString(_kImagesPreset, cloudinaryImagesPreset.trim());
    await prefs.setString(_kMediaPreset, cloudinaryMediaPreset.trim());
    await prefs.setString(_kReelsPreset, cloudinaryReelsPreset.trim());
    await prefs.setString(_kR2PublicBase, r2PublicBaseUrl.trim());
    await prefs.setString(_kCloudflareCdnBase, cloudflareCdnBaseUrl.trim());
  }
}
