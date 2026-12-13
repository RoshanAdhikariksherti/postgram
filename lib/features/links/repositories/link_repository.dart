import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:postgram/core/config/app_constants.dart';

/// ============================================================================
/// LINK REPOSITORY
/// ============================================================================
///
/// Repository for managing user links in Postgram.
/// Handles Firebase Firestore operations for links.
///
/// ============================================================================

class LinkRepository {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  LinkRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  /// Collection name for links
  static const String _collectionName = 'user_links';

  /// Get the current user's links
  Future<List<UserLink>> getUserLinks() async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) {
        return [];
      }

      final query = _firestore
          .collection('users')
          .doc(userId)
          .collection(_collectionName)
          .orderBy('createdAt', descending: true);

      final snapshot = await query.get();
      return snapshot.docs.map((doc) => UserLink.fromFirestore(doc)).toList();
    } catch (e) {
      rethrow;
    }
  }

  /// Add a new link for the current user
  Future<UserLink> addLink(UserLink link) async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) {
        throw Exception('User not authenticated');
      }

      final docRef = _firestore
          .collection('users')
          .doc(userId)
          .collection(_collectionName)
          .doc();

      link.id = docRef.id;
      link.userId = userId;
      link.createdAt = DateTime.now();
      link.updatedAt = DateTime.now();

      await docRef.set(link.toFirestore());

      return link;
    } catch (e) {
      rethrow;
    }
  }

  /// Update an existing link
  Future<UserLink> updateLink(UserLink link) async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) {
        throw Exception('User not authenticated');
      }

      if (link.id == null) {
        throw Exception('Link ID is required for update');
      }

      link.updatedAt = DateTime.now();

      await _firestore
          .collection('users')
          .doc(userId)
          .collection(_collectionName)
          .doc(link.id)
          .update(link.toFirestore());

      return link;
    } catch (e) {
      rethrow;
    }
  }

  /// Remove a link
  Future<void> removeLink(String linkId) async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) {
        throw Exception('User not authenticated');
      }

      await _firestore
          .collection('users')
          .doc(userId)
          .collection(_collectionName)
          .doc(linkId)
          .delete();
    } catch (e) {
      rethrow;
    }
  }

  /// Check if a URL is valid
  bool isValidUrl(String url) {
    try {
      return Uri.tryParse(url)?.hasAbsolutePath ?? false;
    } catch (e) {
      return false;
    }
  }

  /// Fetches Open Graph metadata through the Postgram backend, which blocks
  /// private/loopback targets (SSRF). Falls back to a host-only preview when
  /// the backend or the target is unreachable.
  Future<LinkPreview> fetchLinkPreview(String url) async {
    final uri = Uri.tryParse(url);
    final host = uri?.host ?? url;
    final fallback = LinkPreview(
      url: url,
      title: host,
      description: null,
      imageUrl: null,
      domain: host,
    );
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) return fallback;

    try {
      final user = _auth.currentUser;
      if (user == null) return fallback;
      final token = await user.getIdToken();
      final endpoint = Uri.parse('${AppConstants.postgramApiUrl}/v1/link-preview')
          .replace(queryParameters: {'url': url});
      final response = await http
          .get(endpoint, headers: {'Authorization': 'Bearer $token'})
          .timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) return fallback;

      final json = jsonDecode(response.body);
      if (json is! Map<String, dynamic>) return fallback;
      String? str(Object? v) {
        final t = (v as String?)?.trim();
        return (t == null || t.isEmpty) ? null : t;
      }

      return LinkPreview(
        url: url,
        title: str(json['title']) ?? host,
        description: str(json['description']),
        imageUrl: str(json['imageUrl']),
        domain: str(json['domain']) ?? host,
      );
    } catch (_) {
      return fallback;
    }
  }
}

/// User link model
class UserLink {
  String? id;
  String? userId;
  String url;
  String? title;
  String? description;
  String? imageUrl;
  DateTime? createdAt;
  DateTime? updatedAt;
  bool isActive;

  UserLink({
    this.id,
    this.userId,
    required this.url,
    this.title,
    this.description,
    this.imageUrl,
    this.createdAt,
    this.updatedAt,
    this.isActive = true,
  });

  /// Create from Firestore document
  factory UserLink.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return UserLink(
      id: doc.id,
      userId: data['userId'] as String?,
      url: data['url'] as String? ?? '',
      title: data['title'] as String?,
      description: data['description'] as String?,
      imageUrl: data['imageUrl'] as String?,
      createdAt: data['createdAt'] != null
          ? (data['createdAt'] as Timestamp).toDate()
          : null,
      updatedAt: data['updatedAt'] != null
          ? (data['updatedAt'] as Timestamp).toDate()
          : null,
      isActive: data['isActive'] as bool? ?? true,
    );
  }

  /// Convert to Firestore document
  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'url': url,
      'title': title,
      'description': description,
      'imageUrl': imageUrl,
      'createdAt': createdAt != null
          ? Timestamp.fromDate(createdAt!)
          : FieldValue.serverTimestamp(),
      'updatedAt': updatedAt != null
          ? Timestamp.fromDate(updatedAt!)
          : FieldValue.serverTimestamp(),
      'isActive': isActive,
    };
  }

  /// Create a copy with updated values
  UserLink copyWith({
    String? id,
    String? userId,
    String? url,
    String? title,
    String? description,
    String? imageUrl,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? isActive,
  }) {
    return UserLink(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      url: url ?? this.url,
      title: title ?? this.title,
      description: description ?? this.description,
      imageUrl: imageUrl ?? this.imageUrl,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isActive: isActive ?? this.isActive,
    );
  }
}

/// Link preview model
class LinkPreview {
  final String url;
  final String? title;
  final String? description;
  final String? imageUrl;
  final String? domain;

  LinkPreview({
    required this.url,
    this.title,
    this.description,
    this.imageUrl,
    this.domain,
  });

  /// Create from UserLink
  factory LinkPreview.fromUserLink(UserLink link) {
    return LinkPreview(
      url: link.url,
      title: link.title,
      description: link.description,
      imageUrl: link.imageUrl,
      domain: link.url.contains('://')
          ? Uri.parse(link.url).host
          : link.url.split('/').first,
    );
  }
}
