import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:postgram/core/config/app_constants.dart';

/// A GIF returned by the Postgram backend (GIPHY is proxied server-side, so
/// the provider key never reaches the app).
class GifResult {
  final String id;
  final String title;
  final String username;
  final String imageUrl;
  final String thumbnailUrl;
  final int width;
  final int height;

  const GifResult({
    required this.id,
    required this.title,
    required this.username,
    required this.imageUrl,
    required this.thumbnailUrl,
    required this.width,
    required this.height,
  });

  factory GifResult.fromJson(Map<String, dynamic> json) => GifResult(
        id: json['id'] as String? ?? '',
        title: json['title'] as String? ?? '',
        username: json['username'] as String? ?? '',
        imageUrl: json['imageUrl'] as String? ?? '',
        thumbnailUrl: json['thumbnailUrl'] as String? ?? '',
        width: (json['width'] as num?)?.toInt() ?? 0,
        height: (json['height'] as num?)?.toInt() ?? 0,
      );
}

class GifPage {
  final List<GifResult> gifs;
  final int total;
  final int nextOffset;

  const GifPage({
    required this.gifs,
    required this.total,
    required this.nextOffset,
  });

  bool get hasMore => nextOffset < total;
}

class GifRepositoryException implements Exception {
  final String message;
  const GifRepositoryException(this.message);

  @override
  String toString() => message;
}

class GifRepository {
  final http.Client _client;
  final FirebaseAuth _auth;
  final String _baseUrl;

  GifRepository({
    http.Client? client,
    FirebaseAuth? auth,
    String? baseUrl,
  })  : _client = client ?? http.Client(),
        _auth = auth ?? FirebaseAuth.instance,
        _baseUrl = baseUrl ?? AppConstants.postgramApiUrl;

  Future<GifPage> trending({int limit = 24, int offset = 0}) =>
      _get('/v1/gifs/trending', {'limit': '$limit', 'offset': '$offset'});

  Future<GifPage> search(String query, {int limit = 24, int offset = 0}) =>
      _get('/v1/gifs/search', {
        'q': query.trim(),
        'limit': '$limit',
        'offset': '$offset',
      });

  Future<GifPage> _get(String path, Map<String, String> params) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw const GifRepositoryException('Sign in to browse GIFs.');
    }
    final token = await user.getIdToken();
    final uri = Uri.parse('$_baseUrl$path').replace(queryParameters: params);

    final http.Response response;
    try {
      response = await _client
          .get(uri, headers: {'Authorization': 'Bearer $token'})
          .timeout(const Duration(seconds: 10));
    } catch (_) {
      throw const GifRepositoryException(
          'Could not reach GIF service. Check your connection.');
    }

    final body = _decode(response.body);
    if (response.statusCode != 200) {
      throw GifRepositoryException(
          body['error'] as String? ?? 'GIF service error (${response.statusCode}).');
    }

    final gifs = (body['gifs'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(GifResult.fromJson)
        .where((g) => g.imageUrl.isNotEmpty)
        .toList();
    return GifPage(
      gifs: gifs,
      total: (body['total'] as num?)?.toInt() ?? gifs.length,
      nextOffset: (body['nextOffset'] as num?)?.toInt() ?? gifs.length,
    );
  }

  Map<String, dynamic> _decode(String raw) {
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }
}
