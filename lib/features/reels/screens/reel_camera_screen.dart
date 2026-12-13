import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/audio_library/models/audio_track_model.dart';
import 'package:postgram/features/reels/services/reel_video_file_service.dart';
import 'package:video_player/video_player.dart';

/// TikTok-style in-app reel recorder. A selected sound is passed through to
/// publish, where it is mixed into the recorded video before upload.
class ReelCameraScreen extends StatefulWidget {
  const ReelCameraScreen({
    super.key,
    this.musicId,
    this.musicName,
    this.musicArtist,
    this.musicUrl,
  });

  final String? musicId;
  final String? musicName;
  final String? musicArtist;
  final String? musicUrl;

  @override
  State<ReelCameraScreen> createState() => _ReelCameraScreenState();
}

class _ReelCameraScreenState extends State<ReelCameraScreen>
    with WidgetsBindingObserver {
  final _picker = ImagePicker();
  CameraController? _camera;
  VideoPlayerController? _recordedPreview;
  File? _recordedVideo;
  Timer? _recordingTimer;
  Duration _recordingDuration = Duration.zero;
  bool _cameraLoading = true;
  bool _busy = false;
  bool _recording = false;
  bool _flashOn = false;
  bool _screenCovered = false;
  String? _cameraError;
  String? _musicId;
  String? _musicName;
  String? _musicArtist;
  String? _musicUrl;
  CameraLensDirection _lensDirection = CameraLensDirection.back;

  bool get _hasSelectedSound =>
      (_musicId?.trim().isNotEmpty ?? false) &&
      (_musicUrl?.trim().isNotEmpty ?? false);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _musicId = widget.musicId;
    _musicName = widget.musicName;
    _musicArtist = widget.musicArtist;
    _musicUrl = widget.musicUrl;
    unawaited(_initializeCamera());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final camera = _camera;
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      if (!_recording && camera != null) {
        _screenCovered = true;
        _camera = null;
        unawaited(camera.dispose());
      }
    } else if (state == AppLifecycleState.resumed &&
        _screenCovered &&
        !_busy &&
        _recordedVideo == null) {
      _screenCovered = false;
      unawaited(_initializeCamera());
    }
  }

  Future<void> _initializeCamera() async {
    if (!mounted || _busy) return;
    setState(() {
      _cameraLoading = true;
      _cameraError = null;
    });
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) throw StateError('No camera is available.');
      final matching = cameras.where((c) => c.lensDirection == _lensDirection);
      final description = matching.isNotEmpty ? matching.first : cameras.first;
      _lensDirection = description.lensDirection;

      final controller = CameraController(
        description,
        ResolutionPreset.high,
        enableAudio: true,
      );
      await controller.initialize();
      await controller.setFlashMode(FlashMode.off);
      if (!mounted) {
        await controller.dispose();
        return;
      }
      final oldController = _camera;
      _camera = controller;
      await oldController?.dispose();
      setState(() => _cameraLoading = false);
    } catch (error) {
      debugPrint('Could not initialize reel camera: $error');
      if (!mounted) return;
      setState(() {
        _cameraLoading = false;
        _cameraError =
            error is CameraException &&
                (error.code == 'CameraAccessDenied' ||
                    error.code == 'AudioAccessDenied')
            ? 'Allow camera and microphone access to record a reel.'
            : 'Camera could not start. You can still choose a video from Gallery.';
      });
    }
  }

  Future<void> _releaseCamera() async {
    final camera = _camera;
    _camera = null;
    if (camera != null) await camera.dispose();
  }

  Future<void> _toggleFlash() async {
    final camera = _camera;
    if (camera == null || !camera.value.isInitialized || _recording) return;
    final nextFlashOn = !_flashOn;
    try {
      await camera.setFlashMode(nextFlashOn ? FlashMode.torch : FlashMode.off);
      if (mounted) setState(() => _flashOn = nextFlashOn);
    } catch (error) {
      debugPrint('Could not toggle reel torch: $error');
      _toast('Flash is not available on this camera.');
    }
  }

  Future<void> _switchCamera() async {
    if (_busy || _recording || _recordedVideo != null) return;
    final previous = _camera;
    if (mounted) setState(() => _cameraLoading = true);
    _camera = null;
    await previous?.dispose();
    _lensDirection = _lensDirection == CameraLensDirection.back
        ? CameraLensDirection.front
        : CameraLensDirection.back;
    await _initializeCamera();
  }

  Future<void> _startRecording() async {
    final camera = _camera;
    if (camera == null || !camera.value.isInitialized || _busy || _recording) {
      return;
    }
    setState(() => _busy = true);
    try {
      await camera.startVideoRecording();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _recording = true;
        _recordingDuration = Duration.zero;
      });
      _recordingTimer?.cancel();
      _recordingTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || !_recording) return;
        setState(() => _recordingDuration += const Duration(seconds: 1));
        if (_recordingDuration >= const Duration(seconds: 60)) {
          unawaited(_stopRecording());
        }
      });
    } catch (error) {
      debugPrint('Could not start reel recording: $error');
      if (mounted) {
        setState(() => _busy = false);
        _toast(
          'Could not start recording. Check camera permissions and try again.',
        );
      }
    }
  }

  Future<void> _stopRecording() async {
    final camera = _camera;
    if (camera == null || !_recording || _busy) return;
    _recordingTimer?.cancel();
    setState(() {
      _busy = true;
      _recording = false;
    });
    try {
      final recorded = await camera.stopVideoRecording();
      final localVideo = await ReelVideoFileService.makeLocalCopy(recorded);
      await _releaseCamera();
      final preview = VideoPlayerController.file(localVideo);
      await preview.initialize();
      await preview.setLooping(true);
      await preview.setVolume(1);
      if (!mounted) {
        await preview.dispose();
        return;
      }
      setState(() {
        _recordedVideo = localVideo;
        _recordedPreview = preview;
        _busy = false;
      });
      await preview.play();
    } catch (error) {
      debugPrint('Could not finish reel recording: $error');
      if (!mounted) return;
      setState(() => _busy = false);
      _toast('Could not prepare your recording. Please try again.');
      unawaited(_initializeCamera());
    }
  }

  Future<void> _retake() async {
    if (_busy || _recording) return;
    setState(() => _busy = true);
    await _recordedPreview?.dispose();
    _recordedPreview = null;
    final oldVideo = _recordedVideo;
    _recordedVideo = null;
    if (oldVideo != null && await oldVideo.exists()) {
      await oldVideo.delete();
    }
    if (mounted) setState(() => _busy = false);
    await _initializeCamera();
  }

  Future<void> _chooseGalleryVideo() async {
    if (_busy || _recording) return;
    setState(() => _busy = true);
    await _releaseCamera();
    try {
      final picked = await _picker.pickVideo(source: ImageSource.gallery);
      if (picked != null && mounted) {
        final localVideo = await ReelVideoFileService.makeLocalCopy(picked);
        setState(() => _busy = false);
        await _openPublish(localVideo);
        return;
      }
    } catch (error) {
      debugPrint('Could not choose reel video: $error');
      if (mounted) _toast('Could not prepare that video. Try another clip.');
    }
    if (mounted) setState(() => _busy = false);
    await _initializeCamera();
  }

  Future<void> _openAudioLibrary() async {
    if (_busy || _recording) return;
    final track = await context.push<AudioTrackModel>('/audio-library');
    if (track == null || !mounted) return;
    setState(() {
      _musicId = track.id;
      _musicName = track.title;
      _musicArtist = track.artist;
      _musicUrl = track.audioUrl;
    });
  }

  Future<void> _openPublish([File? video]) async {
    final selectedVideo = video ?? _recordedVideo;
    if (selectedVideo == null || _busy) return;
    setState(() => _busy = true);
    await _recordedPreview?.pause();
    await _releaseCamera();
    if (!mounted) return;
    try {
      await context.push(
        '/reels/publish',
        extra: {
          'videoPath': selectedVideo.path,
          if (_musicId != null) 'musicId': _musicId,
          if (_musicName != null) 'musicName': _musicName,
          if (_musicArtist != null) 'musicArtist': _musicArtist,
          if (_musicUrl != null) 'musicUrl': _musicUrl,
        },
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        if (_recordedVideo == null) unawaited(_initializeCamera());
        if (_recordedPreview?.value.isInitialized == true) {
          unawaited(_recordedPreview!.play());
        }
      }
    }
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  String get _recordingClock {
    final minutes = _recordingDuration.inMinutes.toString().padLeft(2, '0');
    final seconds = (_recordingDuration.inSeconds % 60).toString().padLeft(
      2,
      '0',
    );
    return '$minutes:$seconds';
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _recordingTimer?.cancel();
    final camera = _camera;
    if (camera != null) unawaited(camera.dispose());
    final preview = _recordedPreview;
    if (preview != null) unawaited(preview.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final preview = _recordedPreview;
    final hasRecordedPreview =
        _recordedVideo != null && preview?.value.isInitialized == true;

    return Scaffold(
      backgroundColor: palette.background,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (hasRecordedPreview)
            _recordedVideoPreview(preview!)
          else if (_camera?.value.isInitialized == true)
            _liveCameraPreview(_camera!)
          else
            ColoredBox(color: palette.background),
          const _CameraFadeOverlay(),
          SafeArea(
            child: Column(
              children: [
                _topControls(palette),
                if (_recording) ...[
                  const SizedBox(height: 12),
                  _recordingProgress(palette),
                ],
                Expanded(
                  child: Stack(
                    children: [
                      if (!hasRecordedPreview &&
                          !_cameraLoading &&
                          _cameraError != null)
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.all(28),
                            child: Text(
                              _cameraError!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ),
                      if (_cameraLoading && !hasRecordedPreview)
                        Center(
                          child: CircularProgressIndicator(
                            color: palette.brand,
                          ),
                        ),
                      if (!hasRecordedPreview && !_cameraLoading)
                        Positioned(
                          right: 12,
                          top: 16,
                          child: _cameraTools(palette),
                        ),
                      if (hasRecordedPreview)
                        Center(
                          child: IconButton.filledTonal(
                            onPressed: () {
                              final activePreview = _recordedPreview;
                              if (activePreview == null) return;
                              if (activePreview.value.isPlaying) {
                                activePreview.pause();
                              } else {
                                activePreview.play();
                              }
                              setState(() {});
                            },
                            style: IconButton.styleFrom(
                              backgroundColor: Colors.black45,
                              foregroundColor: Colors.white,
                              fixedSize: const Size(62, 62),
                            ),
                            icon: Icon(
                              preview?.value.isPlaying == true
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              size: 34,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (_hasSelectedSound) _soundChip(palette),
                const SizedBox(height: 20),
                _bottomControls(palette, hasRecordedPreview),
                const SizedBox(height: 28),
              ],
            ),
          ),
          if (_busy)
            ColoredBox(
              color: Colors.black38,
              child: Center(
                child: CircularProgressIndicator(color: palette.brand),
              ),
            ),
        ],
      ),
    );
  }

  Widget _liveCameraPreview(CameraController controller) {
    final previewSize = controller.value.previewSize;
    final sensorOrientation = controller.description.sensorOrientation;
    if (previewSize == null) return CameraPreview(controller);
    return SizedBox.expand(
      child: FittedBox(
        fit: BoxFit.cover,
        clipBehavior: Clip.hardEdge,
        child: Transform.rotate(
          angle: sensorOrientation * 3.14159 / 180,
          child: SizedBox(
            width: previewSize.width,
            height: previewSize.height,
            child: CameraPreview(controller),
          ),
        ),
      ),
    );
  }

  Widget _recordedVideoPreview(VideoPlayerController controller) {
    return GestureDetector(
      onTap: () {
        if (controller.value.isPlaying) {
          controller.pause();
        } else {
          controller.play();
        }
        setState(() {});
      },
      child: SizedBox.expand(
        child: FittedBox(
          fit: BoxFit.cover,
          clipBehavior: Clip.hardEdge,
          child: SizedBox(
            width: controller.value.size.width,
            height: controller.value.size.height,
            child: VideoPlayer(controller),
          ),
        ),
      ),
    );
  }

  Widget _topControls(Palette palette) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Row(
        children: [
          _roundControl(
            palette,
            icon: Icons.close_rounded,
            label: 'Close',
            onTap: _busy ? null : () => context.pop(),
          ),
          const Spacer(),
          if (_recording)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                _recordingClock,
                style: const TextStyle(
                  color: Colors.white,
                  fontFeatures: [FontFeature.tabularFigures()],
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
              ),
            )
          else
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.black38,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Text(
                'Create reel',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
            ),
          const Spacer(),
          _roundControl(
            palette,
            icon: Icons.flash_on_rounded,
            label: _flashOn ? 'Flash off' : 'Flash on',
            active: _flashOn,
            onTap: _recording || _busy ? null : _toggleFlash,
          ),
        ],
      ),
    );
  }

  Widget _recordingProgress(Palette palette) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(5),
        child: LinearProgressIndicator(
          value: (_recordingDuration.inSeconds / 60).clamp(0.0, 1.0),
          minHeight: 3,
          backgroundColor: Colors.white30,
          color: palette.brand,
        ),
      ),
    );
  }

  Widget _cameraTools(Palette palette) {
    return Column(
      children: [
        _roundControl(
          palette,
          icon: Icons.cameraswitch_rounded,
          label: 'Flip camera',
          onTap: _switchCamera,
        ),
      ],
    );
  }

  Widget _soundChip(Palette palette) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.black45,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.music_note_rounded, color: palette.brand, size: 18),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              '${_musicName ?? 'Selected sound'} · ${_musicArtist ?? 'Postgram'}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bottomControls(Palette palette, bool hasRecordedPreview) {
    if (hasRecordedPreview) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 26),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _busy ? null : _retake,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white70),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: const StadiumBorder(),
                ),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Retake'),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: FilledButton.icon(
                onPressed: _busy ? null : () => _openPublish(),
                style: FilledButton.styleFrom(
                  backgroundColor: palette.brand,
                  foregroundColor: palette.onBrand,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: const StadiumBorder(),
                ),
                icon: const Icon(Icons.arrow_forward_rounded),
                label: const Text('Next'),
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _bottomAction(
            palette,
            icon: Icons.photo_library_rounded,
            label: 'Gallery',
            onTap: _recording || _busy ? null : _chooseGalleryVideo,
          ),
          GestureDetector(
            onTap: _busy
                ? null
                : (_recording ? _stopRecording : _startRecording),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 84,
              height: 84,
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 3),
                boxShadow: [
                  BoxShadow(
                    color: palette.brand.withValues(alpha: 0.55),
                    blurRadius: _recording ? 22 : 12,
                    spreadRadius: _recording ? 4 : 0,
                  ),
                ],
              ),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                margin: EdgeInsets.all(_recording ? 15 : 0),
                decoration: BoxDecoration(
                  color: _recording ? Colors.red : palette.brand,
                  borderRadius: BorderRadius.circular(_recording ? 8 : 40),
                ),
                child: Icon(
                  _recording ? Icons.stop_rounded : Icons.videocam_rounded,
                  color: palette.onBrand,
                  size: _recording ? 24 : 30,
                ),
              ),
            ),
          ),
          _bottomAction(
            palette,
            icon: _hasSelectedSound
                ? Icons.music_note_rounded
                : Icons.library_music_rounded,
            label: _hasSelectedSound ? 'Sound' : 'Add sound',
            onTap: _recording || _busy ? null : _openAudioLibrary,
          ),
        ],
      ),
    );
  }

  Widget _bottomAction(
    Palette palette, {
    required IconData icon,
    required String label,
    required VoidCallback? onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Opacity(
        opacity: onTap == null ? 0.45 : 1,
        child: SizedBox(
          width: 78,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.black45,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white38),
                ),
                child: Icon(icon, color: Colors.white, size: 22),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _roundControl(
    Palette palette, {
    required IconData icon,
    required String label,
    required VoidCallback? onTap,
    bool active = false,
  }) {
    return Tooltip(
      message: label,
      child: IconButton(
        onPressed: onTap,
        style: IconButton.styleFrom(
          backgroundColor: active
              ? palette.brand.withValues(alpha: 0.9)
              : Colors.black45,
          foregroundColor: Colors.white,
          disabledForegroundColor: Colors.white38,
          fixedSize: const Size(46, 46),
        ),
        icon: Icon(icon, size: 22),
      ),
    );
  }
}

class _CameraFadeOverlay extends StatelessWidget {
  const _CameraFadeOverlay();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.black.withValues(alpha: 0.4),
              Colors.transparent,
              Colors.transparent,
              Colors.black.withValues(alpha: 0.48),
            ],
            stops: const [0, 0.2, 0.65, 1],
          ),
        ),
      ),
    );
  }
}
