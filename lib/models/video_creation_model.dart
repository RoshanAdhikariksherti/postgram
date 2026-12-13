import 'package:flutter/material.dart';

class VideoCreationTool {
  final String id;
  final IconData icon;
  final String label;
  final bool isActive;
  final Color color;

  VideoCreationTool({
    required this.id,
    required this.icon,
    required this.label,
    this.isActive = false,
    this.color = const Color(0xFFA0A0A0),
  });
}

// Left sidebar tools
final List<VideoCreationTool> leftTools = [
  VideoCreationTool(
    id: 'add_music',
    icon: Icons.music_note,
    label: 'Add Music',
    color: Colors.white,
  ),
  VideoCreationTool(
    id: 'flash',
    icon: Icons.flash_on,
    label: 'Flash',
    color: Colors.white,
  ),
  VideoCreationTool(
    id: 'settings',
    icon: Icons.settings,
    label: 'Settings',
    color: Colors.white,
  ),
  VideoCreationTool(
    id: 'ai_create',
    icon: Icons.star,
    label: 'AI Create',
    isActive: true,
    color: const Color(0xFF8B5CF6),
  ),
];

// Right sidebar tools
final List<VideoCreationTool> rightTools = [
  VideoCreationTool(
    id: 'music',
    icon: Icons.music_note,
    label: 'Music',
    color: Colors.white,
  ),
  VideoCreationTool(
    id: 'effects',
    icon: Icons.star,
    label: 'Effects',
    color: Colors.white,
  ),
  VideoCreationTool(
    id: 'speed',
    icon: Icons.speed,
    label: 'Speed',
    color: Colors.white,
  ),
  VideoCreationTool(
    id: 'timer',
    icon: Icons.timer,
    label: 'Timer',
    color: Colors.white,
  ),
  VideoCreationTool(
    id: 'layout',
    icon: Icons.grid_view,
    label: 'Layout',
    color: Colors.white,
  ),
  VideoCreationTool(
    id: 'green_screen',
    icon: Icons.check,
    label: 'Green Screen',
    color: Colors.green,
  ),
];

// Gallery images
class GalleryImage {
  final String thumbnailUrl;
  final String fullUrl;
  final int count;

  GalleryImage({
    required this.thumbnailUrl,
    required this.fullUrl,
    this.count = 0,
  });
}

// Tab items for bottom
class CreateTab {
  final String id;
  final String label;
  final bool isSelected;

  CreateTab({
    required this.id,
    required this.label,
    this.isSelected = false,
  });
}

final List<CreateTab> createTabs = [
  CreateTab(id: 'post', label: 'Post', isSelected: false),
  CreateTab(id: 'story', label: 'Story', isSelected: false),
  CreateTab(id: 'reel', label: 'Reel', isSelected: true),
];

// Text overlay data
class VideoTextOverlay {
  final String title;
  final String subtitle;
  final String location;

  VideoTextOverlay({
    required this.title,
    required this.subtitle,
    required this.location,
  });
}
