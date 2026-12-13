import 'package:flutter/material.dart';
import 'package:postgram/features/reels/screens/reels_feed_screen.dart';

/// Backward-compatible route alias for the dynamic reels feed.
class ReelsScreen extends StatelessWidget {
  const ReelsScreen({super.key});

  @override
  Widget build(BuildContext context) => const ReelsFeedScreen();
}

/// Full-screen route alias used by older deep links.
class FullScreenReelsViewer extends StatelessWidget {
  const FullScreenReelsViewer({super.key});

  @override
  Widget build(BuildContext context) => const ReelsFeedScreen();
}
