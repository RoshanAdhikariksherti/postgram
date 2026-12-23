import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/widgets/media_size_guard.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/channels/repositories/channel_repository.dart';

/// Publishes a text post to the selected channel, subject to admin permissions.
class ChannelPostComposerScreen extends ConsumerStatefulWidget {
  const ChannelPostComposerScreen({super.key, this.channelId});
  final String? channelId;

  @override
  ConsumerState<ChannelPostComposerScreen> createState() =>
      _ChannelPostComposerScreenState();
}

class _ChannelPostComposerScreenState
    extends ConsumerState<ChannelPostComposerScreen> {
  final _caption = TextEditingController();
  File? _mediaFile;
  bool _publishing = false;

  Future<void> _pickMedia() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked != null && mounted) {
      if (rejectOversizedMedia(
        context,
        picked,
        maxBytes: MediaSizeLimits.postMaxImageBytes,
        mediaLabel: 'photo',
      )) {
        return;
      }
      setState(() => _mediaFile = File(picked.path));
    }
  }

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  Future<void> _publish() async {
    final channelId = widget.channelId;
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    final text = _caption.text.trim();
    if (channelId == null ||
        channelId.isEmpty ||
        uid == null ||
        (text.isEmpty && _mediaFile == null) ||
        _publishing) {
      return;
    }
    setState(() => _publishing = true);
    try {
      await ref.read(channelRepositoryProvider).publishChannelPost(
            channelId: channelId,
            content: text,
            adminUid: uid,
            mediaFile: _mediaFile,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Channel post published.')));
      context.pop();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Could not publish: $error')));
      }
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.channelId;
    return Scaffold(
      appBar: AppBar(title: const AppBarTitleWithLogo(child: Text('Create channel post'))),
      body: id == null || id.isEmpty
          ? const Center(child: Text('No channel selected.'))
          : StreamBuilder(
              stream: ref.watch(channelRepositoryProvider).streamChannel(id),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                      child: Text('Could not load channel: ${snapshot.error}'));
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final channel = snapshot.data;
                if (channel == null) {
                  return const Center(child: Text('Channel not found.'));
                }
                final uid = ref.watch(authStateProvider).valueOrNull?.uid;
                if (!channel.adminUids.contains(uid)) {
                  return const Center(
                      child: Text('Only channel administrators can publish.'));
                }
                final p = context.palette;
                return Center(
                    child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: ListView(padding: const EdgeInsets.all(16), children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: p.card,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: p.border),
                      ),
                      child: Row(children: [
                        CircleAvatar(
                          backgroundColor: p.brandSoft,
                          foregroundColor: p.brand,
                          child: const Icon(Icons.campaign_outlined),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(channel.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      color: p.textPrimary,
                                      fontWeight: FontWeight.w700)),
                              Text('@${channel.channelUsername}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: p.textMuted)),
                            ],
                          ),
                        ),
                      ]),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _caption,
                      maxLength: 2200,
                      maxLines: 8,
                      minLines: 4,
                      style: TextStyle(color: p.textPrimary),
                      cursorColor: p.brand,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: 'Post',
                        hintText: 'Write an update for your subscribers',
                        labelStyle: TextStyle(color: p.textSecondary),
                        hintStyle: TextStyle(color: p.textMuted),
                        filled: true,
                        fillColor: p.surface,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: p.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: p.border),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: p.brand, width: 1.5),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (_mediaFile != null) ...[
                      Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Image.file(
                              _mediaFile!,
                              height: 180,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            ),
                          ),
                          Positioned(
                            top: 8,
                            right: 8,
                            child: IconButton.filled(
                              onPressed: _publishing
                                  ? null
                                  : () => setState(() => _mediaFile = null),
                              icon: const Icon(Icons.close, size: 18),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                    ],
                    OutlinedButton.icon(
                      onPressed: _publishing ? null : _pickMedia,
                      icon: const Icon(Icons.photo_library_outlined),
                      label: Text(_mediaFile == null ? 'Attach Photo' : 'Change Photo'),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 48,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: p.brand,
                          foregroundColor: p.onBrand,
                          disabledBackgroundColor: p.subtle,
                          disabledForegroundColor: p.textDisabled,
                        ),
                        onPressed: _publishing ||
                                (_caption.text.trim().isEmpty && _mediaFile == null)
                            ? null
                            : _publish,
                        icon: const Icon(Icons.send),
                        label: Text(_publishing ? 'Publishing…' : 'Publish'),
                      ),
                    ),
                  ]),
                ));
              },
            ),
    );
  }
}
