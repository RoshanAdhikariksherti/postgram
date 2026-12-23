import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/services/storage/media_storage_service.dart';
import 'package:video_player/video_player.dart';
import 'package:postgram/features/reels/repositories/reel_repository.dart';
import 'package:postgram/features/reels/models/reel_model.dart';

/// Reel Service - Business logic for reels feature
class ReelService {
  final ReelRepository _reelRepository;
  final MediaStorageService _mediaStorage;

  ReelService([
    ReelRepository? reelRepository,
    MediaStorageService? mediaStorage,
  ]) : _reelRepository = reelRepository ?? ReelRepository(),
       _mediaStorage = mediaStorage ?? MediaStorageService();

  // ===========================================================================
  // REEL CREATION
  // ===========================================================================

  /// Create a new reel from a video file
  ///
  /// [videoBytes]/[thumbnailBytes] are the web path: browsers expose picked
  /// media as blob URLs instead of local files, so the bytes are read with the
  /// Fetch API and uploaded directly.
  Future<ReelModel> createReelFromFile({
    required File videoFile,
    Uint8List? videoBytes,
    String? videoName,
    File? thumbnailFile,
    Uint8List? thumbnailBytes,
    int? durationSeconds,
    String? title,
    String? caption,
    List<String>? hashtags,
    List<String>? mentions,
    String? musicId,
    String? musicName,
    String? musicArtist,
    bool isPublic = true,
    bool allowComments = true,
    bool allowDuet = true,
    bool allowRemix = true,
    String? location,
    String privacySetting = 'public',
    File? coverImageFile,
    String? duetOfReelId,
    String? replyToCommentId,
    Function(double progress)? onUploadProgress,
  }) async {
    try {
      final reelId = _reelRepository.generateReelId();
      final userId = _reelRepository.currentUserId;
      if (userId == null || userId.isEmpty) {
        throw StateError('Sign in to upload a reel.');
      }
      // Upload the reel video directly to Cloudinary.
      final videoUrl = videoBytes != null
          ? await _uploadVideoBytes(
              videoBytes,
              videoName ?? 'reel.mp4',
              userId,
              reelId,
              onUploadProgress,
            )
          : await _uploadVideo(
              videoFile,
              userId,
              reelId,
              onUploadProgress,
            );

      // Upload thumbnail if provided, or auto-derive from Cloudinary CDN
      String? thumbnailUrl;
      if (thumbnailBytes != null) {
        thumbnailUrl = await _uploadThumbnailBytes(
          thumbnailBytes,
          userId,
          reelId,
        );
      } else if (thumbnailFile != null) {
        thumbnailUrl = await _uploadThumbnail(thumbnailFile, userId, reelId);
      } else {
        thumbnailUrl = MediaStorageService.videoThumbnailUrl(videoUrl);
      }

      // Upload cover image if provided
      String? coverImageUrl;
      if (coverImageFile != null) {
        coverImageUrl = await _uploadCoverImage(coverImageFile, userId, reelId);
      }

      // Get video duration
      final duration = durationSeconds ?? await _getVideoDuration(videoFile);

      // Create reel in Firestore
      final reel = await _reelRepository.createReel(
        reelId: reelId,
        videoUrl: videoUrl,
        thumbnailUrl: thumbnailUrl,
        title: title,
        caption: caption,
        hashtags: hashtags,
        mentions: mentions,
        musicId: musicId,
        musicName: musicName,
        musicArtist: musicArtist,
        duration: duration,
        isPublic: isPublic,
        allowComments: allowComments,
        allowDuet: allowDuet,
        allowRemix: allowRemix,
        location: location,
        privacySetting: privacySetting,
        coverImageUrl: coverImageUrl,
        duetOfReelId: duetOfReelId,
        replyToCommentId: replyToCommentId,
      );

      // Link a video reply reel back to its comment (best-effort).
      if (replyToCommentId != null) {
        await _reelRepository.attachVideoReplyToComment(
          replyToCommentId,
          reel.id,
        );
      }

      return reel;
    } catch (e) {
      throw Exception('Failed to create reel: $e');
    }
  }

  /// Web variant: uploads reel video bytes straight to Cloudinary. FFmpeg
  /// compression has no web build, so the size cap alone guards the upload.
  Future<String> _uploadVideoBytes(
    Uint8List videoBytes,
    String name,
    String userId,
    String reelId,
    Function(double)? onUploadProgress,
  ) async {
    try {
      final result = await _mediaStorage.uploadVideoBytes(
        videoBytes,
        folder: 'reels/$userId/$reelId/videos',
        fileName: '${DateTime.now().millisecondsSinceEpoch}_$name',
        contentType: _videoContentType(name),
        alreadyCompressed: true,
        maxBytes: MediaSizeLimits.reelMaxVideoBytes,
        onProgress: onUploadProgress,
      );
      return result.url;
    } catch (e) {
      throw Exception('Failed to upload video: $e');
    }
  }

  /// Web variant: uploads reel thumbnail bytes straight to Cloudinary.
  Future<String> _uploadThumbnailBytes(
    Uint8List thumbnailBytes,
    String userId,
    String reelId,
  ) async {
    try {
      final result = await _mediaStorage.uploadImageBytes(
        thumbnailBytes,
        folder: 'reels/$userId/$reelId/thumbnails',
        fileName: 'thumb_${DateTime.now().millisecondsSinceEpoch}.jpg',
        alreadyCompressed: true,
        maxBytes: MediaSizeLimits.postMaxImageBytes,
      );
      return result.url;
    } catch (e) {
      throw Exception('Failed to upload thumbnail: $e');
    }
  }

  /// Upload a reel video directly to Cloudinary.
  Future<String> _uploadVideo(
    File videoFile,
    String userId,
    String reelId,
    Function(double)? onUploadProgress,
  ) async {
    try {
      final name =
          '${DateTime.now().millisecondsSinceEpoch}_${videoFile.uri.pathSegments.last}';
      final result = await _mediaStorage.uploadVideoFile(
        videoFile,
        folder: 'reels/$userId/$reelId/videos',
        fileName: name,
        contentType: _videoContentType(videoFile.path),
        maxBytes: MediaSizeLimits.reelMaxVideoBytes,
        onProgress: onUploadProgress,
      );
      return result.url;
    } catch (e) {
      throw Exception('Failed to upload video: $e');
    }
  }

  /// Upload a reel thumbnail directly to Cloudinary.
  Future<String> _uploadThumbnail(
    File thumbnailFile,
    String userId,
    String reelId,
  ) async {
    try {
      final name =
          '${DateTime.now().millisecondsSinceEpoch}_${thumbnailFile.uri.pathSegments.last}';
      final result = await _mediaStorage.uploadImageFile(
        thumbnailFile,
        folder: 'reels/$userId/$reelId/thumbnails',
        fileName: name,
        contentType: _imageContentType(thumbnailFile.path),
        maxBytes: MediaSizeLimits.postMaxImageBytes,
      );
      return result.url;
    } catch (e) {
      throw Exception('Failed to upload thumbnail: $e');
    }
  }

  /// Upload a reel cover image directly to Cloudinary.
  Future<String> _uploadCoverImage(
    File coverImageFile,
    String userId,
    String reelId,
  ) async {
    try {
      final name =
          '${DateTime.now().millisecondsSinceEpoch}_${coverImageFile.uri.pathSegments.last}';
      final result = await _mediaStorage.uploadImageFile(
        coverImageFile,
        folder: 'reels/$userId/$reelId/covers',
        fileName: name,
        contentType: _imageContentType(coverImageFile.path),
        maxBytes: MediaSizeLimits.postMaxImageBytes,
      );
      return result.url;
    } catch (e) {
      throw Exception('Failed to upload cover image: $e');
    }
  }

  String _videoContentType(String path) {
    switch (path.split('.').last.toLowerCase()) {
      case 'mov':
        return 'video/quicktime';
      case 'webm':
        return 'video/webm';
      case 'm4v':
        return 'video/x-m4v';
      default:
        return 'video/mp4';
    }
  }

  String _imageContentType(String path) {
    switch (path.split('.').last.toLowerCase()) {
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      default:
        return 'image/jpeg';
    }
  }

  /// Get video duration from file
  Future<int> _getVideoDuration(File videoFile) async {
    VideoPlayerController? controller;
    try {
      controller = VideoPlayerController.file(videoFile);
      await controller.initialize();
      return controller.value.duration.inSeconds;
    } catch (e) {
      // Default to 15 seconds if we can't determine duration
      return 15;
    } finally {
      await controller?.dispose();
    }
  }

  // ===========================================================================
  // REEL RETRIEVAL
  // ===========================================================================

  /// Get reels for the "For You" feed (algorithm-based)
  Stream<List<ReelModel>> getForYouReels() {
    return Stream.fromFuture(_reelRepository.getTrendingReels(limit: 20));
  }

  /// Get reels from users that current user follows
  Stream<List<ReelModel>> getFollowingReels() {
    return Stream.fromFuture(_reelRepository.getFollowingReels(limit: 20));
  }

  /// Get reels by category/hashtag
  Stream<List<ReelModel>> getReelsByHashtag(String hashtag) {
    return Stream.fromFuture(
      _reelRepository.searchByHashtag(hashtag, limit: 20),
    );
  }

  /// Get reels from a specific user
  Stream<List<ReelModel>> getUserReels(String userId) {
    return Stream.fromFuture(_reelRepository.getUserReels(userId, limit: 20));
  }

  /// Get saved reels for current user
  Stream<List<ReelModel>> getSavedReels() {
    return Stream.fromFuture(_reelRepository.getSavedReels());
  }

  /// Get related reels for a specific reel
  Future<List<ReelModel>> getRelatedReels(String reelId) async {
    return await _reelRepository.getRelatedReels(reelId, limit: 10);
  }

  /// Get a single reel by ID
  Future<ReelModel?> getReel(String reelId) async {
    return await _reelRepository.getReel(reelId);
  }

  // ===========================================================================
  // REEL INTERACTIONS
  // ===========================================================================

  /// Like a reel
  Future<bool> likeReel(String reelId) async {
    return await _reelRepository.likeReel(reelId);
  }

  /// Check if current user liked a reel
  Future<bool> isLiked(String reelId) async {
    return await _reelRepository.isLiked(reelId);
  }

  /// Save a reel (bookmark)
  Future<bool> saveReel(String reelId) async {
    return await _reelRepository.saveReel(reelId);
  }

  /// Check if current user saved a reel
  Future<bool> isSaved(String reelId) async {
    return await _reelRepository.isSaved(reelId);
  }

  /// Increment view count when user watches a reel
  Future<void> incrementViewCount(String reelId) async {
    await _reelRepository.incrementViewCount(reelId);
  }

  // ===========================================================================
  // COMMENTS
  // ===========================================================================

  /// Add a comment to a reel
  Future<ReelCommentModel> addComment({
    required String reelId,
    required String text,
    String? parentCommentId,
  }) async {
    return await _reelRepository.addComment(
      reelId: reelId,
      text: text,
      parentCommentId: parentCommentId,
    );
  }

  /// Get comments for a reel
  Future<List<ReelCommentModel>> getComments(String reelId) async {
    return await _reelRepository.getComments(reelId);
  }

  /// Get replies for a comment
  Future<List<ReelCommentModel>> getReplies(String commentId) async {
    return await _reelRepository.getReplies(commentId);
  }

  /// Like a comment
  Future<bool> likeComment(String commentId) async {
    return await _reelRepository.likeComment(commentId);
  }

  /// Delete a comment
  Future<void> deleteComment(String commentId) async {
    await _reelRepository.deleteComment(commentId);
  }

  // ===========================================================================
  // REEL MANAGEMENT
  // ===========================================================================

  /// Update a reel
  Future<void> updateReel(ReelModel reel) async {
    await _reelRepository.updateReel(reel);
  }

  /// Delete a reel
  Future<void> deleteReel(String reelId) async {
    await _reelRepository.deleteReel(reelId);
  }

  // ===========================================================================
  // PAGINATION
  // ===========================================================================

  /// Get next page of reels for "For You" feed
  Future<List<ReelModel>> getNextForYouReels({
    DocumentSnapshot? lastDocument,
    int limit = 20,
  }) async {
    return await _reelRepository.getTrendingReels(
      limit: limit,
      lastDocument: lastDocument,
    );
  }

  /// Get next page of reels from users that current user follows
  Future<List<ReelModel>> getNextFollowingReels({
    DocumentSnapshot? lastDocument,
    int limit = 20,
  }) async {
    return await _reelRepository.getFollowingReels(
      limit: limit,
      lastDocument: lastDocument,
    );
  }

  /// Get next page of trending reels
  Future<List<ReelModel>> getNextTrendingReels({
    DocumentSnapshot? lastDocument,
    int limit = 20,
  }) async {
    return await _reelRepository.getTrendingReels(
      limit: limit,
      lastDocument: lastDocument,
    );
  }
}
