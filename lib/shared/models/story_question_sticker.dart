import 'package:flutter/material.dart';

/// Display and response settings for a Q&A sticker attached to a story.
class StoryQuestionSticker {
  const StoryQuestionSticker({
    required this.prompt,
    required this.textColor,
    required this.backgroundColor,
    required this.shape,
    required this.alignment,
    required this.style,
  });

  final String prompt;
  final int textColor;
  final int backgroundColor;
  final int shape;
  final int alignment;
  final int style;

  Color get textColorValue => Color(textColor);
  Color get backgroundColorValue => Color(backgroundColor);
  TextAlign get textAlign => switch (alignment) {
        0 => TextAlign.left,
        2 => TextAlign.right,
        _ => TextAlign.center,
      };

  Map<String, dynamic> toMap() => {
        'prompt': prompt,
        'textColor': textColor,
        'backgroundColor': backgroundColor,
        'shape': shape,
        'alignment': alignment,
        'style': style,
      };

  factory StoryQuestionSticker.fromMap(Map<String, dynamic> map) {
    return StoryQuestionSticker(
      prompt: map['prompt']?.toString() ?? '',
      textColor: (map['textColor'] as num?)?.toInt() ?? Colors.white.toARGB32(),
      backgroundColor: (map['backgroundColor'] as num?)?.toInt() ??
          const Color(0xFF8B5CF6).toARGB32(),
      shape: ((map['shape'] as num?)?.toInt() ?? 0).clamp(0, 3),
      alignment: ((map['alignment'] as num?)?.toInt() ?? 1).clamp(0, 2),
      style: ((map['style'] as num?)?.toInt() ?? 1).clamp(0, 3),
    );
  }
}
