# Video Editor Feature

## Overview

This feature implements the **Video Editor** screen for the Postgram social networking app, allowing users to edit videos with various tools and effects.

## Screens

### VideoEditorScreen
Main screen for editing videos with the following components:

1. **App Bar**: Back button, Back to Start, Forward, Next button
2. **Video Preview**: Main video display with overlay text
3. **Playback Controls**: Play/Pause, Progress, Settings
4. **Timeline Section**: Clip thumbnails, Play head indicator, Cut tool
5. **Audio Waveform**: Visual representation of audio with playback controls
6. **Edit Tools Toolbar**: 8 editing tools (Trim, Split, Speed, Volume, Text, Audio, Effects, Transitions)
7. **Timeline Markers**: Time segments (00:00-00:15, 00:15-00:30, 00:30-00:45)
8. **Resolution Selector**: Dropdown for video quality (480P, 720P, 1080P, 4K)
9. **Continue Button**: Save and continue editing

## Directory Structure

```
lib/features/editor/
├── editor.dart                    # Feature exports
├── models/
│   ├── edit_filter_model.dart     # Filter models
│   └── video_edit_model.dart      # VideoEditModel, VideoEditTool, VideoEditToolModel
└── screens/
    ├── README.md                  # This file
    ├── photo_editor_screen.dart    # Photo editor
    └── video_editor_screen.dart    # Video editor (this screen)
```

## Models

### VideoEditModel
Represents video edit state with:
- `id` - Edit session ID
- `videoUrl` - Source video URL
- `thumbnailUrl` - Video thumbnail URL
- `duration` - Video duration
- `speed` - Playback speed (0.25-2.0)
- `volume` - Audio volume (0.0-1.0)
- `coverFrameUrl` - Cover frame URL
- `audioUrl` - Background audio URL
- `audioVolume` - Background audio volume
- `isMuted` - Whether audio is muted
- `isLandscape` - Video orientation

### VideoEditTool (Enum)
Editing tools available:
- `trim` - Trim video clips
- `split` - Split video into clips
- `speed` - Adjust playback speed
- `volume` - Adjust audio volume
- `text` - Add text overlays
- `audio` - Add/change background audio
- `effects` - Apply visual effects
- `transitions` - Add transitions between clips

### VideoEditToolModel
Wrapper for VideoEditTool with name and icon.

### TimelineClip
Represents a clip in the timeline with:
- `id` - Clip ID
- `thumbnailUrl` - Clip thumbnail
- `startTime` - Start time in video
- `duration` - Clip duration
- `isSelected` - Whether clip is selected

## Features

### Video Preview
- Main video display with overlay
- Play/Pause controls
- Progress indicator
- Title overlay (e.g., "A Beautiful Journey")
- Settings button

### Timeline
- Horizontal scrollable clip thumbnails
- Play head indicator
- Visual representation of video segments
- Cut tool for splitting clips

### Audio Waveform
- Visual representation of audio track
- Playback controls
- Play head indicator synchronized with video

### Edit Tools
- 8 tool buttons with icons and labels
- Selected tool highlighting
- Tools: Trim, Split, Speed, Volume, Text, Audio, Effects, Transitions

### Resolution Selector
- Dropdown menu for video quality
- Options: 480P, 720P, 1080P, 4K
- Default: 1080P

### Continue Button
- Large purple button with checkmark
- "Continue Editing" label

## Usage

### Navigate to Video Editor
```dart
context.go('/video-editor', extra: videoUrl);
```

### Initialize Video Editor
```dart
VideoEditorScreen(
  videoUrl: 'https://example.com/video.mp4',
  initialEdit: VideoEditModel(
    id: 'edit_1',
    videoUrl: 'https://example.com/video.mp4',
    duration: Duration(seconds: 45),
  ),
)
```

### Use VideoEditModel
```dart
final edit = VideoEditModel(
  videoUrl: videoUrl,
  duration: Duration(minutes: 1),
  speed: 1.0,
  volume: 0.8,
);

// Format duration
print(edit.formattedDuration); // "01:00"

// Format time
print(edit.formatTime(Duration(seconds: 30))); // "00:30"
```

## Dependencies

Required packages in `pubspec.yaml`:
```yaml
dependencies:
  video_player: ^2.8.0
  audioplayers: ^5.0.0
```

## Technical Details

### Video Player
- Uses `VideoPlayerController` for video playback
- Network video support
- Play/Pause controls
- Progress tracking

### Audio Player
- Uses `AudioPlayer` for audio playback
- Background audio support
- Volume control
- Play/Pause sync with video

### Audio Waveform
- Custom painter for waveform visualization
- Purple color for Postgram theme
- Play head indicator
- Animated visualization (future)

### Timeline
- Horizontal scrollable
- Sample thumbnails for clips
- Play head positioning
- Clip selection

### Tools
- 8 tool buttons
- Icon and label for each
- Selected state highlighting
- Tool-specific panels (future)

## Sample Data

The screen uses sample data for demonstration:
- Video URL: Provided via constructor
- Title: "A Beautiful Journey"
- Timeline clips: 5 sample thumbnails
- Audio waveform: Generated visualization
- Tools: All 8 tools available

## Future Enhancements

- [ ] Actual video playback and editing
- [ ] Real audio waveform from audio file
- [ ] Tool panels for each edit tool
- [ ] Trim functionality
- [ ] Split functionality
- [ ] Speed adjustment
- [ ] Volume adjustment
- [ ] Text overlay editing
- [ ] Audio mixing
- [ ] Effects library
- [ ] Transitions between clips
- [ ] Export video
- [ ] Save drafts
- [ ] Undo/Redo
- [ ] Timeline zoom
- [ ] Multi-track editing
- [ ] Keyframe animation
