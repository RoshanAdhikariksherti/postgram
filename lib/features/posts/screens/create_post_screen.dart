import 'dart:io';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart' show User;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/widgets/media_size_guard.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/drafts/models/draft_model.dart';
import 'package:postgram/features/drafts/repositories/draft_repository.dart';
import 'package:postgram/features/posts/models/composer_state.dart';
import 'package:postgram/features/posts/repositories/post_repository.dart';
import 'package:postgram/features/posts/screens/audience_selection_screen.dart';
import 'package:postgram/features/posts/utils/composer_parser.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';
import 'package:postgram/screens/mention_people_screen.dart';
import 'package:postgram/shared/models/post_model.dart';
import 'package:postgram/shared/models/user_profile.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// The post composer.
///
/// Every attachment the design offers is wired to a real backend call:
/// media is uploaded to Cloudinary, the caption is parsed for hashtags and
/// mentions, tagged people, location, poll, audience and the schedule are
/// stored on the post document.
class CreatePostScreen extends ConsumerStatefulWidget {
  const CreatePostScreen({
    super.key,
    this.initialVideo,
    this.initialFiles,
    this.initialDraft,
    this.initialAudience,
  });

  final File? initialVideo;
  final List<File>? initialFiles;

  /// A draft that is reopened for editing.
  final DraftModel? initialDraft;

  /// Audience pre-selected from the quick create sheet (falls back to public).
  final AudienceType? initialAudience;

  @override
  ConsumerState<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends ConsumerState<CreatePostScreen> {
  final _captionController = TextEditingController();
  final _spoilerController = TextEditingController();
  final _picker = ImagePicker();

  final List<XFile> _imageFiles = [];
  final List<String> _remoteMedia = [];
  final List<UserProfile> _taggedPeople = [];

  XFile? _videoFile;

  /// A video that was already uploaded to a remote URL (restored from a draft).
  /// Published without re-uploading via createPost's existingVideoUrl path.
  String? _remoteVideoUrl;
  Map<String, dynamic>? _location;
  PostPollDraft? _poll;
  AudienceType _audience = AudienceType.public;
  DateTime? _scheduledFor;
  bool _isSensitive = false;
  bool _publishing = false;
  bool _savingDraft = false;

  /// The id of the draft being edited (empty for a brand-new draft), so saving
  /// updates in place instead of creating a duplicate.
  String _draftId = '';

  /// Composer signature captured right after restore, used to decide whether
  /// there is unsaved work to auto-save when the screen is left.
  String _initialSignature = '';
  bool _captionBold = false;
  bool _captionItalic = false;
  bool _captionUnderline = false;

  @override
  void initState() {
    super.initState();
    final files = widget.initialFiles;
    if (files != null && files.isNotEmpty) {
      _imageFiles.addAll(files.map((file) => XFile(file.path)));
    }
    final video = widget.initialVideo;
    if (video != null) {
      _videoFile = XFile(video.path);
    }
    final initialAudience = widget.initialAudience;
    if (initialAudience != null) {
      _audience = initialAudience;
    }
    final draft = widget.initialDraft;
    if (draft != null && draft.id.isNotEmpty) {
      _draftId = draft.id;
    }
    _restoreDraft();
  }

  /// Puts a saved draft back into the composer.
  void _restoreDraft() {
    final draft = widget.initialDraft;
    if (draft == null) {
      _initialSignature = _mediaSignature();
      return;
    }
    _captionController.text = draft.content;
    final snapshot = draft.composerSnapshot;
    if (snapshot == null) {
      // Legacy draft without a snapshot: fall back to the top-level fields.
      _remoteMedia.addAll(draft.mediaUrls);
      _initialSignature = _mediaSignature();
      return;
    }
    final restored = PostComposerSnapshot.fromMap(snapshot);
    _remoteMedia.addAll(restored.mediaUrls);
    final videoUrl = restored.videoUrl;
    if (videoUrl != null && videoUrl.isNotEmpty) {
      _remoteVideoUrl = videoUrl;
    }
    _audience = switch (restored.audience) {
      'followers' => AudienceType.followers,
      'close_friends' => AudienceType.closeFriends,
      'only_me' => AudienceType.onlyMe,
      _ => AudienceType.public,
    };
    _scheduledFor = restored.scheduledFor;
    _isSensitive = restored.isSensitive;
    _spoilerController.text = restored.spoilerText ?? '';
    _poll = restored.poll;
    final location = restored.location;
    if (location != null && location.isNotEmpty) {
      _location = {'name': location};
    }
    // Tagged people are stored as uid list; hydrate them back into chips.
    _restoreTaggedPeople(restored.taggedUserIds);
  }

  /// Fetches the profiles for the draft's tagged uids and shows them as chips.
  Future<void> _restoreTaggedPeople(List<String> uids) async {
    if (uids.isEmpty) {
      _initialSignature = _mediaSignature();
      return;
    }
    final repo = ref.read(profileRepositoryProvider);
    final fetched = await Future.wait(
      uids.map((uid) => repo.getUserProfile(uid)),
    );
    if (!mounted) return;
    setState(() {
      for (final profile in fetched) {
        if (profile != null &&
            profile.uid.isNotEmpty &&
            _taggedPeople.every((u) => u.uid != profile.uid)) {
          _taggedPeople.add(profile);
        }
      }
    });
    _initialSignature = _mediaSignature();
  }

  /// A stable string describing the current composer contents, used to detect
  /// unsaved edits for auto-save on exit.
  String _mediaSignature() {
    return <String>[
      _captionController.text,
      for (final f in _imageFiles) f.path,
      for (final m in _remoteMedia) m,
      _videoFile?.path ?? '',
      _remoteVideoUrl ?? '',
      _poll?.toMap().toString() ?? '',
      _location?['name']?.toString() ?? '',
      _audienceValue,
      _scheduledFor?.toIso8601String() ?? '',
      _taggedPeople.map((u) => u.uid).join(','),
      _isSensitive ? '1' : '0',
      _spoilerController.text,
    ].join('|');
  }

  @override
  void dispose() {
    _captionController.dispose();
    _spoilerController.dispose();
    super.dispose();
  }

  // ==========================================================================
  // MEDIA
  // ==========================================================================

  Future<void> _pickImages() async {
    try {
      final picked = await _picker.pickMultiImage();
      if (picked.isEmpty) return;
      if (!mounted) return;
      for (final file in picked) {
        if (rejectOversizedMedia(
          context,
          file,
          maxBytes: MediaSizeLimits.postMaxImageBytes,
          mediaLabel: 'photo',
        )) {
          return;
        }
      }
      const compression = MediaCompressionService();
      final compressedFiles = <XFile>[];
      for (final file in picked) {
        final result = await compression.compressImageFile(
          File(file.path),
          fileName: file.name,
          writeTempFile: true,
        );
        compressedFiles.add(XFile(result.tempFilePath ?? file.path));
      }
      if (!mounted) return;
      setState(() => _imageFiles.addAll(compressedFiles));
    } catch (error) {
      _feedback('Could not open the photo library: $error');
    }
  }

  Future<void> _pickVideo() async {
    try {
      final picked = await _picker.pickVideo(
        source: ImageSource.gallery,
        maxDuration: const Duration(minutes: 5),
      );
      if (picked == null || !mounted) return;
      if (rejectOversizedMedia(
        context,
        picked,
        maxBytes: MediaSizeLimits.postMaxVideoBytes,
        mediaLabel: 'video',
      )) {
        return;
      }
      final result = await const MediaCompressionService().compressVideoFile(
        File(picked.path),
        fileName: picked.name,
      );
      if (!mounted) return;
      setState(() {
        _videoFile = XFile(result.tempFilePath ?? picked.path);
        _remoteVideoUrl = null;
      });
    } catch (error) {
      _feedback('Could not open the video library: $error');
    }
  }

  Future<void> _pickGif() async {
    final gif = await context.push<String>('/gif-picker');
    if (gif == null || gif.isEmpty) return;
    setState(() => _remoteMedia.add(gif));
  }

  void _removeMedia(int index) {
    setState(() {
      if (index < _imageFiles.length) {
        _imageFiles.removeAt(index);
      } else {
        _remoteMedia.removeAt(index - _imageFiles.length);
      }
    });
  }

  void _removeVideo() {
    setState(() {
      _videoFile = null;
      _remoteVideoUrl = null;
    });
  }

  // ==========================================================================
  // ATTACHMENTS
  // ==========================================================================

  Future<void> _chooseAudience() async {
    final picked = await context.push<AudienceType>(
      '/audience-selection',
      extra: {'initialSelection': _audience},
    );
    if (picked == null) return;
    setState(() => _audience = picked);
  }

  Future<void> _chooseLocation() async {
    final picked = await context.push<Map<String, dynamic>>('/add-location');
    if (picked == null) return;
    final name = picked['name'] as String?;
    if (name == null || name.isEmpty) return;
    setState(() => _location = picked);
  }

  Future<void> _tagPeople() async {
    final previewImageFile = _imageFiles.isEmpty ? null : _imageFiles.first;
    final previewImageUrl = previewImageFile == null && _remoteMedia.isNotEmpty
        ? _remoteMedia.first
        : null;
    final extra = <String, Object>{
      if (previewImageFile != null) 'previewImageFile': previewImageFile,
      if (previewImageUrl != null) 'previewImageUrl': previewImageUrl,
    };
    final picked = await context.push<List<UserProfile>>(
      '/tag-people',
      extra: extra.isEmpty ? null : extra,
    );
    if (picked == null) return;
    setState(() {
      for (final user in picked) {
        if (!_taggedPeople.any((existing) => existing.uid == user.uid)) {
          _taggedPeople.add(user);
        }
      }
    });
  }

  Future<void> _createPoll() async {
    final draft = await context.push<PostPollDraft>(
      '/polls/editor',
      extra: {'attach': true},
    );
    if (draft == null) return;
    setState(() => _poll = draft);
  }

  Future<void> _openMentionPicker() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MentionPeopleScreen(
          currentText: _captionController.text,
          onMentionsSelected: (users) {
            final existing = ComposerParser.extractMentions(
              _captionController.text,
            ).toSet();
            final additions = users
                .map((u) => u.username)
                .where((name) => !existing.contains(name))
                .map((name) => '@$name ')
                .join();
            if (additions.isNotEmpty) _insertAtCaptionCursor(additions);
          },
        ),
      ),
    );
  }

  void _insertAtCaptionCursor(String value) {
    final text = _captionController.text;
    final selection = _captionController.selection;
    final start = selection.isValid ? selection.start : text.length;
    final end = selection.isValid ? selection.end : text.length;
    final updated = text.replaceRange(start, end, value);
    _captionController.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: start + value.length),
    );
    setState(() {});
  }

  Future<void> _insertCaptionLink() async {
    final linkController = TextEditingController();
    final link = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Add a link'),
        content: TextField(
          controller: linkController,
          autofocus: true,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(
            hintText: 'https://example.com',
            prefixIcon: Icon(Icons.link_rounded),
          ),
          onSubmitted: (value) => Navigator.of(dialogContext).pop(value.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(linkController.text.trim()),
            child: const Text('Insert'),
          ),
        ],
      ),
    );
    linkController.dispose();
    if (link == null || link.isEmpty || !mounted) return;
    _insertAtCaptionCursor(link);
  }

  Future<void> _chooseSchedule() async {
    final snapshot = _snapshot;
    final scheduled = await context.push<PostModel>(
      '/schedule-post',
      extra: {'post': snapshotToPostModel(snapshot)},
    );
    if (scheduled == null) return;
    final when = scheduled.scheduledFor;
    if (when == null) return;
    setState(() => _scheduledFor = when);
  }

  // ==========================================================================
  // AUTH HELPERS
  // ==========================================================================

  /// The signed-in user, or `null` when Firebase is not available yet.
  User? _currentUser() {
    try {
      return ref.read(authRepositoryProvider).currentUser;
    } catch (_) {
      return null;
    }
  }

  /// The profile of the signed-in user, or `null`.
  Future<UserProfile?> _currentProfile() async {
    final user = _currentUser();
    if (user == null) return null;
    try {
      return await ref.read(profileRepositoryProvider).getUserProfile(user.uid);
    } catch (_) {
      return null;
    }
  }

  // ==========================================================================
  // STATE
  // ==========================================================================

  String get _caption => _captionController.text.trim();

  List<String> get _hashtags => ComposerParser.normalizeHashtags(
    ComposerParser.extractHashtags(_caption),
  );

  List<String> get _mentions => ComposerParser.normalizeMentions(
    ComposerParser.extractMentions(_caption),
  );

  String get _audienceValue => switch (_audience) {
    AudienceType.public => 'public',
    AudienceType.followers => 'followers',
    AudienceType.closeFriends => 'close_friends',
    AudienceType.onlyMe => 'only_me',
  };

  String get _audienceLabel => switch (_audience) {
    AudienceType.public => 'Everyone',
    AudienceType.followers => 'Followers',
    AudienceType.closeFriends => 'Close friends',
    AudienceType.onlyMe => 'Only me',
  };

  PostComposerSnapshot get _snapshot => PostComposerSnapshot(
    content: _caption,
    hashtags: _hashtags,
    mentions: _mentions,
    taggedUserIds: _taggedPeople.map((user) => user.uid).toList(),
    location: _location?['name'] as String?,
    audience: _audienceValue,
    scheduledFor: _scheduledFor,
    isSensitive: _isSensitive,
    spoilerText: _spoilerController.text.trim().isEmpty
        ? null
        : _spoilerController.text.trim(),
    poll: _poll,
  );

  /// Converts a composer snapshot into the post model the schedule screen
  /// expects.
  static PostModel snapshotToPostModel(PostComposerSnapshot snapshot) {
    return PostModel(
      id: '',
      authorUid: '',
      authorUsername: '',
      authorDisplayName: '',
      content: snapshot.content,
      hashtags: snapshot.hashtags,
      mentions: snapshot.mentions,
      taggedUserIds: snapshot.taggedUserIds,
      location: snapshot.location,
      audience: snapshot.audience,
      scheduledFor: snapshot.scheduledFor,
      isSensitive: snapshot.isSensitive,
      spoilerText: snapshot.spoilerText,
      pollOptions: snapshot.poll?.toPollOptions(),
      createdAt: DateTime.now(),
    );
  }

  bool get _canPublish =>
      _caption.isNotEmpty ||
      _imageFiles.isNotEmpty ||
      _remoteMedia.isNotEmpty ||
      _videoFile != null ||
      _remoteVideoUrl != null;

  // ==========================================================================
  // PUBLISH
  // ==========================================================================

  Future<void> _publish() async {
    if (_publishing) return;
    final user = _currentUser();
    if (user == null) {
      context.go('/login');
      return;
    }
    if (!_canPublish) {
      _feedback('Write something or add media first.');
      return;
    }

    setState(() => _publishing = true);
    try {
      final profile = await _currentProfile();
      final username =
          profile?.username ?? (user.email?.split('@').first ?? 'user');
      final displayName =
          profile?.displayName ??
          (user.displayName ?? profile?.username ?? 'Postgram User');

      if (_scheduledFor != null) {
        final uploaded = await ref
            .read(postRepositoryProvider)
            .uploadMedia(
              authorUid: user.uid,
              images: _imageFiles,
              video: _videoFile,
              existingVideoUrl: _videoFile == null ? _remoteVideoUrl : null,
            );
        final payload = _snapshot.copyWith(
          mediaUrls: uploaded.mediaUrls,
          videoUrl: uploaded.videoUrl ?? _remoteVideoUrl,
        );
        await ref
            .read(postRepositoryProvider)
            .schedulePost(
              ownerUid: user.uid,
              ownerUsername: username,
              ownerDisplayName: displayName,
              ownerPhotoUrl: profile?.photoUrl ?? user.photoURL,
              payload: payload,
              scheduledFor: _scheduledFor!,
            );
        if (!mounted) return;
        _feedback('Post scheduled for ${_scheduledFor!.toLocal()}.');
        context.pop();
        return;
      }

      final repository = ref.read(postRepositoryProvider);
      final restoredDraft = widget.initialDraft;

      // The real publishing happens inside the publishing screen so its
      // progress UI is driven by the actual upload events.
      Future<PostModel> publishJob(void Function(double) onProgress) async {
        final post = await repository.createPost(
          authorUid: user.uid,
          authorUsername: username,
          authorDisplayName: displayName,
          authorPhotoUrl: profile?.photoUrl ?? user.photoURL,
          authorIsVerified: profile?.isVerified ?? false,
          content: _caption,
          images: _imageFiles,
          video: _videoFile,
          videoUrl: _videoFile == null ? _remoteVideoUrl : null,
          mediaUrls: _remoteMedia,
          hashtags: _hashtags,
          mentions: _mentions,
          taggedUserIds: _taggedPeople.map((user) => user.uid).toList(),
          taggedUsernames: _taggedPeople
              .map((user) => user.username)
              .where((username) => username.isNotEmpty)
              .toList(),
          location: _location?['name'] as String?,
          audience: _audienceValue,
          isSensitive: _isSensitive,
          spoilerText: _spoilerController.text.trim().isEmpty
              ? null
              : _spoilerController.text.trim(),
          poll: _poll,
          onProgress: onProgress,
        );
        if (restoredDraft != null && restoredDraft.id.isNotEmpty) {
          await ref
              .read(draftRepositoryProvider)
              .deleteDraft(restoredDraft.uid, restoredDraft.id);
        }
        return post;
      }

      if (!mounted) return;
      context.pushReplacement('/publishing-post', extra: publishJob);
    } catch (error) {
      if (!mounted) return;
      _feedback('Could not publish the post: $error');
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  Future<void> _saveDraft({bool silent = false}) async {
    if (_savingDraft) return;
    final user = _currentUser();
    if (user == null) {
      if (!silent) context.go('/login');
      return;
    }
    setState(() => _savingDraft = true);
    try {
      final profile = await _currentProfile();
      final uploaded = await ref
          .read(postRepositoryProvider)
          .uploadMedia(
            authorUid: user.uid,
            images: _imageFiles,
            video: _videoFile,
            // Reuse a video that was already uploaded (restored draft) when the
            // user did not pick a new local one.
            existingVideoUrl: _videoFile == null ? _remoteVideoUrl : null,
          );
      final resolvedVideoUrl = uploaded.videoUrl ?? _remoteVideoUrl;
      final snapshot = _snapshot.copyWith(
        mediaUrls: [...uploaded.mediaUrls, ..._remoteMedia],
        videoUrl: resolvedVideoUrl,
      );
      final now = DateTime.now();
      final draft = DraftModel(
        id: _draftId,
        uid: user.uid,
        username:
            profile?.username ?? (user.email?.split('@').first ?? 'user'),
        displayName: profile?.displayName ?? user.displayName ?? 'User',
        photoUrl: profile?.photoUrl ?? user.photoURL,
        content: snapshot.content,
        location: snapshot.location,
        mediaUrls: snapshot.mediaUrls,
        hashtags: snapshot.hashtags,
        mentions: snapshot.mentions,
        createdAt: widget.initialDraft?.createdAt ?? now,
        updatedAt: now,
        composerSnapshot: snapshot.toMap(),
      );
      final repo = ref.read(draftRepositoryProvider);
      if (_draftId.isNotEmpty) {
        final updated = await repo.updateDraft(draft);
        _draftId = updated.id;
      } else {
        final saved = await repo.saveDraft(draft);
        _draftId = saved.id;
      }
      // Mark the composer as saved so leaving does not auto-save again.
      _initialSignature = _mediaSignature();
      if (!mounted) return;
      if (!silent) {
        _feedback('Draft saved.');
        context.pop();
      }
    } catch (error) {
      if (!mounted) return;
      if (!silent) _feedback('Could not save the draft: $error');
    } finally {
      if (mounted) setState(() => _savingDraft = false);
    }
  }

  /// Auto-saves unsaved work when the composer is dismissed, so a draft is
  /// never silently lost. Returns nothing; the pop is handled by PopScope.
  Future<void> _autoSaveIfDirty() async {
    if (_publishing || _savingDraft) return;
    if (!_canPublish) return;
    if (_mediaSignature() == _initialSignature) return;
    await _saveDraft(silent: true);
  }

  /// Back-button handler: persist any unsaved work, then leave.
  Future<void> _handleExit() async {
    await _autoSaveIfDirty();
    if (!mounted) return;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/home');
    }
  }

  void _feedback(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  // ==========================================================================
  // UI
  // ==========================================================================

  @override
  Widget build(BuildContext context) {
    final totalMedia = _imageFiles.length + _remoteMedia.length;

    return Scaffold(
      backgroundColor: context.palette.surface,
      appBar: AppBar(
        backgroundColor: context.palette.surface,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new,
            color: context.palette.textPrimary,
            size: 20,
          ),
          onPressed: _handleExit,
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [context.palette.brand, context.palette.brand],
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.send_rounded,
                color: context.palette.onBrand,
                size: 16,
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                'Postgram',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: context.palette.textPrimary,
                ),
              ),
            ),
          ],
        ),
        centerTitle: true,
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: ElevatedButton(
              onPressed: _publishing || !_canPublish ? null : _publish,
              style: ElevatedButton.styleFrom(
                backgroundColor: context.palette.brand,
                foregroundColor: context.palette.onBrand,
                disabledBackgroundColor: context.palette.brand.withValues(
                  alpha: 0.4,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 20),
                elevation: 0,
              ),
              child: Text(
                _publishing
                    ? '...'
                    : _scheduledFor != null
                    ? 'Schedule'
                    : 'Post',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Create Post',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: context.palette.textPrimary,
              ),
            ),
            const SizedBox(height: 14),
            _authorRow(),
            const SizedBox(height: 16),
            _captionBox(),
            const SizedBox(height: 8),
            _captionFormattingToolbar(),
            if (_hashtags.isNotEmpty || _mentions.isNotEmpty) ...[
              const SizedBox(height: 10),
              _detectedChips(),
            ],
            if (_isSensitive) ...[const SizedBox(height: 10), _spoilerField()],
            const SizedBox(height: 16),
            if (totalMedia > 0) _mediaRow(totalMedia),
            if (_videoFile != null || _remoteVideoUrl != null) ...[
              const SizedBox(height: 12),
              _videoPreview(),
            ],
            if (_poll != null) ...[const SizedBox(height: 12), _pollPreview()],
            if (_location != null) ...[
              const SizedBox(height: 12),
              _locationChip(),
            ],
            if (_taggedPeople.isNotEmpty) ...[
              const SizedBox(height: 12),
              _taggedChips(),
            ],
            if (_scheduledFor != null) ...[
              const SizedBox(height: 12),
              _scheduleChip(),
            ],
            const SizedBox(height: 18),
            _actionGrid(),
            const SizedBox(height: 18),
            _sensitiveToggle(),
            const SizedBox(height: 18),
            Row(
              children: [
                Flexible(
                  child: TextButton.icon(
                    onPressed: _savingDraft ? null : _saveDraft,
                    icon: const Icon(Icons.description_outlined, size: 18),
                    label: Text(_savingDraft ? 'Saving…' : 'Save draft',
                        overflow: TextOverflow.ellipsis),
                    style: TextButton.styleFrom(
                      foregroundColor: context.palette.brand,
                    ),
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () => setState(() {
                    _imageFiles.clear();
                    _remoteMedia.clear();
                    _videoFile = null;
                    _remoteVideoUrl = null;
                    _captionController.clear();
                    _poll = null;
                    _location = null;
                    _taggedPeople.clear();
                    _scheduledFor = null;
                    _isSensitive = false;
                    _spoilerController.clear();
                  }),
                  child: const Text('Clear'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: _publishing || !_canPublish ? null : _publish,
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.palette.brand,
                  foregroundColor: context.palette.onBrand,
                  disabledBackgroundColor: context.palette.brand.withValues(
                    alpha: 0.4,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(26),
                  ),
                  elevation: 6,
                  shadowColor: context.palette.brand.withValues(alpha: 0.4),
                ),
                child: Text(
                  _publishing
                      ? 'Posting...'
                      : _scheduledFor != null
                      ? 'Schedule post'
                      : 'Post',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _authorRow() {
    final user = _currentUser();
    return FutureBuilder<UserProfile?>(
      future: _currentProfile(),
      builder: (context, snapshot) {
        final profile = snapshot.data;
        final avatar = profile?.photoUrl ?? user?.photoURL;
        final username =
            profile?.username ??
            (user?.email?.split('@').first ?? 'your profile');
        return Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: context.palette.brandSoft,
              backgroundImage: avatar == null ? null : NetworkImage(avatar),
              child: avatar == null
                  ? Text(
                      username.isEmpty ? '?' : username[0].toUpperCase(),
                      style: TextStyle(
                        color: context.palette.brand,
                        fontWeight: FontWeight.w700,
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                username,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: context.palette.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 12),
            GestureDetector(
              onTap: _chooseAudience,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: context.palette.brandSoft,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.people_alt_rounded,
                      color: context.palette.brand,
                      size: 14,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _audienceLabel,
                      style: TextStyle(
                        color: context.palette.brand,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _captionBox() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.palette.borderStrong, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _captionController,
            maxLines: 5,
            maxLength: 500,
            style: TextStyle(
              fontSize: 15,
              color: context.palette.textPrimary,
              fontWeight: _captionBold ? FontWeight.w700 : FontWeight.normal,
              fontStyle: _captionItalic ? FontStyle.italic : FontStyle.normal,
              decoration: _captionUnderline
                  ? TextDecoration.underline
                  : TextDecoration.none,
            ),
            decoration: InputDecoration(
              hintText: "What's on your mind?",
              hintStyle: TextStyle(
                color: context.palette.textMuted,
                fontSize: 15,
              ),
              border: InputBorder.none,
              counterText: '',
              contentPadding: EdgeInsets.zero,
            ),
            onChanged: (_) => setState(() {}),
          ),
          Align(
            alignment: Alignment.bottomRight,
            child: Text(
              '${_captionController.text.length}/500',
              style: TextStyle(color: context.palette.textMuted, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _captionFormattingToolbar() {
    return Container(
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.palette.border),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          children: [
            _formatAction(
              icon: Icons.format_bold_rounded,
              label: 'Bold',
              selected: _captionBold,
              onTap: () => setState(() => _captionBold = !_captionBold),
            ),
            _formatAction(
              icon: Icons.format_italic_rounded,
              label: 'Italic',
              selected: _captionItalic,
              onTap: () => setState(() => _captionItalic = !_captionItalic),
            ),
            _formatAction(
              icon: Icons.format_underlined_rounded,
              label: 'Underline',
              selected: _captionUnderline,
              onTap: () =>
                  setState(() => _captionUnderline = !_captionUnderline),
            ),
            _formatAction(
              icon: Icons.format_list_bulleted_rounded,
              label: 'Bullets',
              onTap: () => _insertAtCaptionCursor('• '),
            ),
            _formatAction(
              icon: Icons.format_list_numbered_rounded,
              label: 'Numbered',
              onTap: () => _insertAtCaptionCursor('1. '),
            ),
            _formatAction(
              icon: Icons.link_rounded,
              label: 'Link',
              onTap: _insertCaptionLink,
            ),
            _formatAction(
              icon: Icons.tag_rounded,
              label: 'Hashtag',
              onTap: () => _insertAtCaptionCursor('#'),
            ),
            _formatAction(
              icon: Icons.alternate_email_rounded,
              label: 'Mention',
              onTap: _openMentionPicker,
            ),
          ],
        ),
      ),
    );
  }

  Widget _formatAction({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool selected = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Material(
        color: selected ? context.palette.brandSoft : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            width: 62,
            height: 58,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 21,
                  color: selected
                      ? context.palette.brand
                      : context.palette.textSecondary,
                ),
                const SizedBox(height: 3),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                  style: TextStyle(
                    fontSize: 9.5,
                    color: selected
                        ? context.palette.brand
                        : context.palette.textMuted,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _spoilerField() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: context.palette.cautionSoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.palette.caution),
      ),
      child: TextField(
        controller: _spoilerController,
        style: TextStyle(fontSize: 14, color: context.palette.textPrimary),
        decoration: InputDecoration(
          hintText: 'Add a warning for sensitive content',
          hintStyle: TextStyle(color: context.palette.textMuted, fontSize: 13),
          border: InputBorder.none,
          contentPadding: EdgeInsets.zero,
        ),
      ),
    );
  }

  Widget _detectedChips() {
    final chips = <Widget>[
      for (final tag in _hashtags)
        _chip('#$tag', context.palette.info, Icons.tag_rounded),
      for (final mention in _mentions)
        _chip(
          '@$mention',
          context.palette.brand,
          Icons.alternate_email_rounded,
        ),
    ];
    return Wrap(spacing: 8, runSpacing: 8, children: chips);
  }

  Widget _chip(String label, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _mediaRow(int totalMedia) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final previewHeight = totalMedia == 1
            ? (constraints.maxWidth * 1.25).clamp(280.0, 520.0)
            : 160.0;
        return Row(
          children: List.generate(totalMedia, (index) {
            return Expanded(
              child: Container(
                key: ValueKey('post-media-preview-$index'),
                margin: EdgeInsets.only(right: index == 0 ? 10 : 0),
                height: previewHeight,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: context.palette.shadow.withValues(alpha: 0.08),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (index < _imageFiles.length)
                        _phonePostImage(
                          Image.file(
                            File(_imageFiles[index].path),
                            fit: BoxFit.contain,
                          ),
                        )
                      else
                        _phonePostImage(
                          Image.network(
                            _remoteMedia[index - _imageFiles.length],
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stack) => Container(
                              color: context.palette.subtle,
                              child: Icon(
                                Icons.broken_image_outlined,
                                color: context.palette.textMuted,
                              ),
                            ),
                          ),
                        ),
                      Positioned(
                        top: 8,
                        right: 8,
                        child: GestureDetector(
                          onTap: () => _removeMedia(index),
                          child: Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: context.palette.shadow.withValues(
                                alpha: 0.6,
                              ),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.close,
                              color: context.palette.onBrand,
                              size: 14,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }

  Widget _phonePostImage(Widget image) {
    return ColoredBox(
      color: context.palette.background,
      child: Center(child: image),
    );
  }

  Widget _videoPreview() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.palette.background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.palette.border),
      ),
      child: Row(
        children: [
          Icon(Icons.movie_outlined, color: context.palette.brand),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _videoFile?.name ?? 'Video (saved)',
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                color: context.palette.textPrimary,
              ),
            ),
          ),
          IconButton(
            onPressed: _removeVideo,
            icon: Icon(Icons.close, color: context.palette.textMuted, size: 18),
          ),
        ],
      ),
    );
  }

  Widget _pollPreview() {
    final poll = _poll!;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.bar_chart_rounded, color: context.palette.positive),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  poll.question,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: context.palette.textPrimary,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => setState(() => _poll = null),
                icon: Icon(
                  Icons.close,
                  color: context.palette.textMuted,
                  size: 18,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (final option in poll.cleanedOptions)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '• $option',
                style: TextStyle(
                  fontSize: 13,
                  color: context.palette.textMuted,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _locationChip() {
    return _labelRow(
      icon: Icons.location_on_rounded,
      color: context.palette.negative,
      label: _location?['name'] as String? ?? 'Location',
      onRemove: () => setState(() => _location = null),
    );
  }

  Widget _scheduleChip() {
    return _labelRow(
      icon: Icons.schedule_rounded,
      color: context.palette.brand,
      label: 'Scheduled for ${_scheduledFor!.toLocal()}',
      onRemove: () => setState(() => _scheduledFor = null),
    );
  }

  Widget _labelRow({
    required IconData icon,
    required Color color,
    required String label,
    required VoidCallback onRemove,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: context.palette.background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.palette.border),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: context.palette.textPrimary,
              ),
            ),
          ),
          IconButton(
            onPressed: onRemove,
            icon: Icon(Icons.close, color: context.palette.textMuted, size: 18),
          ),
        ],
      ),
    );
  }

  Widget _taggedChips() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final user in _taggedPeople)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: context.palette.info.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.person_rounded,
                  size: 12,
                  color: context.palette.info,
                ),
                const SizedBox(width: 4),
                Text(
                  '@${user.username}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: context.palette.info,
                  ),
                ),
                GestureDetector(
                  onTap: () => setState(
                    () => _taggedPeople.removeWhere((u) => u.uid == user.uid),
                  ),
                  child: Padding(
                    padding: EdgeInsets.only(left: 4),
                    child: Icon(
                      Icons.close,
                      size: 12,
                      color: context.palette.info,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _sensitiveToggle() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: context.palette.background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.palette.border),
      ),
      child: Row(
        children: [
          Icon(Icons.shield_outlined, color: context.palette.brand, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Sensitive content',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: context.palette.textPrimary,
              ),
            ),
          ),
          Switch(
            value: _isSensitive,
            onChanged: (value) => setState(() => _isSensitive = value),
            activeThumbColor: context.palette.brand,
          ),
        ],
      ),
    );
  }

  Widget _actionGrid() {
    final actions = <List<Object>>[
      [Icons.image_rounded, context.palette.brand, 'Photos', _pickImages],
      [Icons.videocam_rounded, context.palette.positive, 'Video', _pickVideo],
      [Icons.bar_chart_rounded, context.palette.positive, 'Poll', _createPoll],
      [
        Icons.location_on_rounded,
        context.palette.negative,
        'Location',
        _chooseLocation,
      ],
      [Icons.person_rounded, context.palette.info, 'Tag', _tagPeople],
      [
        Icons.people_alt_rounded,
        context.palette.brand,
        'Audience',
        _chooseAudience,
      ],
      [
        Icons.schedule_rounded,
        context.palette.brand,
        'Schedule',
        _chooseSchedule,
      ],
      [Icons.gif_rounded, context.palette.caution, 'GIF', _pickGif],
    ];

    return Column(
      children: [
        for (var row = 0; row < 2; row++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                for (var column = 0; column < 4; column++)
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: column == 3 ? 0 : 10),
                      child: _actionCard(actions[row * 4 + column]),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _actionCard(List<Object> action) {
    final icon = action[0] as IconData;
    final color = action[1] as Color;
    final label = action[2] as String;
    final onTap = action[3] as VoidCallback;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: context.palette.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: context.palette.border),
          boxShadow: [
            BoxShadow(
              color: context.palette.shadow.withValues(alpha: 0.03),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: context.palette.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
