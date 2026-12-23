import 'dart:convert';
import 'dart:io' show File;
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/services/storage/media_storage_config.dart';

enum MediaStorageProviderKind { cloudinary }

class MediaUploadResult {
  const MediaUploadResult({
    required this.url,
    required this.provider,
    this.thumbnailUrl,
    this.publicId,
  });

  final String url;
  final MediaStorageProviderKind provider;
  final String? thumbnailUrl;
  final String? publicId;
}

final mediaStorageServiceProvider = Provider<MediaStorageService>((ref) {
  return MediaStorageService();
});

/// All new media uploads go directly to Cloudinary. Cloudflare URL rewriting
/// remains available only for legacy media uploaded before this rule.
class MediaStorageService {
  const MediaStorageService({
    MediaCompressionService compression = const MediaCompressionService(),
  }) : _compression = compression;

  final MediaCompressionService _compression;

  Future<MediaStorageConfig> getConfig() => MediaStorageConfig.load();

  /// Uploads an image or GIF (Profile Photo, Cover, Story, Post, Chat Image) to
  /// Cloudinary. Compresses automatically unless [alreadyCompressed] is true.
  Future<MediaUploadResult> uploadImageBytes(
    Uint8List bytes, {
    required String folder,
    required String fileName,
    String contentType = 'image/jpeg',
    bool alreadyCompressed = false,
    int? maxBytes,
    void Function(double progress)? onProgress,
  }) async {
    Uint8List uploadBytes = bytes;
    String uploadName = fileName;
    if (!alreadyCompressed) {
      final compressed = await _compression.compressImageBytes(
        bytes,
        fileName: fileName,
        contentType: contentType,
        maxBytes: maxBytes,
      );
      uploadBytes = compressed.bytes;
      uploadName = compressed.fileName;
    } else if (maxBytes != null && bytes.length > maxBytes) {
      throw MediaSizeLimitException(
        mediaLabel: 'Image',
        maxBytes: maxBytes,
        actualBytes: bytes.length,
      );
    }

    final config = await getConfig();
    return _uploadToCloudinary(
      bytes: uploadBytes,
      folder: folder,
      fileName: uploadName,
      resourceType: 'image',
      config: config,
      uploadPreset: config.cloudinaryImagesPreset,
      onProgress: onProgress,
    );
  }

  Future<MediaUploadResult> uploadImageFile(
    File file, {
    required String folder,
    String? fileName,
    String contentType = 'image/jpeg',
    bool alreadyCompressed = false,
    int? maxBytes,
    void Function(double progress)? onProgress,
  }) async {
    final name =
        fileName ??
        '${DateTime.now().millisecondsSinceEpoch}_${file.uri.pathSegments.last}';
    if (!alreadyCompressed) {
      final compressed = await _compression.compressImageFile(
        file,
        fileName: name,
        contentType: contentType,
        maxBytes: maxBytes,
      );
      return uploadImageBytes(
        compressed.bytes,
        folder: folder,
        fileName: compressed.fileName,
        contentType: compressed.contentType,
        alreadyCompressed: true,
        maxBytes: maxBytes,
        onProgress: onProgress,
      );
    }
    final bytes = await file.readAsBytes();
    return uploadImageBytes(
      bytes,
      folder: folder,
      fileName: name,
      contentType: contentType,
      alreadyCompressed: true,
      maxBytes: maxBytes,
      onProgress: onProgress,
    );
  }

  /// Uploads an audio file / voice note to Cloudinary. Audio is already an
  /// encoded (compressed) format, so only the size cap is enforced.
  Future<MediaUploadResult> uploadAudioBytes(
    Uint8List bytes, {
    required String folder,
    required String fileName,
    String contentType = 'audio/mp4',
    int? maxBytes,
    void Function(double progress)? onProgress,
  }) async {
    if (maxBytes != null && bytes.length > maxBytes) {
      throw MediaSizeLimitException(
        mediaLabel: 'Audio',
        maxBytes: maxBytes,
        actualBytes: bytes.length,
      );
    }
    final config = await getConfig();
    return _uploadToCloudinary(
      bytes: bytes,
      folder: folder,
      fileName: fileName,
      resourceType: 'video', // Cloudinary handles audio under 'video'.
      config: config,
      uploadPreset: config.cloudinaryMediaPreset,
      onProgress: onProgress,
    );
  }

  Future<MediaUploadResult> uploadAudioFile(
    File file, {
    required String folder,
    String? fileName,
    String contentType = 'audio/mp4',
    int? maxBytes,
    void Function(double progress)? onProgress,
  }) async {
    final bytes = await file.readAsBytes();
    final name =
        fileName ??
        '${DateTime.now().millisecondsSinceEpoch}_${file.uri.pathSegments.last}';
    return uploadAudioBytes(
      bytes,
      folder: folder,
      fileName: name,
      contentType: contentType,
      maxBytes: maxBytes,
      onProgress: onProgress,
    );
  }

  /// Uploads a video (Reels, Story Videos, Post Videos, Chat Videos) to
  /// Cloudinary. Compresses automatically unless [alreadyCompressed] is true.
  Future<MediaUploadResult> uploadVideoFile(
    File file, {
    required String folder,
    String? fileName,
    String contentType = 'video/mp4',
    bool alreadyCompressed = false,
    int? maxBytes,
    void Function(double progress)? onProgress,
  }) async {
    final name =
        fileName ??
        '${DateTime.now().millisecondsSinceEpoch}_${file.uri.pathSegments.last}';
    if (!alreadyCompressed) {
      final compressed = await _compression.compressVideoFile(
        file,
        fileName: name,
        contentType: contentType,
        maxBytes: maxBytes,
      );
      return uploadVideoBytes(
        compressed.bytes,
        folder: folder,
        fileName: compressed.fileName,
        contentType: compressed.contentType,
        alreadyCompressed: true,
        maxBytes: maxBytes,
        onProgress: onProgress,
      );
    }
    final bytes = await file.readAsBytes();
    return uploadVideoBytes(
      bytes,
      folder: folder,
      fileName: name,
      contentType: contentType,
      alreadyCompressed: true,
      maxBytes: maxBytes,
      onProgress: onProgress,
    );
  }

  Future<MediaUploadResult> uploadVideoBytes(
    Uint8List bytes, {
    required String folder,
    required String fileName,
    String contentType = 'video/mp4',
    bool alreadyCompressed = false,
    int? maxBytes,
    void Function(double progress)? onProgress,
  }) async {
    Uint8List uploadBytes = bytes;
    String uploadName = fileName;
    if (!alreadyCompressed) {
      final compressed = await _compression.compressVideoBytes(
        bytes,
        fileName: fileName,
        contentType: contentType,
        maxBytes: maxBytes,
      );
      uploadBytes = compressed.bytes;
      uploadName = compressed.fileName;
    } else if (maxBytes != null && bytes.length > maxBytes) {
      throw MediaSizeLimitException(
        mediaLabel: 'Video',
        maxBytes: maxBytes,
        actualBytes: bytes.length,
      );
    }

    final config = await getConfig();
    return _uploadToCloudinary(
      bytes: uploadBytes,
      folder: folder,
      fileName: uploadName,
      resourceType: 'video',
      config: config,
      uploadPreset: folder.startsWith('reels')
          ? config.cloudinaryReelsPreset
          : config.cloudinaryMediaPreset,
      onProgress: onProgress,
    );
  }

  /// Uploads a document or generic file to Cloudinary (`raw` resource type).
  /// Compresses automatically unless [alreadyCompressed] is true.
  Future<MediaUploadResult> uploadDocumentBytes(
    Uint8List bytes, {
    required String folder,
    required String fileName,
    String contentType = 'application/octet-stream',
    bool alreadyCompressed = false,
    int? maxBytes,
    void Function(double progress)? onProgress,
  }) async {
    Uint8List uploadBytes = bytes;
    String uploadName = fileName;
    if (!alreadyCompressed) {
      final compressed = await _compression.compressDocumentBytes(
        bytes,
        fileName: fileName,
        contentType: contentType,
        maxBytes: maxBytes,
      );
      uploadBytes = compressed.bytes;
      uploadName = compressed.fileName;
    } else if (maxBytes != null && bytes.length > maxBytes) {
      throw MediaSizeLimitException(
        mediaLabel: 'Document',
        maxBytes: maxBytes,
        actualBytes: bytes.length,
      );
    }

    final config = await getConfig();
    return _uploadToCloudinary(
      bytes: uploadBytes,
      folder: folder,
      fileName: uploadName,
      resourceType: 'raw',
      config: config,
      uploadPreset: config.cloudinaryMediaPreset,
      onProgress: onProgress,
    );
  }

  Future<MediaUploadResult> uploadDocumentFile(
    File file, {
    required String folder,
    String? fileName,
    String contentType = 'application/octet-stream',
    bool alreadyCompressed = false,
    int? maxBytes,
    void Function(double progress)? onProgress,
  }) async {
    final name =
        fileName ??
        '${DateTime.now().millisecondsSinceEpoch}_${file.uri.pathSegments.last}';
    if (!alreadyCompressed) {
      final compressed = await _compression.compressDocumentFile(
        file,
        fileName: name,
        contentType: contentType,
        maxBytes: maxBytes,
      );
      return uploadDocumentBytes(
        compressed.bytes,
        folder: folder,
        fileName: compressed.fileName,
        contentType: compressed.contentType,
        alreadyCompressed: true,
        maxBytes: maxBytes,
        onProgress: onProgress,
      );
    }
    final bytes = await file.readAsBytes();
    return uploadDocumentBytes(
      bytes,
      folder: folder,
      fileName: name,
      contentType: contentType,
      alreadyCompressed: true,
      maxBytes: maxBytes,
      onProgress: onProgress,
    );
  }

  // ── CDN Transformation Helpers ──────────────────────────────────────────

  /// Injects Cloudinary auto-format, auto-quality, and width resizing when
  /// [url] is a Cloudinary image URL; returns [url] unchanged otherwise.
  static String optimizedImageUrl(
    String url, {
    int width = 1080,
    String quality = 'auto',
    String format = 'auto',
  }) {
    if (!url.contains('res.cloudinary.com') ||
        !url.contains('/image/upload/')) {
      return url;
    }
    return url.replaceFirst(
      '/image/upload/',
      '/image/upload/f_$format,q_$quality,w_$width,c_limit/',
    );
  }

  /// Rewrites legacy R2 URLs to the configured Cloudflare CDN domain when
  /// [cloudflareCdnBaseUrl] is set, and optimizes Cloudinary image URLs.
  static String cdnUrl(
    String url, {
    MediaStorageConfig? config,
    int imageWidth = 1080,
  }) {
    if (url.contains('res.cloudinary.com') && url.contains('/image/upload/')) {
      return optimizedImageUrl(url, width: imageWidth);
    }
    final resolvedConfig = config ?? MediaStorageConfig.fromEnvironment();
    final cdnBase = resolvedConfig.cloudflareCdnBaseUrl.trim().replaceFirst(
      RegExp(r'/+$'),
      '',
    );
    final r2Base = resolvedConfig.r2PublicBaseUrl.trim().replaceFirst(
      RegExp(r'/+$'),
      '',
    );
    if (cdnBase.isNotEmpty && r2Base.isNotEmpty && url.startsWith(r2Base)) {
      return '$cdnBase${url.substring(r2Base.length)}';
    }
    return url;
  }

  /// Derives an automatic JPG thumbnail URL from a Cloudinary video URL.
  static String? videoThumbnailUrl(String videoUrl, {int width = 720}) {
    if (!videoUrl.contains('res.cloudinary.com') ||
        !videoUrl.contains('/video/upload/')) {
      return null;
    }
    final withTransform = videoUrl.replaceFirst(
      '/video/upload/',
      '/video/upload/so_1,f_jpg,q_auto,w_$width/',
    );
    final dot = withTransform.lastIndexOf('.');
    if (dot > withTransform.lastIndexOf('/')) {
      return '${withTransform.substring(0, dot)}.jpg';
    }
    return '$withTransform.jpg';
  }

  /// Delivers an on-the-fly 720p, quality-optimized MP4 derivative of a
  /// Cloudinary video. This makes even previously uploaded full-resolution
  /// reels start playing fast without re-uploading anything. Non-Cloudinary
  /// URLs pass through unchanged.
  static String optimizedVideoUrl(String videoUrl) {
    if (!videoUrl.contains('res.cloudinary.com') ||
        !videoUrl.contains('/video/upload/')) {
      return videoUrl;
    }
    return videoUrl.replaceFirst(
      '/video/upload/',
      '/video/upload/w_720,c_scale,q_auto:eco,f_mp4/',
    );
  }

  // ── Provider Implementations ────────────────────────────────────────────

  Future<MediaUploadResult> _uploadToCloudinary({
    required Uint8List bytes,
    required String folder,
    required String fileName,
    required String resourceType,
    required MediaStorageConfig config,
    String? uploadPreset,
    void Function(double progress)? onProgress,
  }) async {
    if (config.cloudinaryCloudName.trim().isEmpty) {
      throw StateError('Cloudinary cloud name is not configured.');
    }
    final resolvedPreset = (uploadPreset?.trim().isNotEmpty ?? false)
        ? uploadPreset!.trim()
        : config.cloudinaryUploadPreset.trim();
    if (resolvedPreset.isEmpty) {
      throw StateError(
        'No Cloudinary upload preset configured for $resourceType',
      );
    }
    onProgress?.call(0.15);
    final uri = Uri.parse(
      'https://api.cloudinary.com/v1_1/${config.cloudinaryCloudName}/$resourceType/upload',
    );
    final request = http.MultipartRequest('POST', uri)
      ..fields['upload_preset'] = resolvedPreset
      ..fields['folder'] = folder
      ..files.add(
        http.MultipartFile.fromBytes('file', bytes, filename: fileName),
      );

    final timeout = resourceType == 'video'
        ? const Duration(minutes: 5)
        : const Duration(seconds: 60);
    final streamed = await request.send().timeout(timeout);
    onProgress?.call(0.85);
    final body = await streamed.stream.bytesToString();
    if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
      throw StateError('HTTP ${streamed.statusCode}: $body');
    }
    final decoded = jsonDecode(body);
    if (decoded is! Map || decoded['secure_url'] == null) {
      throw StateError('Invalid Cloudinary response');
    }
    final secureUrl = decoded['secure_url'].toString();
    onProgress?.call(1.0);
    return MediaUploadResult(
      url: secureUrl,
      publicId: decoded['public_id']?.toString(),
      thumbnailUrl: resourceType == 'video'
          ? videoThumbnailUrl(secureUrl)
          : optimizedImageUrl(secureUrl, width: 480),
      provider: MediaStorageProviderKind.cloudinary,
    );
  }
}
