import 'package:flutter_test/flutter_test.dart';
import 'package:postgram/core/services/storage/media_storage_config.dart';
import 'package:postgram/core/services/storage/media_storage_service.dart';

void main() {
  group('MediaStorageConfig', () {
    test('defaults to Cloudinary-only upload configuration', () {
      final config = MediaStorageConfig.fromEnvironment();
      expect(config.cloudinaryCloudName, 'twxmydyo');
      expect(config.cloudinaryImagesPreset, 'postgram_images');
      expect(config.cloudinaryMediaPreset, 'postgram_media');
      expect(config.cloudinaryReelsPreset, 'postgram_reels');
      expect(config.isCloudinaryConfigured, isTrue);
      expect(MediaStorageProviderKind.values, [
        MediaStorageProviderKind.cloudinary,
      ]);
    });

    test('rewrites legacy R2 delivery URLs without enabling R2 uploads', () {
      const config = MediaStorageConfig(
        cloudinaryCloudName: 'twxmydyo',
        r2PublicBaseUrl: 'https://r2-worker.example.workers.dev/',
        cloudflareCdnBaseUrl: 'https://cdn.postgram.app/',
      );
      expect(config.isCloudflareCdnConfigured, isTrue);
      expect(config.resolvedR2PublicBaseUrl, 'https://cdn.postgram.app');

      final rewritten = MediaStorageService.cdnUrl(
        'https://r2-worker.example.workers.dev/videos/123.mp4',
        config: config,
      );
      expect(rewritten, 'https://cdn.postgram.app/videos/123.mp4');
    });
  });

  group('MediaStorageService URL helpers', () {
    test('optimizes Cloudinary image URLs and derives video thumbnails', () {
      const imageUrl =
          'https://res.cloudinary.com/twxmydyo/image/upload/v1/posts/a.jpg';
      expect(
        MediaStorageService.optimizedImageUrl(imageUrl, width: 720),
        'https://res.cloudinary.com/twxmydyo/image/upload/f_auto,q_auto,w_720,c_limit/v1/posts/a.jpg',
      );

      const videoUrl =
          'https://res.cloudinary.com/twxmydyo/video/upload/v1/reels/clip.mp4';
      expect(
        MediaStorageService.videoThumbnailUrl(videoUrl),
        'https://res.cloudinary.com/twxmydyo/video/upload/so_1,f_jpg,q_auto,w_720/v1/reels/clip.jpg',
      );
    });
  });
}
