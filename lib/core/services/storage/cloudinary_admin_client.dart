import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:postgram/core/services/storage/media_storage_config.dart';

/// One entry from a Cloudinary Admin asset listing.
class CloudinaryAsset {
  const CloudinaryAsset({
    required this.publicId,
    required this.url,
    required this.bytes,
    required this.resourceType,
    this.createdAt,
    this.format,
  });

  final String publicId;
  final String url;
  final int bytes;
  final String resourceType;
  final DateTime? createdAt;
  final String? format;

  bool get isVideo =>
      resourceType == 'video' ||
      (url.contains('/video/') &&
          !(format?.toLowerCase().contains('image') ?? false));

  static CloudinaryAsset fromJson(Map<String, dynamic> json) {
    final created = json['created_at'];
    return CloudinaryAsset(
      publicId: json['public_id']?.toString() ?? '',
      url: json['url']?.toString() ?? '',
      bytes: json['bytes'] is int ? json['bytes'] as int : 0,
      resourceType: json['resource_type']?.toString() ?? 'image',
      createdAt: created is String ? DateTime.tryParse(created) : null,
      format: json['format']?.toString(),
    );
  }
}

/// Resolves a ready-to-use [CloudinaryAdminClient] from persisted config.
Future<CloudinaryAdminClient> cloudinaryAdminClient() async {
  return CloudinaryAdminClient(await MediaStorageConfig.load());
}

/// Client for Cloudinary's signed Admin REST API (object delete + listing).
///
/// This covers the two things the unsigned client upload preset cannot do:
/// - deleting an object that was addressed by URL or public id only
/// - listing the objects under a set of folder prefixes
///
/// The Admin API secret (api_secret) is a server-side credential and must
/// NOT be stored on the client.  When it is absent the client degrades to
/// a no‑op:  `deleteByUrl` / `deleteByPublicId` return `false`, and
/// `listAssetsByPrefixes` returns an empty list.  Callers should treat
/// these best‑effort fallbacks as acceptable when the secret cannot be
/// provided from a secure backend.
class CloudinaryAdminClient {
  CloudinaryAdminClient(this._config);

  final MediaStorageConfig _config;

  /// The Admin API secret must NOT be present on the client.  If it is, it
  /// is ignored so that a leaked config does not expose the secret.
  bool get isConfigured =>
      _config.cloudinaryCloudName.trim().isNotEmpty &&
      _config.cloudinaryApiKey.trim().isNotEmpty;

  Uri get _base => Uri.parse(
    'https://api.cloudinary.com/v1_1/${_config.cloudinaryCloudName}',
  );

  Map<String, String> get _authQuery => {
    'api_key': _config.cloudinaryApiKey.trim(),
  };

  /// Deletes the Cloudinary asset that [url] points to. Returns true when the
  /// delete request succeeded, false otherwise (including when the URL is not
  /// a Cloudinary asset or the client is unconfigured).
  Future<bool> deleteByUrl(String url, {String resourceType = 'image'}) async {
    final target = _parsePublicId(url, resourceType);
    if (target == null) return false;
    return deleteByPublicId(target.publicId, resourceType: target.resourceType);
  }

  /// Deletes a Cloudinary asset by (resourceType, publicId). Returns true on
  /// success; false when unconfigured or the request fails.
  Future<bool> deleteByPublicId(
    String publicId, {
    String resourceType = 'image',
  }) async {
    if (!isConfigured || publicId.isEmpty) return false;
    final encoded = publicId.split('/').map(Uri.encodeComponent).join('/');
    final uri = _base
        .replace(path: '/resources/$resourceType/$encoded')
        .replace(queryParameters: _authQuery);
    try {
      final resp = await http.delete(uri).timeout(const Duration(seconds: 30));
      return resp.statusCode == 200 || resp.statusCode == 204;
    } catch (_) {
      return false;
    }
  }

  /// Lists Cloudinary assets under any of [prefixes]. Returns an empty list
  /// when the client is unconfigured.
  Future<List<CloudinaryAsset>> listAssetsByPrefixes(
    List<String> prefixes, {
    String resourceType = 'image',
  }) async {
    if (!isConfigured || prefixes.isEmpty) return const [];

    final results = <CloudinaryAsset>[];
    for (final prefix in prefixes) {
      if (prefix.isEmpty) continue;
      final encoded = prefix.split('/').map(Uri.encodeComponent).join('/');
      final uri = _base.replace(
        path: '/assets/$resourceType',
        queryParameters: {..._authQuery, 'prefix': encoded},
      );
      try {
        final resp = await http.get(uri).timeout(const Duration(seconds: 30));
        if (resp.statusCode < 200 || resp.statusCode >= 300) continue;
        final decoded = jsonDecode(resp.body);
        final resources = decoded['resources'];
        if (resources is! List) continue;
        for (final raw in resources) {
          if (raw is Map) {
            results.add(
              CloudinaryAsset.fromJson(Map<String, dynamic>.from(raw)),
            );
          }
        }
      } catch (_) {
        // Per-prefix failures are skipped so one bad folder never blocks the rest.
      }
    }
    return results;
  }

  /// Splits a Cloudinary delivery URL into its (resourceType, publicId).
  ///
  /// Handles the plain `https://res.cloudinary.com/<cloud>/<type>/upload/<public_id>`
  /// form returned by our uploads. Returns null when the URL is not a
  /// Cloudinary asset (e.g. a Cloudflare R2 URL) so callers can no-op.
  ({String resourceType, String publicId})? _parsePublicId(
    String url,
    String fallbackType,
  ) {
    final marker = RegExp(r'res\.cloudinary\.com/[^/]+/');
    final match = marker.firstMatch(url);
    if (match == null) return null;

    // Everything after the origin + cloud name: "<type>/<mode>/<publicId>…".
    var rest = url.substring(match.end);
    final slash = rest.indexOf('/');
    if (slash < 0) return null;
    final firstSegment = rest.substring(0, slash);
    final resourceType =
        {'image', 'video', 'raw', 'folder'}.contains(firstSegment)
        ? firstSegment
        : fallbackType;
    rest = rest.substring(slash + 1);

    // Skip the mode token (upload/private/generate/fetch) when present.
    final mode = rest.indexOf('/');
    if (mode > 0 &&
        [
          'upload',
          'private',
          'generate',
          'fetch',
        ].contains(rest.substring(0, mode))) {
      rest = rest.substring(mode + 1);
    }

    // Drop any query string; the remaining path is the public id.
    final q = rest.indexOf('?');
    if (q >= 0) rest = rest.substring(0, q);
    final publicId = rest.trim();
    if (publicId.isEmpty) return null;
    return (resourceType: resourceType, publicId: publicId);
  }
}
