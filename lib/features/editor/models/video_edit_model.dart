import 'package:flutter/material.dart';

/// ============================================================================
/// VIDEO EDIT MODEL
/// ============================================================================
///
/// Model for video editing.
///
/// ============================================================================

class VideoEditModel {
  final String id;
  final String videoUrl;
  final String? thumbnailUrl;
  final Duration duration;
  final double speed;
  final double volume;
  final String coverFrameUrl;
  final String? audioUrl;
  final double audioVolume;
  final bool isMuted;
  final bool isLandscape;

  const VideoEditModel({
    required this.id,
    required this.videoUrl,
    this.thumbnailUrl,
    required this.duration,
    this.speed = 1.0,
    this.volume = 1.0,
    this.coverFrameUrl = '',
    this.audioUrl,
    this.audioVolume = 0.5,
    this.isMuted = false,
    this.isLandscape = false,
  });

  VideoEditModel copyWith({
    String? id,
    String? videoUrl,
    String? thumbnailUrl,
    Duration? duration,
    double? speed,
    double? volume,
    String? coverFrameUrl,
    String? audioUrl,
    double? audioVolume,
    bool? isMuted,
    bool? isLandscape,
  }) {
    return VideoEditModel(
      id: id ?? this.id,
      videoUrl: videoUrl ?? this.videoUrl,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      duration: duration ?? this.duration,
      speed: speed ?? this.speed,
      volume: volume ?? this.volume,
      coverFrameUrl: coverFrameUrl ?? this.coverFrameUrl,
      audioUrl: audioUrl ?? this.audioUrl,
      audioVolume: audioVolume ?? this.audioVolume,
      isMuted: isMuted ?? this.isMuted,
      isLandscape: isLandscape ?? this.isLandscape,
    );
  }

  /// Get formatted duration
  String get formattedDuration {
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  /// Get formatted current time
  String formatTime(Duration time) {
    final minutes = time.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = time.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  /// Speed options
  static const List<double> speedOptions = [
    0.25,
    0.5,
    0.75,
    1.0,
    1.25,
    1.5,
    2.0
  ];

  /// Convert to JSON
  Map<String, dynamic> toJson() => {
        'id': id,
        'videoUrl': videoUrl,
        'thumbnailUrl': thumbnailUrl,
        'duration': duration.inMilliseconds,
        'speed': speed,
        'volume': volume,
        'coverFrameUrl': coverFrameUrl,
        'audioUrl': audioUrl,
        'audioVolume': audioVolume,
        'isMuted': isMuted,
        'isLandscape': isLandscape,
      };

  /// Create from JSON
  factory VideoEditModel.fromJson(Map<String, dynamic> json) => VideoEditModel(
        id: json['id'] as String? ?? '',
        videoUrl: json['videoUrl'] as String? ?? '',
        thumbnailUrl: json['thumbnailUrl'] as String?,
        duration: Duration(milliseconds: json['duration'] as int? ?? 0),
        speed: json['speed'] as double? ?? 1.0,
        volume: json['volume'] as double? ?? 1.0,
        coverFrameUrl: json['coverFrameUrl'] as String? ?? '',
        audioUrl: json['audioUrl'] as String?,
        audioVolume: json['audioVolume'] as double? ?? 0.5,
        isMuted: json['isMuted'] as bool? ?? false,
        isLandscape: json['isLandscape'] as bool? ?? false,
      );
}

/// Edit tool type for video
enum VideoEditTool {
  trim,
  split,
  speed,
  volume,
  text,
  audio,
  effects,
  transitions,
}

/// Video edit tool model
class VideoEditToolModel {
  final VideoEditTool type;
  final String name;
  final IconData icon;

  const VideoEditToolModel({
    required this.type,
    required this.name,
    required this.icon,
  });

  static const List<VideoEditToolModel> tools = [
    VideoEditToolModel(
        type: VideoEditTool.trim, name: 'Trim', icon: Icons.content_cut),
    VideoEditToolModel(
        type: VideoEditTool.split, name: 'Split', icon: Icons.call_split),
    VideoEditToolModel(
        type: VideoEditTool.speed, name: 'Speed', icon: Icons.speed),
    VideoEditToolModel(
        type: VideoEditTool.volume, name: 'Volume', icon: Icons.volume_up),
    VideoEditToolModel(
        type: VideoEditTool.text, name: 'Text', icon: Icons.text_fields),
    VideoEditToolModel(
        type: VideoEditTool.audio, name: 'Audio', icon: Icons.music_note),
    VideoEditToolModel(
        type: VideoEditTool.effects, name: 'Effects', icon: Icons.auto_awesome),
    VideoEditToolModel(
        type: VideoEditTool.transitions,
        name: 'Transitions',
        icon: Icons.swap_horiz),
  ];
}

/// Timeline frame model
class TimelineFrame {
  final Duration time;
  final String thumbnailUrl;

  const TimelineFrame({
    required this.time,
    required this.thumbnailUrl,
  });
}
