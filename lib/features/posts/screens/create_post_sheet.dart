import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/drafts/models/draft_model.dart';
import 'package:postgram/features/drafts/repositories/draft_repository.dart';
import 'package:postgram/features/posts/screens/audience_selection_screen.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';
import 'package:postgram/core/widgets/avatar_widget.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Opens the "Create Post" sheet shown in the create mockup.
Future<void> showCreatePostSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const CreatePostSheet(),
  );
}

class CreatePostSheet extends ConsumerStatefulWidget {
  const CreatePostSheet({super.key});

  @override
  ConsumerState<CreatePostSheet> createState() => _CreatePostSheetState();
}

class _CreatePostSheetState extends ConsumerState<CreatePostSheet> {
  final _controller = TextEditingController();
  bool _draftSaved = false;
  bool _savingDraft = false;
  String? _draftError;
  AudienceType _audience = AudienceType.public;
  static const int _maxLength = 500;

  static const Map<AudienceType, (IconData, String)> _audienceMeta = {
    AudienceType.public: (Icons.public_rounded, 'Everyone'),
    AudienceType.followers: (Icons.group_outlined, 'Followers'),
    AudienceType.closeFriends: (Icons.lock_person_outlined, 'Close friends'),
    AudienceType.onlyMe: (Icons.lock_outline, 'Only me'),
  };

  void _cycleAudience() {
    const order = [
      AudienceType.public,
      AudienceType.followers,
      AudienceType.closeFriends,
      AudienceType.onlyMe,
    ];
    final next = (order.indexOf(_audience) + 1) % order.length;
    setState(() => _audience = order[next]);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _go(String route, {Map<String, Object>? extra}) {
    Navigator.of(context).pop();
    context.push(route, extra: extra);
  }

  Future<void> _saveDraft() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _savingDraft) return;
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null) return;
    setState(() {
      _savingDraft = true;
      _draftError = null;
    });
    try {
      final profile = ref.read(profileStreamProvider(user.uid)).asData?.value;
      final now = DateTime.now();
      await ref.read(draftRepositoryProvider).saveDraft(
            DraftModel(
              id: '',
              uid: user.uid,
              username:
                  profile?.username ?? user.email?.split('@').first ?? 'user',
              displayName:
                  profile?.displayName ?? user.displayName ?? 'Postgram User',
              photoUrl: profile?.photoUrl ?? user.photoURL,
              content: text,
              createdAt: now,
              updatedAt: now,
            ),
          );
      if (mounted) setState(() => _draftSaved = true);
    } catch (e) {
      if (mounted) setState(() => _draftError = 'Draft not saved');
    } finally {
      if (mounted) setState(() => _savingDraft = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = ref.watch(authRepositoryProvider).currentUser?.uid;
    final profile = uid == null
        ? null
        : ref.watch(profileStreamProvider(uid)).asData?.value;
    final name = (profile?.displayName.trim().isNotEmpty ?? false)
        ? profile!.displayName
        : 'Postgram User';
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        decoration: const BoxDecoration(
          color: Color(0xFFF7F5FC),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFD6D0E8),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
                child: Row(
                  children: [
                    Text(
                      'Create Post',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: context.palette.brand,
                      ),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () =>
                          _go('/create-post', extra: {'audience': _audience}),
                      child: Text(
                        'Next',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: context.palette.brand,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                decoration: BoxDecoration(
                  color: context.palette.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFFEAE4F6)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        AvatarWidget(
                            photoUrl: profile?.photoUrl,
                            name: name,
                            radius: 18),
                        const SizedBox(width: 10),
                        Text(
                          name,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF181233),
                          ),
                        ),
                        const SizedBox(width: 6),
                        InkWell(
                          onTap: _cycleAudience,
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1ECFC),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(_audienceMeta[_audience]!.$1,
                                    size: 11,
                                    color: context.palette.brand),
                                const SizedBox(width: 3),
                                Text(_audienceMeta[_audience]!.$2,
                                    style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                        color: context.palette.brand)),
                                const Icon(Icons.expand_more_rounded,
                                    size: 13, color: Color(0xFF8C86A3)),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    TextField(
                      controller: _controller,
                      maxLines: 3,
                      maxLength: _maxLength,
                      onChanged: (_) => setState(() {}),
                      onEditingComplete: _saveDraft,
                      style: const TextStyle(
                          fontSize: 14.5, color: Color(0xFF181233)),
                      decoration: const InputDecoration(
                        hintText: "What's on your mind?",
                        hintStyle:
                            TextStyle(fontSize: 14.5, color: Color(0xFF9A93AD)),
                        border: InputBorder.none,
                        counterText: '',
                        contentPadding: EdgeInsets.symmetric(vertical: 12),
                        isDense: true,
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        '${_controller.text.characters.length}/$_maxLength',
                        style: const TextStyle(
                            fontSize: 11, color: Color(0xFF9A93AD)),
                      ),
                    ),
                    const Divider(height: 18, color: Color(0xFFF0ECF9)),
                    Row(
                      children: [
                        _option(Icons.photo_library_outlined, 'Photos',
                            () => _go('/create-post',
                                extra: {'audience': _audience})),
                        _option(Icons.bar_chart_rounded, 'Poll',
                            () => _go('/polls/editor')),
                        _option(Icons.location_on_outlined, 'Location',
                            () => _go('/add-location')),
                      ],
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                child: Row(
                  children: [
                    Icon(
                      _draftError != null
                          ? Icons.error_outline
                          : _draftSaved
                              ? Icons.cloud_done_outlined
                              : Icons.cloud_outlined,
                      size: 14,
                      color: const Color(0xFF8C86A3),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _draftError ??
                          (_savingDraft
                              ? 'Saving draft...'
                              : _draftSaved
                                  ? 'Draft saved to drafts'
                                  : 'Not saved yet'),
                      style: const TextStyle(
                          fontSize: 11.5, color: Color(0xFF8C86A3)),
                    ),
                    const Spacer(),
                    if (!_draftSaved && !_savingDraft)
                      TextButton(
                        onPressed: _saveDraft,
                        child: const Text('Save draft',
                            style: TextStyle(fontSize: 11.5)),
                      ),
                    TextButton(
                      onPressed: () => _go('/drafts'),
                      child: Text('View',
                          style: TextStyle(
                              fontSize: 11.5,
                              color: context.palette.brand)),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                child: SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton(
                    onPressed: () => _go('/create-post',
                        extra: {'audience': _audience}),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: context.palette.brand,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Post',
                      style: TextStyle(
                          fontSize: 14.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _option(IconData icon, String label, VoidCallback onTap) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            children: [
              Icon(icon, size: 19, color: const Color(0xFF5B5573)),
              const SizedBox(height: 4),
              Text(
                label,
                style:
                    const TextStyle(fontSize: 10.5, color: Color(0xFF5B5573)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
