import 'package:flutter/material.dart';

class StickerStyle {
  final String id;
  final String name;
  final Color textColor;
  final Color backgroundColor;
  final String shape;
  final String alignment;

  StickerStyle({
    required this.id,
    required this.name,
    required this.textColor,
    required this.backgroundColor,
    this.shape = 'rounded',
    this.alignment = 'center',
  });
}

// Text color options
final List<Color> textColors = [
  Colors.white,
  Colors.white70,
  const Color(0xFF8B5CF6), // Purple
  const Color(0xFFFF1493), // Pink
  const Color(0xFFFFD700), // Gold
  const Color(0xFF32CD32), // Green
  const Color(0xFF00CED1), // Cyan
];

// Background color options
final List<Color> backgroundColors = [
  Colors.black,
  const Color(0xFF8B5CF6), // Purple
  const Color(0xFFFFDAB9), // Peach
  const Color(0xFFFFA500), // Orange
  const Color(0xFF00FFFF), // Cyan
  const Color(0xFF98FB98), // Mint
  const Color(0xFF90EE90), // Light green
];

// Sticker shapes
final List<Map<String, dynamic>> stickerShapes = [
  {'id': 'square', 'icon': Icons.crop_square, 'label': 'Square'},
  {'id': 'circle', 'icon': Icons.circle_outlined, 'label': 'Circle'},
  {'id': 'rounded', 'icon': Icons.crop_16_9, 'label': 'Rounded'},
  {'id': 'chat', 'icon': Icons.chat, 'label': 'Chat'},
];

// Alignment options
final List<Map<String, dynamic>> alignments = [
  {'id': 'left', 'icon': Icons.format_align_left, 'label': 'Left'},
  {'id': 'center', 'icon': Icons.format_align_center, 'label': 'Center'},
  {'id': 'right', 'icon': Icons.format_align_right, 'label': 'Right'},
];

// Style presets
final List<StickerStyle> stylePresets = [
  StickerStyle(
    id: 'minimal',
    name: 'Minimal',
    textColor: Colors.white,
    backgroundColor: Colors.black.withValues(alpha: 0.7),
    shape: 'rounded',
    alignment: 'center',
  ),
  StickerStyle(
    id: 'gradient',
    name: 'Gradient',
    textColor: Colors.white,
    backgroundColor: const Color(0xFF8B5CF6),
    shape: 'rounded',
    alignment: 'center',
  ),
  StickerStyle(
    id: 'solid',
    name: 'Solid',
    textColor: Colors.white,
    backgroundColor: const Color(0xFF8B5CF6),
    shape: 'rounded',
    alignment: 'center',
  ),
  StickerStyle(
    id: 'glass',
    name: 'Glass',
    textColor: Colors.white,
    backgroundColor: Colors.white.withValues(alpha: 0.2),
    shape: 'rounded',
    alignment: 'center',
  ),
];

// Question sticker data
class QuestionSticker {
  final String question;
  final String placeholder;
  final IconData icon;

  QuestionSticker({
    required this.question,
    required this.placeholder,
    required this.icon,
  });
}
