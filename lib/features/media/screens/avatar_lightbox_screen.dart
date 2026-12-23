import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:share_plus/share_plus.dart';

/// Full-screen profile-photo viewer matching UIUX `a (73).png`.
class AvatarLightboxScreen extends StatefulWidget {
  final String userName;
  final String userHandle;
  final String caption;
  final String location;
  final String? imageUrl;

  const AvatarLightboxScreen({
    super.key,
    this.userName = '',
    this.userHandle = '',
    this.caption = '',
    this.location = '',
    this.imageUrl,
  });

  @override
  State<AvatarLightboxScreen> createState() => _AvatarLightboxScreenState();
}

class _AvatarLightboxScreenState extends State<AvatarLightboxScreen> {
  double _scale = 1.0;
  bool _saving = false;

  Future<void> _savePhoto() async {
    final url = widget.imageUrl?.trim();
    if (url == null || url.isEmpty || _saving) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No profile photo available to save.')),
        );
      }
      return;
    }
    setState(() => _saving = true);
    try {
      final resp = await http.get(Uri.parse(url));
      if (resp.statusCode != 200 || resp.bodyBytes.isEmpty) {
        throw Exception('HTTP ${resp.statusCode}');
      }
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              resp.bodyBytes,
              mimeType: 'image/jpeg',
              name: 'postgram_avatar.jpg',
            ),
          ],
          text: widget.userName.isNotEmpty ? widget.userName : null,
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save photo: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _copyPhotoLink() async {
    final url = widget.imageUrl;
    if (url == null || url.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('There is no profile-photo link to share.')));
      return;
    }
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Profile-photo link copied to clipboard.')));
  }

  @override
  Widget build(BuildContext context) {
    final hasPhoto = widget.imageUrl?.trim().isNotEmpty == true;
    final handle = widget.userHandle.replaceFirst(RegExp(r'^@'), '');
    // Responsive avatar size: cap at 280 but shrink on short viewports so the
    // fixed image never overflows the Column between the Spacers.
    final imgSize = MediaQuery.sizeOf(context).height * 0.36 < 280
        ? MediaQuery.sizeOf(context).height * 0.36
        : 280.0;
    return Scaffold(
      backgroundColor: const Color(0xFF0F0E17),
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(children: [
              IconButton(
                tooltip: 'Close',
                icon: const Icon(Icons.close, color: Colors.white, size: 26),
                onPressed: () => context.pop(),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.userName.isEmpty
                            ? 'Profile photo'
                            : widget.userName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w700),
                      ),
                      if (handle.isNotEmpty)
                        Text('@$handle',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: context.palette.textMuted, fontSize: 13)),
                    ]),
              ),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_horiz, color: Colors.white),
                onSelected: (value) {
                  if (value == 'copy') _copyPhotoLink();
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(value: 'copy', child: Text('Copy photo link')),
                ],
              ),
            ]),
          ),
          const Spacer(),
          Center(
            child: GestureDetector(
              onDoubleTap: () =>
                  setState(() => _scale = _scale == 1.0 ? 1.5 : 1.0),
              child: AnimatedScale(
                scale: _scale,
                duration: const Duration(milliseconds: 240),
                child: Container(
                  width: imgSize,
                  height: imgSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border:
                        Border.all(color: const Color(0xFF332A55), width: 3),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x66000000),
                        blurRadius: 36,
                        offset: Offset(0, 16),
                      ),
                    ],
                    color: const Color(0xFF1E1B4B),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: hasPhoto
                      ? Image.network(
                          widget.imageUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const Center(
                            child: Icon(Icons.broken_image_outlined,
                                size: 72, color: Color(0xFFA855F7)),
                          ),
                        )
                      : const Center(
                          child: Icon(Icons.person,
                              size: 140, color: Color(0xFFA855F7)),
                        ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 28),
          if (widget.caption.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: Text(
                widget.caption,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3),
              ),
            ),
          if (widget.location.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.location_on_rounded,
                  size: 16, color: Color(0xFFA855F7)),
              const SizedBox(width: 4),
              Text(widget.location,
                  style:
                      const TextStyle(color: Color(0xFFCBD5E1), fontSize: 14)),
            ]),
          ],
          const Spacer(),
          Padding(
            padding: const EdgeInsets.only(bottom: 32),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              _actionButton(
                icon: _scale > 1.0 ? Icons.zoom_out : Icons.zoom_in,
                label: 'Zoom',
                onTap: () => setState(() => _scale = _scale == 1.0 ? 1.5 : 1.0),
              ),
              const SizedBox(width: 24),
              _actionButton(
                  icon: Icons.share_outlined,
                  label: 'Share',
                  onTap: _copyPhotoLink),
              const SizedBox(width: 24),
              _actionButton(
                icon: Icons.download_rounded,
                label: _saving ? 'Saving…' : 'Save',
                onTap: _savePhoto,
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _actionButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(30),
        child: Container(
          width: 58,
          height: 58,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFF1E1B4B).withValues(alpha: 0.6),
            border: Border.all(color: const Color(0xFF3B3363)),
          ),
          child: Center(child: Icon(icon, color: Colors.white, size: 24)),
        ),
      ),
      const SizedBox(height: 8),
      Text(label,
          style: TextStyle(
              color: context.palette.textMuted,
              fontSize: 13,
              fontWeight: FontWeight.w500)),
    ]);
  }
}
