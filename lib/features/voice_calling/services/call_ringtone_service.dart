import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';

/// Plays synthesized ringtone (incoming) and ringback (outgoing) tones
/// using [just_audio] without requiring external audio asset files.
class CallRingtoneService {
  CallRingtoneService._();
  static final instance = CallRingtoneService._();

  AudioPlayer? _player;
  Timer? _hapticTimer;
  bool _playing = false;

  Future<void> startIncomingRing() => _startTone(isIncoming: true);

  Future<void> startOutgoingRingback() => _startTone(isIncoming: false);

  Future<void> _startTone({required bool isIncoming}) async {
    await stop();
    _playing = true;
    try {
      final player = AudioPlayer();
      _player = player;
      final wav = isIncoming
          ? _buildRingWav(freqA: 784, freqB: 988, beepMs: 700, silenceMs: 1300)
          : _buildRingWav(freqA: 440, freqB: 480, beepMs: 1000, silenceMs: 1800);
      await player.setAudioSource(
        AudioSource.uri(Uri.dataFromBytes(wav, mimeType: 'audio/wav')),
      );
      await player.setLoopMode(LoopMode.one);
      await player.setVolume(isIncoming ? 0.9 : 0.45);
      if (_playing) {
        unawaited(player.play());
      }
      if (isIncoming) {
        _hapticTimer = Timer.periodic(const Duration(seconds: 2), (_) {
          if (_playing) HapticFeedback.mediumImpact();
        });
        HapticFeedback.mediumImpact();
      }
    } catch (_) {
      // Audio focus / platform errors should never block call setup.
    }
  }

  Future<void> stop() async {
    _playing = false;
    _hapticTimer?.cancel();
    _hapticTimer = null;
    final p = _player;
    _player = null;
    if (p != null) {
      try {
        await p.stop();
        await p.dispose();
      } catch (_) {}
    }
  }

  /// Builds an uncompressed 16-bit mono PCM WAV buffer containing a dual-tone
  /// burst followed by silence so looping produces a realistic ring cadence.
  static Uint8List _buildRingWav({
    required double freqA,
    required double freqB,
    required int beepMs,
    required int silenceMs,
  }) {
    const sampleRate = 16000;
    final beepSamples = (sampleRate * beepMs) ~/ 1000;
    final totalSamples = (sampleRate * (beepMs + silenceMs)) ~/ 1000;
    final dataSize = totalSamples * 2;
    final bytes = ByteData(44 + dataSize);

    // RIFF header
    void writeAscii(int offset, String s) {
      for (var i = 0; i < s.length; i++) {
        bytes.setUint8(offset + i, s.codeUnitAt(i));
      }
    }

    writeAscii(0, 'RIFF');
    bytes.setUint32(4, 36 + dataSize, Endian.little);
    writeAscii(8, 'WAVE');
    writeAscii(12, 'fmt ');
    bytes.setUint32(16, 16, Endian.little); // PCM chunk size
    bytes.setUint16(20, 1, Endian.little); // PCM format
    bytes.setUint16(22, 1, Endian.little); // Mono
    bytes.setUint32(24, sampleRate, Endian.little);
    bytes.setUint32(28, sampleRate * 2, Endian.little);
    bytes.setUint16(32, 2, Endian.little);
    bytes.setUint16(34, 16, Endian.little);
    writeAscii(36, 'data');
    bytes.setUint32(40, dataSize, Endian.little);

    const fadeSamples = 320; // 20ms smooth envelope to prevent clicks
    for (var i = 0; i < beepSamples; i++) {
      final t = i / sampleRate;
      var env = 1.0;
      if (i < fadeSamples) {
        env = i / fadeSamples;
      } else if (i > beepSamples - fadeSamples) {
        env = (beepSamples - i) / fadeSamples;
      }
      final sample = 0.5 *
          (math.sin(2 * math.pi * freqA * t) +
              math.sin(2 * math.pi * freqB * t)) *
          env;
      final pcm = (sample * 14000).round().clamp(-32767, 32767);
      bytes.setInt16(44 + i * 2, pcm, Endian.little);
    }
    return bytes.buffer.asUint8List();
  }
}
