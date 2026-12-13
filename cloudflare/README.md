# Media Upload Storage

Postgram uploads all new media directly to Cloudinary: profile photos and
covers, posts, reels, stories, chat attachments, voice notes, group/channel
images, collection covers, and Media Library files. The Flutter app does not
upload files to Firebase Storage or Cloudflare R2.

`lib/core/services/storage/media_storage_service.dart` is the shared upload
entry point. It uses the Cloudinary image, media, and reels unsigned presets.
The Cloudflare URL rewrite settings are read-only support for older R2 media;
they do not affect where new files are stored.

Set these build values when using a different Cloudinary account or presets:

```bash
flutter run \
  --dart-define=CLOUDINARY_CLOUD_NAME=<cloud-name> \
  --dart-define=CLOUDINARY_UPLOAD_PRESET_IMAGES=<images-preset> \
  --dart-define=CLOUDINARY_UPLOAD_PRESET_MEDIA=<media-preset> \
  --dart-define=CLOUDINARY_UPLOAD_PRESET_REELS=<reels-preset>
```

The `cloudflare/r2-worker` source is retained for legacy deployments, but the
current Flutter upload path does not call it.
