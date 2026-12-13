import 'package:postgram/features/audio_library/models/audio_track_model.dart';
import 'package:postgram/features/reels/models/reel_model.dart';

/// A sound attached to a reel — either a track from the audio library or the
/// reel's own "original sound".
///
/// Original audio gets a stable synthetic id (`original_<reelId>`) so it can be
/// listed, previewed, saved and re-used ("Use this sound") exactly like a
/// library track — the same way TikTok treats original sounds.
class ReelSound {
  /// Prefix used for ids that point at a reel's original audio.
  static const String originalPrefix = 'original_';

  /// Library track id or `original_<reelId>`.
  final String id;

  /// Track title, or `original sound` for a reel's own audio.
  final String title;

  /// Track artist or the creator who owns the original audio.
  final String artist;

  /// Album art / creator avatar used on the sound page and the spinning disc.
  final String? coverUrl;

  /// Streamable URL for previewing the sound. For original sounds this is the
  /// source reel's video URL (audio only playback).
  final String? audioUrl;

  /// `true` when this sound is a reel's original audio rather than a track.
  final bool isOriginal;

  /// Reel that owns the original audio (null for library tracks).
  final String? sourceReelId;

  const ReelSound({
    required this.id,
    required this.title,
    required this.artist,
    this.coverUrl,
    this.audioUrl,
    this.isOriginal = false,
    this.sourceReelId,
  });

  /// Builds the sound a reel plays.
  factory ReelSound.fromReel(ReelModel reel) {
    final creator = reel.creator;
    final creatorName = creator?.username.trim().isNotEmpty == true
        ? creator!.username.trim()
        : reel.creatorId;
    final musicId = reel.musicId?.trim() ?? '';
    final musicName = reel.musicName?.trim() ?? '';
    final musicArtist = reel.musicArtist?.trim() ?? '';

    if (musicId.startsWith(originalPrefix)) {
      final sourceReelId = sourceReelIdOf(musicId);
      return ReelSound(
        id: musicId,
        title: 'original sound',
        artist: musicArtist.isNotEmpty ? musicArtist : creatorName,
        coverUrl: creator?.profileImageUrl ?? reel.thumbnailUrl,
        audioUrl: sourceReelId == reel.id ? reel.videoUrl : null,
        sourceReelId: sourceReelId,
        isOriginal: true,
      );
    }

    if (musicId.isNotEmpty && musicName.isNotEmpty) {
      return ReelSound(
        id: musicId,
        title: musicName,
        artist: musicArtist.isNotEmpty ? musicArtist : creatorName,
        coverUrl: reel.thumbnailUrl ?? reel.coverImageUrl,
        sourceReelId: reel.id,
      );
    }

    // Reel recorded without a library track: its own audio is the sound.
    return ReelSound(
      id: '$originalPrefix${reel.id}',
      title: 'original sound',
      artist: creatorName,
      coverUrl: creator?.profileImageUrl ?? reel.thumbnailUrl,
      audioUrl: reel.videoUrl,
      isOriginal: true,
      sourceReelId: reel.id,
    );
  }

  factory ReelSound.fromTrack(AudioTrackModel track) {
    return ReelSound(
      id: track.id,
      title: track.title,
      artist: track.artist,
      coverUrl: track.coverImageUrl,
      audioUrl: track.audioUrl,
    );
  }

  /// Label shown in the reel overlay's sound row (TikTok style).
  static String labelFor(ReelModel reel) {
    final creatorName = reel.creator?.username.trim().isNotEmpty == true
        ? reel.creator!.username.trim()
        : reel.creatorId;
    final musicName = reel.musicName?.trim() ?? '';
    final musicArtist = reel.musicArtist?.trim() ?? '';
    if ((reel.musicId ?? '').startsWith(originalPrefix) ||
        musicName.isEmpty ||
        musicName.toLowerCase() == 'original sound') {
      return 'original sound - '
          '${musicArtist.isNotEmpty ? musicArtist : creatorName}';
    }
    return musicArtist.isNotEmpty && musicArtist != musicName
        ? '$musicName · $musicArtist'
        : musicName;
  }

  /// `original sound - artist` or `title · artist`.
  String get displayTitle => isOriginal
      ? 'original sound - $artist'
      : (artist.isNotEmpty && artist != title ? '$title · $artist' : title);

  /// Merges richer preview/cover info (e.g. resolved library track).
  ReelSound merge(ReelSound other) => ReelSound(
    id: id,
    title: isOriginal ? title : other.title,
    artist: isOriginal ? artist : other.artist,
    coverUrl: coverUrl ?? other.coverUrl,
    audioUrl: audioUrl ?? other.audioUrl,
    isOriginal: isOriginal,
    sourceReelId: sourceReelId ?? other.sourceReelId,
  );

  /// True when this id references a reel's original audio.
  static bool isOriginalId(String soundId) =>
      soundId.startsWith(originalPrefix);

  /// Source reel id for an original-sound id, if any.
  static String? sourceReelIdOf(String soundId) =>
      isOriginalId(soundId) ? soundId.substring(originalPrefix.length) : null;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is ReelSound && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'ReelSound(id: $id, title: $title, artist: $artist)';
}
