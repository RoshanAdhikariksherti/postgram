import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/audio_library/models/audio_track_model.dart';
import 'package:postgram/features/audio_library/repositories/audio_library_repository.dart';
import 'package:postgram/features/audio_library/services/audio_player_service.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/reels/models/reel_model.dart';
import 'package:postgram/features/reels/models/reel_sound_model.dart';
import 'package:postgram/features/reels/providers/reel_providers.dart';
import 'package:postgram/features/reels/widgets/reel_sound_widgets.dart';
import 'package:share_plus/share_plus.dart';

/// TikTok-style sound page: the sound's identity, a real preview player,
/// "Use this sound", save/share, and every reel that plays it.
class ReelSoundScreen extends ConsumerStatefulWidget {
  const ReelSoundScreen({super.key, required this.soundId, this.initialSound});

  final String soundId;

  /// Known metadata when navigated from a reel (avoids a lookup round-trip).
  final ReelSound? initialSound;

  @override
  ConsumerState<ReelSoundScreen> createState() => _ReelSoundScreenState();
}

class _ReelSoundScreenState extends ConsumerState<ReelSoundScreen> {
  final _player = AudioPlayerService.instance;

  ReelSound? _sound;
  bool _resolving = true;
  String? _resolveError;
  bool _saved = false;
  bool _savingToggle = false;

  @override
  void initState() {
    super.initState();
    _sound = widget.initialSound;
    unawaited(_resolve());
  }

  @override
  void dispose() {
    // Never leave a preview playing behind the reels feed.
    if (_player.currentTrack?.id == _sound?.id) {
      unawaited(_player.stop());
    }
    super.dispose();
  }

  Future<void> _resolve() async {
    if (mounted) {
      setState(() {
        _resolving = true;
        _resolveError = null;
      });
    }
    try {
      ReelSound? sound = _sound;
      final repo = ref.read(reelRepositoryProvider);

      if (sound == null) {
        final sourceReelId = ReelSound.sourceReelIdOf(widget.soundId);
        if (sourceReelId != null) {
          final reel = await repo.getReel(sourceReelId);
          if (reel != null) sound = ReelSound.fromReel(reel);
        }
      }

      // A reused original sound points at its source reel, so resolve that
      // reel's audio URL before enabling the sound preview.
      final sourceReelId =
          sound?.sourceReelId ?? ReelSound.sourceReelIdOf(widget.soundId);
      if (sound?.isOriginal == true &&
          (sound?.audioUrl?.isNotEmpty != true) &&
          sourceReelId != null) {
        final sourceReel = await repo.getReel(sourceReelId);
        if (sourceReel != null && sound != null) {
          sound = sound.merge(ReelSound.fromReel(sourceReel));
        }
      }

      // Library tracks carry the real cover art and preview URL.
      if (!(sound?.isOriginal ?? ReelSound.isOriginalId(widget.soundId))) {
        try {
          final track = await ref
              .read(audioLibraryRepositoryProvider)
              .getTrackById(widget.soundId);
          if (track != null) sound = ReelSound.fromTrack(track);
        } catch (_) {
          // Keep whatever metadata we derived from reels.
        }
      }

      if (sound == null) {
        final reels = await repo.getReelsBySound(widget.soundId);
        if (reels.isNotEmpty) sound = ReelSound.fromReel(reels.first);
      }

      if (!mounted) return;
      setState(() {
        _sound = sound;
        _resolving = false;
        _resolveError = sound == null
            ? 'This sound is no longer available.'
            : null;
      });
      if (sound != null) unawaited(_loadSaved(sound.id));
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _resolving = false;
        _resolveError = 'Could not load this sound.';
      });
    }
  }

  Future<void> _loadSaved(String soundId) async {
    try {
      final saved = await ref
          .read(reelRepositoryProvider)
          .isSoundSaved(soundId);
      if (mounted) setState(() => _saved = saved);
    } catch (_) {
      // Bookmark state is decorative; keep the rest of the page usable.
    }
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _togglePreview() async {
    final sound = _sound;
    if (sound == null) return;
    final url = sound.audioUrl?.trim() ?? '';
    if (url.isEmpty) {
      _toast('Preview is not available for this sound.');
      return;
    }
    if (_player.currentTrack?.id == sound.id) {
      await _player.togglePlayPause();
      return;
    }
    try {
      await _player.playTrackFromStart(
        AudioTrackModel(
          id: sound.id,
          title: sound.title,
          artist: sound.artist,
          coverImageUrl: sound.coverUrl,
          audioUrl: url,
          duration: Duration.zero,
        ),
      );
    } catch (_) {
      _toast('Could not preview this sound.');
    }
  }

  Future<void> _toggleSaved() async {
    final sound = _sound;
    if (sound == null || _savingToggle) return;
    final uid = ref.read(authRepositoryProvider).currentUser?.uid ?? '';
    if (uid.isEmpty) {
      _toast('Sign in to save sounds.');
      return;
    }
    setState(() => _savingToggle = true);
    try {
      final saved = await ref
          .read(reelRepositoryProvider)
          .toggleSaveSound(sound);
      if (!mounted) return;
      setState(() => _saved = saved);
      _toast(saved ? 'Added to your sounds' : 'Removed from your sounds');
    } on FirebaseException catch (error) {
      _toast(
        error.code == 'permission-denied'
            ? 'Saving sounds needs the latest Firestore rules deployed.'
            : 'Could not save this sound.',
      );
    } catch (_) {
      _toast('Could not save this sound.');
    } finally {
      if (mounted) setState(() => _savingToggle = false);
    }
  }

  Future<void> _useSound() async {
    final sound = _sound;
    if (sound == null) return;
    await _player.stop();
    if (!mounted) return;
    await context.push(
      '/reels/camera',
      extra: {
        'musicId': sound.id,
        'musicName': sound.isOriginal ? 'original sound' : sound.title,
        'musicArtist': sound.artist,
        if (sound.audioUrl?.trim().isNotEmpty == true)
          'musicUrl': sound.audioUrl!.trim(),
      },
    );
    if (mounted) ref.invalidate(reelsBySoundProvider(widget.soundId));
  }

  Future<void> _shareSound() async {
    final sound = _sound;
    if (sound == null) return;
    final link =
        'https://postgram.app/reels/sound/${Uri.encodeComponent(sound.id)}';
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: 'Listen to ${sound.displayTitle} on Postgram: $link',
          title: 'Share sound',
        ),
      );
    } catch (_) {
      // OS share sheet dismissed or unavailable.
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: palette.textPrimary),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/reels'),
        ),
        title: Text(
          'Sound',
          style: TextStyle(
            color: palette.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.share_rounded, color: palette.textPrimary),
            tooltip: 'Share sound',
            onPressed: _sound == null ? null : _shareSound,
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: palette.border),
        ),
      ),
      body: _resolving
          ? const Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          : _resolveError != null || _sound == null
          ? _errorState(palette)
          : _content(palette, _sound!),
    );
  }

  Widget _errorState(Palette palette) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.music_off_rounded, size: 46, color: palette.textMuted),
            const SizedBox(height: 12),
            Text(
              _resolveError ?? 'This sound is no longer available.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 14),
            OutlinedButton(
              onPressed: () {
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go('/reels');
                }
              },
              child: const Text('Back to reels'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(Palette palette, ReelSound sound) {
    final reelsAsync = ref.watch(reelsBySoundProvider(widget.soundId));
    final reels = reelsAsync.valueOrNull ?? const <ReelModel>[];

    return RefreshIndicator(
      onRefresh: () async =>
          ref.invalidate(reelsBySoundProvider(widget.soundId)),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          _soundHeader(palette, sound, reels.length),
          const SizedBox(height: 18),
          _actionRow(palette, sound),
          const SizedBox(height: 22),
          Row(
            children: [
              Icon(
                Icons.grid_view_rounded,
                size: 15,
                color: palette.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                'Reels using this sound',
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              if (reels.isNotEmpty)
                Text(
                  '${reels.length}',
                  style: TextStyle(
                    color: palette.textMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (reelsAsync.isLoading && reels.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 36),
              child: Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          else if (reelsAsync.hasError && reels.isEmpty)
            _inlineMessage(
              palette,
              icon: Icons.cloud_off_outlined,
              text: 'Could not load reels for this sound',
              actionLabel: 'Retry',
              onAction: () =>
                  ref.invalidate(reelsBySoundProvider(widget.soundId)),
            )
          else if (reels.isEmpty)
            _inlineMessage(
              palette,
              icon: Icons.videocam_off_outlined,
              text: 'No reels yet',
              subtitle: 'Be the first to create a reel with this sound.',
            )
          else
            _reelGrid(palette, reels),
        ],
      ),
    );
  }

  Widget _soundHeader(Palette palette, ReelSound sound, int reelsCount) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Cover with preview play control
        SizedBox(
          width: 96,
          height: 96,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: _coverImage(sound, palette),
              ),
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Material(
                    color: Colors.black.withValues(alpha: 0.18),
                    child: InkWell(
                      onTap: _togglePreview,
                      child: StreamBuilder<PlayerState>(
                        stream: _player.playerState,
                        builder: (context, snapshot) {
                          final playing =
                              (snapshot.data?.playing ?? false) &&
                              _player.currentTrack?.id == sound.id;
                          return Center(
                            child: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.55),
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white24),
                              ),
                              child: Icon(
                                playing
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                color: Colors.white,
                                size: 22,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                sound.isOriginal ? 'original sound' : sound.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 17,
                  height: 1.2,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                sound.artist,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: palette.textSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: palette.brandSoft,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  '$reelsCount ${reelsCount == 1 ? 'reel' : 'reels'}',
                  style: TextStyle(
                    color: palette.brand,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _coverImage(ReelSound sound, Palette palette) {
    final url = sound.coverUrl?.trim() ?? '';
    const fallback = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF7C4DFF), Color(0xFFDB2777)],
        ),
      ),
      child: Icon(Icons.music_note_rounded, color: Colors.white, size: 40),
    );
    if (url.isEmpty) return fallback;
    return CachedNetworkImage(
      imageUrl: url,
      fit: BoxFit.cover,
      placeholder: (_, __) => fallback,
      errorWidget: (_, __, ___) => fallback,
    );
  }

  Widget _actionRow(Palette palette, ReelSound sound) {
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 46,
            child: ElevatedButton.icon(
              onPressed: _useSound,
              style: ElevatedButton.styleFrom(
                backgroundColor: palette.brand,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.videocam_rounded, size: 19),
              label: const Text(
                'Use this sound',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        _roundAction(
          palette,
          icon: _saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
          color: _saved ? palette.brand : palette.textPrimary,
          onTap: _savingToggle ? null : _toggleSaved,
          tooltip: _saved ? 'Saved sound' : 'Save sound',
        ),
        const SizedBox(width: 8),
        _roundAction(
          palette,
          icon: Icons.share_rounded,
          color: palette.textPrimary,
          onTap: _shareSound,
          tooltip: 'Share sound',
        ),
      ],
    );
  }

  Widget _roundAction(
    Palette palette, {
    required IconData icon,
    required Color color,
    required VoidCallback? onTap,
    required String tooltip,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(23),
        child: Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: palette.surface,
            shape: BoxShape.circle,
            border: Border.all(color: palette.border),
          ),
          child: Icon(icon, color: color, size: 21),
        ),
      ),
    );
  }

  Widget _reelGrid(Palette palette, List<ReelModel> reels) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      itemCount: reels.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 3,
        crossAxisSpacing: 3,
        childAspectRatio: 9 / 16,
      ),
      itemBuilder: (context, index) {
        final reel = reels[index];
        return GestureDetector(
          onTap: () => context.push('/reels/${reel.id}'),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Stack(
              fit: StackFit.expand,
              children: [
                _reelThumb(reel),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.65),
                      ],
                      stops: const [0.55, 1],
                    ),
                  ),
                ),
                Positioned(
                  left: 6,
                  right: 6,
                  bottom: 6,
                  child: Row(
                    children: [
                      const Icon(
                        Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 14,
                      ),
                      const SizedBox(width: 2),
                      Expanded(
                        child: Text(
                          formatReelCount(reel.views),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _reelThumb(ReelModel reel) {
    final url = reel.thumbnailUrl ?? reel.coverImageUrl ?? '';
    const fallback = ColoredBox(
      color: Color(0xFF181233),
      child: Icon(Icons.videocam_outlined, color: Colors.white38, size: 22),
    );
    if (url.isEmpty) return fallback;
    return CachedNetworkImage(
      imageUrl: url,
      fit: BoxFit.cover,
      placeholder: (_, __) => fallback,
      errorWidget: (_, __, ___) => fallback,
    );
  }

  Widget _inlineMessage(
    Palette palette, {
    required IconData icon,
    required String text,
    String? subtitle,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 16),
      alignment: Alignment.center,
      child: Column(
        children: [
          Icon(icon, size: 40, color: palette.textMuted),
          const SizedBox(height: 10),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(color: palette.textMuted, fontSize: 12.5),
            ),
          ],
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 12),
            OutlinedButton(onPressed: onAction, child: Text(actionLabel)),
          ],
        ],
      ),
    );
  }
}
