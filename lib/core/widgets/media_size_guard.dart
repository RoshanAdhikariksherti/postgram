import 'package:flutter/material.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';

/// Pick-time size guard shown to the user as a friendly snackbar BEFORE any
/// compression or upload is attempted.
///
/// Usage right after picking:
/// ```dart
/// if (rejectOversizedMedia(context, picked,
///     maxBytes: MediaSizeLimits.avatarMaxImageBytes, mediaLabel: 'photo')) {
///   return;
/// }
/// ```
///
/// Returns true when the file is too large (caller must abort). Files within
/// the limit continue to the normal compress-then-upload pipeline.
bool rejectOversizedMedia(
  BuildContext context,
  Object? pickedFile, {
  required int maxBytes,
  required String mediaLabel,
}) {
  final message = MediaSizeGuard.checkFile(
    pickedFile,
    maxBytes: maxBytes,
    mediaLabel: mediaLabel,
  );
  if (message == null) return false;
  ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));
  return true;
}
