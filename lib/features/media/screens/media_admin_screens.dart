import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../models/media_item_model.dart';
import '../repositories/media_library_repository.dart';
import 'media_viewer_screen.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/media_size_guard.dart';

const _violet = Color(0xFF6425ED);
const _ink = Color(0xFF17143B);
const _muted = Color(0xFF70789C);
const _line = Color(0xFFE6E8F4);
const _surface = Color(0xFFF6F5FC);

String? get _currentUid => FirebaseAuth.instance.currentUser?.uid;

Future<List<XFile>> _pickMedia(BuildContext context) async {
  final picked = await ImagePicker().pickMultipleMedia();
  if (!context.mounted || picked.isEmpty) return const [];
  final valid = <XFile>[];
  for (final file in picked) {
    final lower = file.name.toLowerCase();
    final isVideo = (file.mimeType?.startsWith('video/') ?? false) ||
        lower.endsWith('.mp4') ||
        lower.endsWith('.mov') ||
        lower.endsWith('.mkv') ||
        lower.endsWith('.webm');
    final isAudio = (file.mimeType?.startsWith('audio/') ?? false) ||
        lower.endsWith('.mp3') ||
        lower.endsWith('.m4a') ||
        lower.endsWith('.wav') ||
        lower.endsWith('.aac');
    final maxBytes = isVideo
        ? MediaSizeLimits.postMaxVideoBytes
        : isAudio
        ? MediaSizeLimits.libraryMaxAudioBytes
        : MediaSizeLimits.postMaxImageBytes;
    final label = isVideo ? 'video' : isAudio ? 'audio file' : 'photo';
    if (rejectOversizedMedia(
      context,
      file,
      maxBytes: maxBytes,
      mediaLabel: label,
    )) {
      continue;
    }
    valid.add(file);
  }
  return valid;
}

void _showMediaError(BuildContext context, Object error) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text('Could not complete the media action: $error')),
  );
}

/// Owner-scoped inventory of Cloudinary media. New library uploads go to
/// `user_media/{uid}/...` in Cloudinary.
class MediaLibraryScreen extends StatefulWidget {
  const MediaLibraryScreen({super.key});

  @override
  State<MediaLibraryScreen> createState() => _MediaLibraryScreenState();
}

class _MediaLibraryScreenState extends State<MediaLibraryScreen> {
  final _repository = MediaLibraryRepository();
  final _searchController = TextEditingController();
  List<MediaAsset> _assets = const [];
  bool _loading = true;
  bool _selecting = false;
  bool _oldestFirst = false;
  String? _error;
  int _tab = 0;
  final Set<String> _selected = {};
  MediaAlbum? _activeAlbum;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final uid = _currentUid;
    if (uid == null) {
      setState(() {
        _loading = false;
        _error = 'Sign in to browse your media.';
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final assets = await _repository.listAssets(uid);
      if (!mounted) return;
      setState(() {
        _assets = assets;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  Future<void> _upload() async {
    final uid = _currentUid;
    if (uid == null) return;
    try {
      final files = await _pickMedia(context);
      if (!mounted || files.isEmpty) return;
      MediaUploadQueue.instance.addFiles(uid, files);
      context.push('/media/uploads');
    } catch (error) {
      if (mounted) _showMediaError(context, error);
    }
  }

  Future<void> _createAlbum() async {
    final uid = _currentUid;
    if (uid == null) return;
    if (_selected.length > 200) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('An album can contain up to 200 selected items.'),
        ),
      );
      return;
    }
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Create album'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 60,
          decoration: const InputDecoration(hintText: 'Album name'),
          textCapitalization: TextCapitalization.sentences,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.trim().isEmpty || !mounted) return;
    try {
      await _repository.createAlbum(uid, name, _selected.toList());
      if (!mounted) return;
      setState(() {
        _tab = 3;
        _selecting = false;
        _selected.clear();
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Album created.')));
    } catch (error) {
      if (mounted) _showMediaError(context, error);
    }
  }

  Future<void> _deleteSelected() async {
    final uid = _currentUid;
    if (uid == null || _selected.isEmpty) return;
    final paths = _selected
        .where((path) => path.startsWith('user_media/$uid/'))
        .toList();
    if (paths.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Post, reel, story, and profile media must be removed from their owning screen.',
          ),
        ),
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete selected media?'),
        content: Text(
          '${paths.length} standalone library file(s) will be permanently removed from Cloudinary. Other selected media is kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      for (final path in paths) {
        await _repository.deleteAsset(uid, path);
      }
      if (!mounted) return;
      setState(() {
        _selecting = false;
        _selected.clear();
      });
      await _load();
    } catch (error) {
      if (mounted) _showMediaError(context, error);
    }
  }

  void _openAsset(MediaAsset asset) {
    final user = FirebaseAuth.instance.currentUser;
    final media = MediaItem(
      id: asset.path,
      userId: user?.uid ?? '',
      username: user?.displayName?.trim().isNotEmpty == true
          ? user!.displayName!.trim()
          : 'You',
      userAvatar: user?.photoURL,
      mediaUrl: asset.url,
      type: asset.isVideo ? MediaType.video : MediaType.image,
      createdAt: asset.createdAt,
      updatedAt: asset.createdAt,
    );
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MediaViewerScreen(mediaItem: media),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final photos = _assets.where((asset) => !asset.isVideo).length;
    final videos = _assets.where((asset) => asset.isVideo).length;
    final visible = _visibleAssets();
    return Scaffold(
      backgroundColor: const Color(0xFF11101E),
      appBar: AppBar(
        backgroundColor: const Color(0xFF11101E),
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: AppBarTitleWithLogo(
          child: const Text(
            'Media Library',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        actions: [
          IconButton(
            tooltip: _oldestFirst ? 'Newest first' : 'Oldest first',
            onPressed: () => setState(() => _oldestFirst = !_oldestFirst),
            icon: const Icon(Icons.swap_vert_rounded),
          ),
          IconButton(
            tooltip: 'Refresh media',
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          _LibraryStats(total: _assets.length, photos: photos, videos: videos),
          const SizedBox(height: 8),
          _tabs(),
          if (_tab != 3)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: (_) => setState(() {}),
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        hintText: 'Search your media…',
                        hintStyle: const TextStyle(color: Color(0xFF9B9BB1)),
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          color: Color(0xFFB4B1C6),
                        ),
                        filled: true,
                        fillColor: const Color(0xFF211E36),
                        contentPadding: const EdgeInsets.symmetric(vertical: 4),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(13),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    onPressed: () =>
                        setState(() => _oldestFirst = !_oldestFirst),
                    icon: const Icon(Icons.sort_rounded),
                    tooltip: 'Change sort order',
                  ),
                ],
              ),
            ),
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(color: Color(0xFF985AFF)),
                  )
                : _error != null
                ? _EmptyState(
                    icon: Icons.cloud_off_outlined,
                    title: _error!,
                    action: 'Try again',
                    onAction: _load,
                  )
                : _tab == 3
                ? _albumList()
                : _assetGrid(visible),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          color: const Color(0xFF18162A),
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Row(
            children: [
              _LibraryAction(
                icon: _selecting
                    ? Icons.close_rounded
                    : Icons.checklist_rounded,
                label: _selecting ? 'Cancel' : 'Select',
                onTap: () => setState(() {
                  _selecting = !_selecting;
                  _selected.clear();
                }),
              ),
              _LibraryAction(
                icon: Icons.file_upload_outlined,
                label: 'Upload',
                emphasized: true,
                onTap: _upload,
              ),
              if (_selecting && _selected.isNotEmpty)
                _LibraryAction(
                  icon: Icons.delete_outline_rounded,
                  label:
                      'Delete ${_selected.where((path) => path.startsWith('user_media/${_currentUid ?? ''}/')).length}',
                  onTap: _deleteSelected,
                )
              else
                _LibraryAction(
                  icon: Icons.create_new_folder_outlined,
                  label: 'Create Album',
                  onTap: _createAlbum,
                ),
            ],
          ),
        ),
      ),
    );
  }

  List<MediaAsset> _visibleAssets() {
    final query = _searchController.text.trim().toLowerCase();
    var result = _assets.where((asset) {
      if (_activeAlbum != null &&
          !_activeAlbum!.mediaPaths.contains(asset.path)) {
        return false;
      }
      if (_tab == 1 && asset.isVideo) return false;
      if (_tab == 2 && !asset.isVideo) return false;
      if (query.isNotEmpty && !asset.name.toLowerCase().contains(query)) {
        return false;
      }
      return true;
    }).toList();
    result.sort(
      (a, b) => _oldestFirst
          ? a.createdAt.compareTo(b.createdAt)
          : b.createdAt.compareTo(a.createdAt),
    );
    return result;
  }

  Widget _tabs() {
    const labels = ['All', 'Photos', 'Videos', 'Albums'];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: List.generate(labels.length, (index) {
          final selected = _tab == index;
          return Expanded(
            child: InkWell(
              onTap: () => setState(() {
                _tab = index;
                _activeAlbum = null;
              }),
              child: Container(
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: selected
                          ? const Color(0xFF9959FF)
                          : Colors.transparent,
                      width: 3,
                    ),
                  ),
                ),
                child: Text(
                  labels[index],
                  style: TextStyle(
                    color: selected
                        ? const Color(0xFFB886FF)
                        : const Color(0xFFAAA8BC),
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _assetGrid(List<MediaAsset> assets) {
    if (assets.isEmpty) {
      return _EmptyState(
        icon: _tab == 3
            ? Icons.photo_album_outlined
            : Icons.photo_library_outlined,
        title: _tab == 3
            ? 'This album has no media yet.'
            : 'No media found in your Cloudinary folders.',
        action: _tab == 3 ? null : 'Upload media',
        onAction: _tab == 3 ? null : _upload,
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: GridView.builder(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
        ),
        itemCount: assets.length,
        itemBuilder: (context, index) {
          final asset = assets[index];
          final selected = _selected.contains(asset.path);
          return GestureDetector(
            onTap: () {
              if (_selecting) {
                setState(
                  () => selected
                      ? _selected.remove(asset.path)
                      : _selected.add(asset.path),
                );
              } else {
                _openAsset(asset);
              }
            },
            onLongPress: () => setState(() {
              _selecting = true;
              _selected.add(asset.path);
            }),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.network(
                    asset.url,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const ColoredBox(
                      color: Color(0xFF27243A),
                      child: Icon(
                        Icons.broken_image_outlined,
                        color: Colors.white54,
                      ),
                    ),
                    loadingBuilder: (context, child, progress) =>
                        progress == null
                        ? child
                        : const ColoredBox(
                            color: Color(0xFF1F1D30),
                            child: Center(
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                  ),
                  if (asset.isVideo)
                    Positioned(
                      left: 7,
                      bottom: 7,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: .72),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 3,
                          ),
                          child: Icon(
                            Icons.play_arrow_rounded,
                            color: Colors.white,
                            size: 15,
                          ),
                        ),
                      ),
                    ),
                  if (_selecting)
                    Positioned(
                      top: 7,
                      left: 7,
                      child: Icon(
                        selected
                            ? Icons.check_box_rounded
                            : Icons.check_box_outline_blank_rounded,
                        color: selected
                            ? const Color(0xFF9959FF)
                            : Colors.white,
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _albumList() {
    final uid = _currentUid;
    if (uid == null) return const SizedBox.shrink();
    return StreamBuilder<List<MediaAlbum>>(
      stream: _repository.watchAlbums(uid),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _EmptyState(
            icon: Icons.cloud_off_outlined,
            title: 'Albums could not be loaded.',
            action: 'Retry',
            onAction: () => setState(() {}),
          );
        }
        if (!snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(color: Color(0xFF985AFF)),
          );
        }
        final albums = snapshot.data!;
        if (albums.isEmpty) {
          return _EmptyState(
            icon: Icons.photo_album_outlined,
            title: 'Create an album to group selected media.',
            action: 'Create album',
            onAction: _createAlbum,
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: albums.length,
          separatorBuilder: (_, __) => const SizedBox(height: 9),
          itemBuilder: (context, index) {
            final album = albums[index];
            return Card(
              color: const Color(0xFF211E36),
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFF38245C),
                  child: Icon(
                    Icons.photo_album_outlined,
                    color: Color(0xFFB886FF),
                  ),
                ),
                title: Text(
                  album.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  '${album.mediaPaths.length} selected items',
                  style: const TextStyle(color: Color(0xFFAAA8BC)),
                ),
                trailing: const Icon(
                  Icons.chevron_right_rounded,
                  color: Color(0xFFB886FF),
                ),
                onTap: () => setState(() {
                  _activeAlbum = album;
                  _tab = 0;
                }),
              ),
            );
          },
        );
      },
    );
  }
}

class _LibraryStats extends StatelessWidget {
  const _LibraryStats({
    required this.total,
    required this.photos,
    required this.videos,
  });
  final int total;
  final int photos;
  final int videos;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(16, 8, 16, 6),
    padding: const EdgeInsets.symmetric(vertical: 13),
    decoration: BoxDecoration(
      color: const Color(0xFF211E36),
      borderRadius: BorderRadius.circular(15),
    ),
    child: Row(
      children: [
        _darkStat(Icons.photo_library_outlined, 'Total Media', total),
        _darkStat(Icons.image_outlined, 'Photos', photos),
        _darkStat(Icons.play_circle_outline_rounded, 'Videos', videos),
      ],
    ),
  );

  Widget _darkStat(IconData icon, String label, int value) => Expanded(
    child: Column(
      children: [
        Icon(icon, color: const Color(0xFFA768FF), size: 20),
        const SizedBox(height: 4),
        Text(
          NumberFormat.compact().format(value),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          label,
          style: const TextStyle(color: Color(0xFFB2B0C4), fontSize: 10),
        ),
      ],
    ),
  );
}

class _LibraryAction extends StatelessWidget {
  const _LibraryAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.emphasized = false,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool emphasized;

  @override
  Widget build(BuildContext context) => Expanded(
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 22,
              color: emphasized ? const Color(0xFFB886FF) : Colors.white,
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 10.5),
            ),
          ],
        ),
      ),
    ),
  );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    this.action,
    this.onAction,
  });
  final IconData icon;
  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: const Color(0xFFAFAABD), size: 42),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFFD8D5E4)),
          ),
          if (action != null && onAction != null) ...[
            const SizedBox(height: 14),
            OutlinedButton(onPressed: onAction, child: Text(action!)),
          ],
        ],
      ),
    ),
  );
}

/// Displays this session's Cloudinary upload queue. Cloudinary transfers are
/// not resumable from the client and this queue is not persisted.
class UploadManagerScreen extends StatelessWidget {
  const UploadManagerScreen({super.key});

  Future<void> _pickMore(BuildContext context) async {
    final uid = _currentUid;
    if (uid == null) return;
    try {
      final files = await _pickMedia(context);
      if (files.isNotEmpty) MediaUploadQueue.instance.addFiles(uid, files);
    } catch (error) {
      if (context.mounted) _showMediaError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = _currentUid;
    if (uid == null) {
      return const Scaffold(
        body: Center(child: Text('Sign in to manage uploads.')),
      );
    }
    return Scaffold(
      backgroundColor: _surface,
      appBar: AppBar(
        backgroundColor: context.palette.surface,
        foregroundColor: _ink,
        elevation: 0,
        leading: IconButton(
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: AppBarTitleWithLogo(
          child: const Text(
            'Upload Manager',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Clear completed uploads',
            onPressed: () => MediaUploadQueue.instance.clearFinished(uid),
            icon: const Icon(Icons.cleaning_services_outlined),
          ),
        ],
      ),
      body: AnimatedBuilder(
        animation: MediaUploadQueue.instance,
        builder: (context, _) {
          final queue = MediaUploadQueue.instance.itemsFor(uid);
          final active = queue
              .where((item) => item.status == MediaUploadStatus.uploading)
              .toList();
          final complete = queue
              .where((item) => item.status == MediaUploadStatus.complete)
              .toList();
          final failed = queue
              .where((item) => item.status == MediaUploadStatus.failed)
              .toList();
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _UploadSummary(
                active: active.length,
                complete: complete.length,
                failed: failed.length,
              ),
              const SizedBox(height: 21),
              _SectionHeading(title: 'Active Uploads', count: active.length),
              if (active.isEmpty)
                const _InfoCard(text: 'No uploads are running right now.'),
              ...active.map((item) => _ActiveUploadCard(item: item)),
              const SizedBox(height: 16),
              _SectionHeading(title: 'Completed', count: complete.length),
              if (complete.isEmpty)
                const _InfoCard(
                  text: 'Completed uploads from this session appear here.',
                ),
              ...complete.map((item) => _FinishedUploadCard(item: item)),
              const SizedBox(height: 16),
              _SectionHeading(title: 'Failed', count: failed.length),
              if (failed.isEmpty)
                const _InfoCard(
                  text: 'There are no failed uploads in this session.',
                ),
              ...failed.map((item) => _FailedUploadCard(item: item)),
              const SizedBox(height: 18),
              SizedBox(
                height: 52,
                child: FilledButton.icon(
                  onPressed: () => _pickMore(context),
                  style: FilledButton.styleFrom(backgroundColor: _violet),
                  icon: const Icon(Icons.cloud_upload_outlined),
                  label: const Text('Upload More Media'),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _UploadSummary extends StatelessWidget {
  const _UploadSummary({
    required this.active,
    required this.complete,
    required this.failed,
  });
  final int active;
  final int complete;
  final int failed;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
    decoration: BoxDecoration(
      color: const Color(0xFFF0ECFC),
      borderRadius: BorderRadius.circular(17),
      border: Border.all(color: const Color(0xFFE6DEF8)),
    ),
    child: Row(
      children: [
        _uploadMetric(value: active, label: 'In Progress', color: _violet),
        _uploadMetric(
          value: complete,
          label: 'Completed',
          color: const Color(0xFF1AA66A),
        ),
        _uploadMetric(
          value: failed,
          label: 'Failed',
          color: const Color(0xFFDE4B58),
        ),
      ],
    ),
  );

  Widget _uploadMetric({
    required int value,
    required String label,
    required Color color,
  }) => Expanded(
    child: Column(
      children: [
        Text(
          '$value',
          style: TextStyle(
            color: color,
            fontSize: 25,
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(color: _muted, fontSize: 11),
        ),
      ],
    ),
  );
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, required this.count});
  final String title;
  final int count;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: Row(
      children: [
        Text(
          title,
          style: const TextStyle(
            color: _ink,
            fontWeight: FontWeight.w800,
            fontSize: 16,
          ),
        ),
        const Spacer(),
        Text(
          '$count ${count == 1 ? 'upload' : 'uploads'}',
          style: const TextStyle(color: _muted, fontSize: 12),
        ),
      ],
    ),
  );
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: context.palette.surface,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: _line),
    ),
    child: Text(text, style: const TextStyle(color: _muted, fontSize: 12)),
  );
}

class _ActiveUploadCard extends StatelessWidget {
  const _ActiveUploadCard({required this.item});
  final MediaUploadItem item;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: item,
    builder: (context, _) => Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _line),
      ),
      child: Row(
        children: [
          _UploadFileIcon(name: item.name, color: _violet),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _ink,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      '${safeUploadPercent(item.progress)}%',
                      style: const TextStyle(
                        color: _violet,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  formatMediaBytes(item.bytes),
                  style: const TextStyle(color: _muted, fontSize: 11),
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: item.progress,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(8),
                  backgroundColor: const Color(0xFFEAE7F6),
                  color: _violet,
                ),
                const SizedBox(height: 5),
                const Text(
                  'Uploading to Cloudinary…',
                  style: TextStyle(color: _violet, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _FinishedUploadCard extends StatelessWidget {
  const _FinishedUploadCard({required this.item});
  final MediaUploadItem item;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 7),
    padding: const EdgeInsets.all(11),
    decoration: BoxDecoration(
      color: context.palette.surface,
      borderRadius: BorderRadius.circular(13),
      border: Border.all(color: _line),
    ),
    child: Row(
      children: [
        _UploadFileIcon(name: item.name, color: const Color(0xFF1AA66A)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                formatMediaBytes(item.bytes),
                style: const TextStyle(color: _muted, fontSize: 11),
              ),
            ],
          ),
        ),
        const Icon(
          Icons.check_circle_rounded,
          color: Color(0xFF1AA66A),
          size: 21,
        ),
      ],
    ),
  );
}

class _FailedUploadCard extends StatelessWidget {
  const _FailedUploadCard({required this.item});
  final MediaUploadItem item;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 7),
    padding: const EdgeInsets.all(11),
    decoration: BoxDecoration(
      color: context.palette.surface,
      borderRadius: BorderRadius.circular(13),
      border: Border.all(color: const Color(0xFFF8D6D9)),
    ),
    child: Row(
      children: [
        _UploadFileIcon(name: item.name, color: const Color(0xFFDE4B58)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                item.error ?? 'Upload failed',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Color(0xFFDE4B58), fontSize: 11),
              ),
            ],
          ),
        ),
        TextButton.icon(
          onPressed: () => MediaUploadQueue.instance.retry(item),
          icon: const Icon(Icons.refresh_rounded, size: 17),
          label: const Text('Retry'),
        ),
      ],
    ),
  );
}

class _UploadFileIcon extends StatelessWidget {
  const _UploadFileIcon({required this.name, required this.color});
  final String name;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 42,
    height: 42,
    decoration: BoxDecoration(
      color: color.withValues(alpha: .1),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Icon(
      name.toLowerCase().endsWith('.mp4') || name.toLowerCase().endsWith('.mov')
          ? Icons.movie_outlined
          : Icons.image_outlined,
      color: color,
    ),
  );
}

/// Shows Cloudinary bytes discovered in the signed-in user's owned folders.
/// Local device cache is not included.
class StorageManagementScreen extends StatefulWidget {
  const StorageManagementScreen({super.key});

  @override
  State<StorageManagementScreen> createState() =>
      _StorageManagementScreenState();
}

class _StorageManagementScreenState extends State<StorageManagementScreen> {
  final _repository = MediaLibraryRepository();
  List<MediaAsset> _assets = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final uid = _currentUid;
    if (uid == null) {
      setState(() {
        _loading = false;
        _error = 'Sign in to view your Cloudinary media usage.';
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final assets = await _repository.listAssets(uid);
      if (!mounted) return;
      setState(() {
        _assets = assets;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  Future<void> _reviewLargeVideos() async {
    final uid = _currentUid;
    if (uid == null) return;
    try {
      final large = await _repository.largeVideoFiles(uid);
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (context) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Large videos',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                if (large.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(18),
                    child: Text(
                      'No standalone library videos over 50 MB were found.',
                    ),
                  )
                else
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: large.length,
                      itemBuilder: (context, index) {
                        final asset = large[index];
                        return ListTile(
                          leading: const Icon(Icons.video_file_outlined),
                          title: Text(
                            asset.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(formatMediaBytes(asset.bytes)),
                          trailing: IconButton(
                            tooltip: 'Delete this video',
                            icon: const Icon(Icons.delete_outline_rounded),
                            onPressed: () async {
                              final confirm = await showDialog<bool>(
                                context: context,
                                builder: (context) => AlertDialog(
                                  title: const Text('Delete video?'),
                                  content: Text(
                                    'This permanently deletes ${asset.name}.',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(context, false),
                                      child: const Text('Cancel'),
                                    ),
                                    FilledButton.tonal(
                                      onPressed: () =>
                                          Navigator.pop(context, true),
                                      child: const Text('Delete'),
                                    ),
                                  ],
                                ),
                              );
                              if (confirm != true) return;
                              try {
                                await _repository.deleteAsset(uid, asset.path);
                                if (context.mounted) Navigator.pop(context);
                                await _load();
                              } catch (error) {
                                if (context.mounted) {
                                  _showMediaError(context, error);
                                }
                              }
                            },
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    } catch (error) {
      if (mounted) _showMediaError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final totalBytes = _assets.fold<int>(
      0,
      (total, asset) => total + asset.bytes,
    );
    final categories = <String, int>{};
    for (final asset in _assets) {
      final category = mediaAssetCategory(asset);
      categories[category] = (categories[category] ?? 0) + asset.bytes;
    }
    final largest = _assets.where((asset) => asset.isVideo).toList()
      ..sort((a, b) => b.bytes.compareTo(a.bytes));
    return Scaffold(
      backgroundColor: _surface,
      appBar: AppBar(
        backgroundColor: context.palette.surface,
        foregroundColor: _ink,
        elevation: 0,
        leading: IconButton(
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: AppBarTitleWithLogo(
          child: const Text(
            'Cloudinary Storage',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh usage',
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _violet))
          : _error != null
          ? _EmptyState(
              icon: Icons.cloud_off_outlined,
              title: _error!,
              action: 'Retry',
              onAction: _load,
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _StorageUsageCard(bytes: totalBytes, files: _assets.length),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Storage Breakdown',
                          style: TextStyle(
                            color: _ink,
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      Text(
                        '${_assets.length} files',
                        style: const TextStyle(color: _muted, fontSize: 12),
                      ),
                    ],
                  ),
                  const SizedBox(height: 9),
                  if (categories.isEmpty)
                    const _InfoCard(
                      text:
                          'No media objects were found in your Cloudinary folders.',
                    )
                  else
                    ...categories.entries.map(
                      (entry) => _StorageBreakdownRow(
                        title: entry.key,
                        bytes: entry.value,
                        totalBytes: totalBytes,
                      ),
                    ),
                  const SizedBox(height: 20),
                  const Text(
                    'Free Up Space',
                    style: TextStyle(
                      color: _ink,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _StorageAction(
                    icon: Icons.video_library_outlined,
                    title: 'Review large videos',
                    subtitle: largest.isEmpty
                        ? 'No large videos found'
                        : '${largest.length} library video(s) · largest ${formatMediaBytes(largest.first.bytes)}',
                    onTap: _reviewLargeVideos,
                  ),
                  _StorageAction(
                    icon: Icons.photo_library_outlined,
                    title: 'Open Media Library',
                    subtitle: 'Review and delete files you own',
                    onTap: () => context.push('/media/library'),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'This view totals files discoverable in your Cloudinary folders. Device cache usage is not included.',
                      style: TextStyle(color: _muted, fontSize: 11),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _StorageUsageCard extends StatelessWidget {
  const _StorageUsageCard({required this.bytes, required this.files});
  final int bytes;
  final int files;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF3B2089), Color(0xFF6735CF)],
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            width: 82,
            height: 82,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .14),
              borderRadius: BorderRadius.circular(22),
            ),
            child: const Icon(
              Icons.storage_rounded,
              color: Color(0xFFD8C2FF),
              size: 38,
            ),
          ),
          const SizedBox(width: 17),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Total Cloudinary Storage Used',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
                const SizedBox(height: 4),
                Text(
                  formatMediaBytes(bytes),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 22,
                  ),
                ),
                Text(
                  '${NumberFormat.decimalPattern().format(files)} media files found',
                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StorageBreakdownRow extends StatelessWidget {
  const _StorageBreakdownRow({
    required this.title,
    required this.bytes,
    required this.totalBytes,
  });
  final String title;
  final int bytes;
  final int totalBytes;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(
      color: context.palette.surface,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: _line),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              title == 'Videos' || title == 'Reels'
                  ? Icons.play_circle_outline_rounded
                  : title == 'Stories'
                  ? Icons.auto_awesome_outlined
                  : Icons.image_outlined,
              color: _violet,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  color: _ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              formatMediaBytes(bytes),
              style: const TextStyle(
                color: _violet,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 9),
        LinearProgressIndicator(
          value: totalBytes == 0 ? 0 : bytes / totalBytes,
          minHeight: 6,
          borderRadius: BorderRadius.circular(8),
          color: _violet,
          backgroundColor: const Color(0xFFECEAF5),
        ),
      ],
    ),
  );
}

class _StorageAction extends StatelessWidget {
  const _StorageAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    color: context.palette.surface,
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: const BorderSide(color: _line),
    ),
    child: ListTile(
      leading: CircleAvatar(
        backgroundColor: const Color(0xFFF0EAFF),
        child: Icon(icon, color: _violet),
      ),
      title: Text(
        title,
        style: const TextStyle(color: _ink, fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(color: _muted, fontSize: 11),
      ),
      trailing: const Icon(Icons.chevron_right_rounded, color: _muted),
      onTap: onTap,
    ),
  );
}

/// Admin claims unlock the shared moderation queue. Without that claim this
/// route only shows the signed-in user's own reports, as allowed by Firestore.
class ModerationCenterScreen extends StatefulWidget {
  const ModerationCenterScreen({super.key});

  @override
  State<ModerationCenterScreen> createState() => _ModerationCenterScreenState();
}

class _ModerationCenterScreenState extends State<ModerationCenterScreen> {
  bool _loading = true;
  bool _admin = false;
  String? _error;
  List<QueryDocumentSnapshot<Map<String, dynamic>>> _reports = const [];
  String _filter = 'all';

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      setState(() {
        _loading = false;
        _error = 'Sign in to view reports.';
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final token = await user.getIdTokenResult(true);
      final admin = token.claims?['admin'] == true;
      final collection = FirebaseFirestore.instance.collection('reports');
      List<QueryDocumentSnapshot<Map<String, dynamic>>> reports;
      if (admin) {
        final snapshot = await collection
            .orderBy('createdAt', descending: true)
            .limit(100)
            .get();
        reports = snapshot.docs;
      } else {
        final results = await Future.wait([
          collection.where('reporterUid', isEqualTo: user.uid).limit(100).get(),
          collection.where('reporterId', isEqualTo: user.uid).limit(100).get(),
        ]);
        final unique = <String, QueryDocumentSnapshot<Map<String, dynamic>>>{};
        for (final result in results) {
          for (final report in result.docs) {
            unique[report.id] = report;
          }
        }
        reports = unique.values.toList();
        reports.sort((a, b) => _createdAt(b).compareTo(_createdAt(a)));
      }
      if (!mounted) return;
      setState(() {
        _admin = admin;
        _reports = reports;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  DateTime _createdAt(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final value = doc.data()['createdAt'];
    return value is Timestamp
        ? value.toDate()
        : DateTime.fromMillisecondsSinceEpoch(0);
  }

  Future<void> _updateStatus(
    QueryDocumentSnapshot<Map<String, dynamic>> report,
    String status,
  ) async {
    final uid = _currentUid;
    if (uid == null || !_admin) return;
    try {
      await report.reference.update({
        'status': status,
        'reviewedAt': FieldValue.serverTimestamp(),
        'reviewedByUid': uid,
      });
      await _load();
    } catch (error) {
      if (mounted) _showMediaError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pending = _reports.where((r) => _status(r) == 'pending').length;
    final reviewing = _reports
        .where((r) => _status(r) == 'under_review')
        .length;
    final resolved = _reports
        .where((r) => _status(r) == 'resolved' || _status(r) == 'dismissed')
        .length;
    final categories = <String, int>{};
    for (final report in _reports) {
      final data = report.data();
      final category =
          (data['category'] as String? ?? data['reason'] as String? ?? 'Other')
              .trim();
      categories[category.isEmpty ? 'Other' : category] =
          (categories[category.isEmpty ? 'Other' : category] ?? 0) + 1;
    }
    final filtered = _reports
        .where(
          (r) =>
              _filter == 'all' ||
              (_filter == 'resolved'
                  ? _status(r) == 'resolved' || _status(r) == 'dismissed'
                  : _status(r) == _filter),
        )
        .toList();
    return Scaffold(
      backgroundColor: _surface,
      appBar: AppBar(
        backgroundColor: context.palette.surface,
        foregroundColor: _ink,
        elevation: 0,
        leading: IconButton(
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: AppBarTitleWithLogo(
          child: Text(
            _admin ? 'Moderation Center' : 'My Reports',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh reports',
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _violet))
          : _error != null
          ? _EmptyState(
              icon: Icons.cloud_off_outlined,
              title: 'Reports could not be loaded. $_error',
              action: 'Retry',
              onAction: _load,
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    _admin
                        ? 'Review reports submitted by the community.'
                        : 'Only reports submitted from this account are visible here.',
                    style: const TextStyle(color: _muted, fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _ReportMetric(
                        label: 'Pending',
                        count: pending,
                        color: const Color(0xFFE9A227),
                      ),
                      _ReportMetric(
                        label: 'In Review',
                        count: reviewing,
                        color: _violet,
                      ),
                      _ReportMetric(
                        label: 'Resolved',
                        count: resolved,
                        color: const Color(0xFF27A772),
                      ),
                      _ReportMetric(
                        label: 'Loaded',
                        count: _reports.length,
                        color: _ink,
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _admin ? 'Moderation Queue' : 'Submitted Reports',
                          style: const TextStyle(
                            color: _ink,
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      DropdownButton<String>(
                        value: _filter,
                        underline: const SizedBox.shrink(),
                        items: const [
                          DropdownMenuItem(value: 'all', child: Text('All')),
                          DropdownMenuItem(
                            value: 'pending',
                            child: Text('Pending'),
                          ),
                          DropdownMenuItem(
                            value: 'under_review',
                            child: Text('In review'),
                          ),
                          DropdownMenuItem(
                            value: 'resolved',
                            child: Text('Resolved'),
                          ),
                        ],
                        onChanged: (value) =>
                            setState(() => _filter = value ?? 'all'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 9),
                  if (!_admin)
                    const _InfoCard(
                      text:
                          'Community-wide moderation actions require an administrator account.',
                    ),
                  if (filtered.isEmpty)
                    _InfoCard(
                      text: _admin
                          ? 'No reports match this filter.'
                          : 'No reports were submitted from this account.',
                    ),
                  ...filtered.map(
                    (report) => _ReportCard(
                      report: report,
                      createdAt: _createdAt(report),
                      canModerate: _admin,
                      onStatus: (status) => _updateStatus(report, status),
                    ),
                  ),
                  if (_reports.isNotEmpty) ...[
                    const SizedBox(height: 15),
                    const Text(
                      'Report Categories',
                      style: TextStyle(
                        color: _ink,
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...categories.entries.map(
                      (entry) =>
                          _CategoryRow(label: entry.key, count: entry.value),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}

String _status(QueryDocumentSnapshot<Map<String, dynamic>> report) =>
    report.data()['status'] as String? ?? 'pending';

class _ReportMetric extends StatelessWidget {
  const _ReportMetric({
    required this.label,
    required this.count,
    required this.color,
  });
  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      margin: const EdgeInsets.only(right: 6),
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: _line),
      ),
      child: Column(
        children: [
          Text(
            '$count',
            style: TextStyle(
              color: color,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _muted, fontSize: 9.5),
          ),
        ],
      ),
    ),
  );
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({
    required this.report,
    required this.createdAt,
    required this.canModerate,
    required this.onStatus,
  });
  final QueryDocumentSnapshot<Map<String, dynamic>> report;
  final DateTime createdAt;
  final bool canModerate;
  final ValueChanged<String> onStatus;

  @override
  Widget build(BuildContext context) {
    final data = report.data();
    final reason = data['reason'] as String? ?? 'Reason not supplied';
    final type =
        data['type'] as String? ?? data['targetType'] as String? ?? 'content';
    final status = data['status'] as String? ?? 'pending';
    final targetUid =
        data['reportedUid'] as String? ??
        data['authorId'] as String? ??
        data['targetUid'] as String?;
    final color = status == 'resolved' || status == 'dismissed'
        ? const Color(0xFF27A772)
        : status == 'under_review'
        ? _violet
        : const Color(0xFFE9A227);
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: const Color(0xFFF0ECFC),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  type == 'comment'
                      ? Icons.mode_comment_outlined
                      : Icons.flag_outlined,
                  color: _violet,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      reason,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _ink,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${_humanize(type)}${targetUid == null ? '' : ' · $targetUid'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: _muted, fontSize: 10.5),
                    ),
                    Text(
                      createdAt.millisecondsSinceEpoch == 0
                          ? 'Date unavailable'
                          : DateFormat.yMMMd().add_jm().format(createdAt),
                      style: const TextStyle(color: _muted, fontSize: 10.5),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: .1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _humanize(status),
                  style: TextStyle(
                    color: color,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (canModerate) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 7,
              runSpacing: 4,
              children: [
                OutlinedButton(
                  onPressed: status == 'under_review' || status == 'resolved'
                      ? null
                      : () => onStatus('under_review'),
                  child: const Text('Review'),
                ),
                OutlinedButton(
                  onPressed: status == 'dismissed'
                      ? null
                      : () => onStatus('dismissed'),
                  child: const Text('Dismiss'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: _violet),
                  onPressed: status == 'resolved'
                      ? null
                      : () => onStatus('resolved'),
                  child: const Text('Resolve'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({required this.label, required this.count});
  final String label;
  final int count;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 6),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: context.palette.surface,
      borderRadius: BorderRadius.circular(11),
      border: Border.all(color: _line),
    ),
    child: Row(
      children: [
        const Icon(Icons.flag_outlined, color: _violet, size: 19),
        const SizedBox(width: 8),
        Expanded(
          child: Text(label, style: const TextStyle(color: _ink, fontSize: 12)),
        ),
        Text(
          '$count',
          style: const TextStyle(color: _violet, fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );
}

String _humanize(String value) => value
    .replaceAll('_', ' ')
    .split(' ')
    .where((word) => word.isNotEmpty)
    .map((word) => '${word[0].toUpperCase()}${word.substring(1)}')
    .join(' ');
