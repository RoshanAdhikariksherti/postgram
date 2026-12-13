import 'package:flutter/material.dart';
import 'package:postgram/features/posts/screens/create_post_screen.dart';

/// The rich composer is the same screen as the standard composer: every
/// attachment (media, poll, location, tagged people, audience, schedule,
/// hashtags and mentions) is handled by [CreatePostScreen].
class CreatePostRichScreen extends StatelessWidget {
  const CreatePostRichScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const CreatePostScreen();
  }
}
