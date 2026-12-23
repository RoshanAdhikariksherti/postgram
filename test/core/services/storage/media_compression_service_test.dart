import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';

void main() {
  const compression = MediaCompressionService();

  Uint8List createLargeTestPng({int width = 2400, int height = 1800}) {
    final rng = Random(7);
    final image = img.Image(width: width, height: height);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        image.setPixelRgb(x, y, rng.nextInt(256), rng.nextInt(256), rng.nextInt(256));
      }
    }
    return Uint8List.fromList(img.encodePng(image));
  }

  group('MediaCompressionService', () {
    test('compressImageBytes reduces large image size and resizes to maxDimension', () async {
      final original = createLargeTestPng(width: 2400, height: 1800);

      final result = await compression.compressImageBytes(
        original,
        fileName: 'photo.png',
        contentType: 'image/png',
        maxBytes: MediaSizeLimits.chatMaxImageBytes,
      );

      expect(result.wasCompressed, isTrue);
      expect(result.compressedSize, lessThan(original.length));
      expect(result.compressedSize, lessThanOrEqualTo(MediaSizeLimits.chatMaxImageBytes));

      final decoded = img.decodeImage(result.bytes);
      expect(decoded, isNotNull);
      expect(decoded!.width, lessThanOrEqualTo(1920));
      expect(decoded.height, lessThanOrEqualTo(1920));
    });

    test('compressImageBytes throws MediaSizeLimitException when image exceeds tight maxBytes', () async {
      final original = createLargeTestPng(width: 1600, height: 1200);

      await expectLater(
        () => compression.compressImageBytes(
          original,
          fileName: 'photo.png',
          maxBytes: 100, // impossibly small 100 bytes limit
        ),
        throwsA(isA<MediaSizeLimitException>()),
      );
    });

    test('compressDocumentBytes compresses repetitive text documents to zip', () async {
      final repeated = List.filled(2000, 'Postgram compressed document line.\n').join();
      final original = Uint8List.fromList(utf8.encode(repeated));

      final result = await compression.compressDocumentBytes(
        original,
        fileName: 'notes.txt',
        contentType: 'text/plain',
        maxBytes: MediaSizeLimits.chatMaxDocumentBytes,
      );

      expect(result.wasCompressed, isTrue);
      expect(result.compressedSize, lessThan(original.length));
      expect(result.fileName, equals('notes.txt.zip'));
      expect(result.contentType, equals('application/zip'));
    });

    test('compressDocumentBytes throws MediaSizeLimitException when over limit', () async {
      final rng = Random(42);
      final randomLike = Uint8List.fromList(
        List<int>.generate(2048, (_) => rng.nextInt(256)),
      );

      await expectLater(
        () => compression.compressDocumentBytes(
          randomLike,
          fileName: 'data.bin',
          maxBytes: 512,
        ),
        throwsA(isA<MediaSizeLimitException>()),
      );
    });

    test('chat size limits match 5MB image, 20MB doc, 80MB video', () {
      expect(MediaSizeLimits.chatMaxImageBytes, equals(5 * 1024 * 1024));
      expect(MediaSizeLimits.chatMaxDocumentBytes, equals(20 * 1024 * 1024));
      expect(MediaSizeLimits.chatMaxVideoBytes, equals(80 * 1024 * 1024));
    });

    test('MediaSizeGuard.checkFile rejects 9MB XFile avatar and allows <= 8MB', () async {
      final dir = await Directory.systemTemp.createTemp('postgram_guard_');
      try {
        final bigFile = File('${dir.path}/big_avatar.jpg')
          ..writeAsBytesSync(Uint8List(9 * 1024 * 1024));
        final smallFile = File('${dir.path}/small_avatar.jpg')
          ..writeAsBytesSync(Uint8List(8 * 1024 * 1024));

        final bigErr = MediaSizeGuard.checkFile(
          XFile(bigFile.path),
          maxBytes: MediaSizeLimits.avatarMaxImageBytes,
          mediaLabel: 'photo',
        );
        expect(bigErr, isNotNull);
        expect(bigErr, contains('8.0 MB or less'));
        expect(bigErr, contains('9.0 MB'));

        final smallErr = MediaSizeGuard.checkFile(
          XFile(smallFile.path),
          maxBytes: MediaSizeLimits.avatarMaxImageBytes,
          mediaLabel: 'photo',
        );
        expect(smallErr, isNull);
      } finally {
        await dir.delete(recursive: true);
      }
    });
  });
}
