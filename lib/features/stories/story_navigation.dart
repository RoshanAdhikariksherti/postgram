import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/shared/models/story_model.dart';

// Keep story navigation on the long-standing route so older app builds and
// incoming links continue to resolve to the viewer.
const String storyViewerRoute = '/stories';

Future<void> openStoryViewer(
  BuildContext context, {
  required String storyId,
  StoryModel? story,
}) {
  return context.push<void>(
    storyViewerRoute,
    extra: <String, Object>{
      'storyId': storyId,
      if (story != null) 'story': story,
    },
  );
}
