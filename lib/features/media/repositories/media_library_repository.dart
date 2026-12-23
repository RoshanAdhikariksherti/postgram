import 'dart:async';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:postgram/core/services/storage/cloudinary_admin_client.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/services/storage/media_storage_service.dart';

enum MediaUploadStatus { uploading, complete, failed }

class MediaAsset {
  const MediaAsset({
    required this.path,
    required this.name,
    required this.url,
    required this.bytes,
    required this.contentType,
    required this.createdAt,
  });

  final String path;
  final String name;
  final String url;
  final int bytes;
  final String contentType;
  final DateTime createdAt;

  bool get isVideo => contentType.startsWith('video/');
}

class MediaAlbum {
  const MediaAlbum({
    required this.id,
    required this.name,
    required this.mediaPaths,
    required this.createdAt,
  });

  final String id;
  final String name;
  final List<String> mediaPaths;
  final DateTime createdAt;

  factory MediaAlbum.fromDocument(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    final createdAt = data['createdAt'];
    return MediaAlbum(
      id: doc.id,
      name: data['name'] as String? ?? 'Untitled album',
      mediaPaths: List<String>.from(data['mediaPaths'] as List? ?? []),
      createdAt: createdAt is Timestamp ? createdAt.toDate() : DateTime.now(),
    );
  }
}

class MediaLibraryRepository {
  MediaLibraryRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  static const _ownerRoots = [
    'user_media',
    'posts',
    'reels',
    'stories',
    'story_highlights',
    'avatars',
    'covers',
    'collections',
  ];

  Future<List<MediaAsset>> listAssets(String uid) async {
    final prefixes = _ownerRoots.map((root) => '$root/$uid').toList();
    final admin = await cloudinaryAdminClient();
    final assets = <CloudinaryAsset>[
      ...await admin.listAssetsByPrefixes(prefixes, resourceType: 'image'),
      ...await admin.listAssetsByPrefixes(prefixes, resourceType: 'video'),
    ];
    final items =
        assets
            .map(
              (a) => MediaAsset(
                path: a.publicId,
                name: a.publicId.split('/').last,
                url: a.url,
                bytes: a.bytes,
                contentType: a.isVideo
                    ? 'video/mp4'
                    : _contentTypeFromName(a.publicId) ?? 'image/jpeg',
                createdAt:
                    a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0),
              ),
            )
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return items;
  }

  Stream<List<MediaAlbum>> watchAlbums(String uid) {
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('media_albums')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map(MediaAlbum.fromDocument).toList());
  }

  Future<void> createAlbum(String uid, String name, List<String> mediaPaths) {
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('media_albums')
        .add({
          'name': name.trim(),
          'mediaPaths': mediaPaths,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
  }

  Future<void> deleteAsset(String uid, String path) async {
    if (!path.startsWith('user_media/$uid/')) {
      throw StateError(
        'Only standalone media-library uploads can be deleted here.',
      );
    }
    final admin = await cloudinaryAdminClient();
    // [path] is a Cloudinary public id; try image then video.
    final deleted = await admin.deleteByPublicId(path, resourceType: 'image');
    if (deleted) return;
    await admin.deleteByPublicId(path, resourceType: 'video');
  }

  Future<List<MediaAsset>> largeVideoFiles(
    String uid, {
    int minimumBytes = 50 * 1024 * 1024,
  }) async {
    final assets = await listAssets(uid);
    return assets
        .where(
          (asset) =>
              asset.isVideo &&
              asset.path.startsWith('user_media/$uid/') &&
              asset.bytes >= minimumBytes,
        )
        .toList()
      ..sort((a, b) => b.bytes.compareTo(a.bytes));
  }
}

class MediaUploadItem extends ChangeNotifier {
  MediaUploadItem({
    required this.ownerUid,
    required this.file,
    required this.fileName,
  }) : id = fileName;

  final String id;
  final String ownerUid;
  final XFile file;
  final String fileName;
  MediaUploadStatus status = MediaUploadStatus.uploading;
  double progress = 0;
  int bytes = 0;
  String? error;

  String get name => file.name;

  Future<void> start() async {
    try {
      status = MediaUploadStatus.uploading;
      progress = 0;
      error = null;
      notifyListeners();
      bytes = await file.length();
      final contentType =
          file.mimeType ??
          _contentTypeFromName(file.name) ??
          'application/octet-stream';
      final data = await file.readAsBytes();
      final storage = MediaStorageService();
      void onProgress(double value) {
        progress = value;
        notifyListeners();
      }

      if (contentType.startsWith('video/')) {
        await storage.uploadVideoBytes(
          data,
          folder: 'user_media/$ownerUid',
          fileName: fileName,
          contentType: contentType,
          maxBytes: MediaSizeLimits.postMaxVideoBytes,
          onProgress: onProgress,
        );
      } else if (contentType.startsWith('audio/')) {
        await storage.uploadAudioBytes(
          data,
          folder: 'user_media/$ownerUid',
          fileName: fileName,
          contentType: contentType,
          maxBytes: MediaSizeLimits.libraryMaxAudioBytes,
          onProgress: onProgress,
        );
      } else {
        await storage.uploadImageBytes(
          data,
          folder: 'user_media/$ownerUid',
          fileName: fileName,
          contentType: contentType,
          maxBytes: MediaSizeLimits.postMaxImageBytes,
          onProgress: onProgress,
        );
      }
      progress = 1;
      status = MediaUploadStatus.complete;
      notifyListeners();
    } catch (exception) {
      error = exception.toString();
      status = MediaUploadStatus.failed;
      notifyListeners();
    }
  }
}

class MediaUploadQueue extends ChangeNotifier {
  MediaUploadQueue._();
  static final instance = MediaUploadQueue._();

  final List<MediaUploadItem> _items = [];
  List<MediaUploadItem> itemsFor(String uid) =>
      List.unmodifiable(_items.where((item) => item.ownerUid == uid));

  int countFor(String uid, MediaUploadStatus status) => _items
      .where((item) => item.ownerUid == uid && item.status == status)
      .length;

  void addFiles(String uid, List<XFile> files) {
    for (final file in files) {
      final safeName = file.name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
      final item = MediaUploadItem(
        ownerUid: uid,
        file: file,
        fileName: safeName,
      );
      item.addListener(notifyListeners);
      _items.insert(0, item);
      unawaited(item.start());
    }
    notifyListeners();
  }

  Future<void> retry(MediaUploadItem item) async {
    await item.start();
  }

  void clearFinished(String uid) {
    _items.removeWhere(
      (item) =>
          item.ownerUid == uid && item.status == MediaUploadStatus.complete,
    );
    notifyListeners();
  }
}

String? _contentTypeFromName(String name) {
  final extension = name.split('.').last.toLowerCase();
  const videoExtensions = {'mp4', 'mov', 'm4v', 'webm', 'avi', 'mkv'};
  if (videoExtensions.contains(extension)) {
    return switch (extension) {
      'mov' => 'video/quicktime',
      'webm' => 'video/webm',
      'avi' => 'video/x-msvideo',
      'mkv' => 'video/x-matroska',
      _ => 'video/mp4',
    };
  }
  const imageTypes = {
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'png': 'image/png',
    'gif': 'image/gif',
    'webp': 'image/webp',
    'heic': 'image/heic',
    'heif': 'image/heif',
  };
  return imageTypes[extension];
}

String formatMediaBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  final kib = bytes / 1024;
  if (kib < 1024) return '${kib.toStringAsFixed(1)} KB';
  final mib = kib / 1024;
  if (mib < 1024) return '${mib.toStringAsFixed(1)} MB';
  return '${(mib / 1024).toStringAsFixed(2)} GB';
}

int safeUploadPercent(double progress) =>
    math.max(0, math.min(100, (progress * 100).round()));

String mediaAssetCategory(MediaAsset asset) =>
    asset.path.startsWith('stories/') ||
        asset.path.startsWith('story_highlights/')
    ? 'Stories'
    : asset.path.startsWith('reels/')
    ? 'Reels'
    : asset.isVideo
    ? 'Videos'
    : 'Photos';
