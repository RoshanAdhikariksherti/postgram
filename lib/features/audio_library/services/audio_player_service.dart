import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:postgram/features/audio_library/models/audio_track_model.dart';

/// Real audio playback for the library, backed by just_audio (no mock timer).
class AudioPlayerService {
  AudioPlayerService._();
  static final instance = AudioPlayerService._();

  final AudioPlayer _player = AudioPlayer();
  AudioTrackModel? currentTrack;

  Stream<PlayerState> get playerState => _player.playerStateStream;
  Stream<Duration> get position => _player.positionStream;
  Duration get duration => _player.duration ?? Duration.zero;
  bool get isPlaying => _player.playing;

  Future<void> playTrack(AudioTrackModel track) async {
    try {
      if (currentTrack?.id == track.id) {
        await togglePlayPause();
        return;
      }
      currentTrack = track;
      await _player.setUrl(track.audioUrl);
      await _player.play();
    } catch (e) {
      debugPrint('Audio playback failed: $e');
    }
  }

  /// Starts a track from the beginning and propagates playback errors to the
  /// caller. Used when a reel mixes a library sound with its video.
  Future<void> playTrackFromStart(AudioTrackModel track) async {
    currentTrack = track;
    try {
      await _player.setUrl(track.audioUrl);
      await _player.play();
    } catch (_) {
      currentTrack = null;
      try {
        await _player.stop();
      } catch (_) {}
      rethrow;
    }
  }

  Future<void> togglePlayPause() async {
    if (_player.playing) {
      await _player.pause();
    } else {
      await _player.play();
    }
  }

  Future<void> pause() => _player.pause();

  Future<void> setVolume(double volume) =>
      _player.setVolume(volume.clamp(0.0, 1.0).toDouble());

  Future<void> stop() async {
    await _player.stop();
    currentTrack = null;
  }

  Future<void> seek(Duration position) => _player.seek(position);

  Future<void> dispose() async {
    await _player.dispose();
  }
}
