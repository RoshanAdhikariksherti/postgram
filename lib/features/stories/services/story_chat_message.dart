import 'package:firebase_auth/firebase_auth.dart';
import 'package:postgram/shared/models/message_model.dart';
import 'package:postgram/shared/models/story_model.dart';

MessageModel createStoryChatMessage({
  required User sender,
  required StoryModel story,
  required String conversationId,
  required String content,
}) {
  final username = sender.email?.split('@').first.trim();
  final displayName = sender.displayName?.trim();

  return MessageModel(
    id: '',
    conversationId: conversationId,
    senderUid: sender.uid,
    senderUsername: username?.isNotEmpty == true ? username! : sender.uid,
    senderDisplayName: displayName?.isNotEmpty == true
        ? displayName!
        : username?.isNotEmpty == true
            ? username!
            : 'User',
    senderPhotoUrl: sender.photoURL,
    content: content,
    storyId: story.id,
    storyMediaUrl: story.mediaUrl,
    storyMediaType: story.mediaType.name,
    storyAuthorName: story.authorDisplayName.isNotEmpty
        ? story.authorDisplayName
        : story.authorUsername,
    createdAt: DateTime.now(),
  );
}
