import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/reels/models/reel_model.dart';
import 'package:postgram/features/reels/providers/reel_providers.dart';
import 'package:share_plus/share_plus.dart';

/// Canonical shareable link for a reel.
String reelShareLink(ReelModel reel) => 'https://postgram.app/reels/${reel.id}';

/// TikTok-style share sheet used by the reels feed and the reel viewer.
Future<void> showReelShareSheet(
  BuildContext context,
  WidgetRef ref,
  ReelModel reel,
) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: context.palette.elevated,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => _ReelShareSheet(reel: reel, pageContext: context),
  );
}

class _ReelShareSheet extends ConsumerStatefulWidget {
  const _ReelShareSheet({required this.reel, required this.pageContext});

  final ReelModel reel;

  /// The page that opened the sheet — stays valid after the sheet pops.
  final BuildContext pageContext;

  @override
  ConsumerState<_ReelShareSheet> createState() => _ReelShareSheetState();
}

class _ReelShareSheetState extends ConsumerState<_ReelShareSheet> {
  late bool _saved = widget.reel.isSaved;
  bool _busy = false;

  String get _link => reelShareLink(widget.reel);

  void _toast(String message) {
    if (!widget.pageContext.mounted) return;
    ScaffoldMessenger.of(
      widget.pageContext,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _countShare() async {
    try {
      await ref
          .read(reelRepositoryProvider)
          .incrementShareCount(widget.reel.id);
      ref.read(reelFeedProvider.notifier).syncReel(widget.reel.id);
      ref.invalidate(reelByIdProvider(widget.reel.id));
    } catch (_) {
      // Sharing must never fail because a counter did not update.
    }
  }

  Future<void> _copyLink() async {
    await Clipboard.setData(ClipboardData(text: _link));
    unawaited(_countShare());
    if (!mounted) return;
    Navigator.of(context).pop();
    _toast('Link copied to clipboard');
  }

  Future<void> _shareToApps() async {
    unawaited(_countShare());
    if (mounted) Navigator.of(context).pop();
    try {
      await SharePlus.instance.share(
        ShareParams(
          text:
              'Watch this reel by @${widget.reel.creator?.username ?? 'creator'} on Postgram: $_link',
          title: 'Share reel',
        ),
      );
    } catch (_) {
      // The OS share sheet can be dismissed or unavailable; nothing to do.
    }
  }

  Future<void> _sendInMessages() async {
    unawaited(_countShare());
    if (!mounted) return;
    Navigator.of(context).pop();
    if (widget.pageContext.mounted) widget.pageContext.push('/messaging');
  }

  Future<void> _toggleSave() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final saved = await ref
          .read(reelRepositoryProvider)
          .saveReel(widget.reel.id);
      ref.read(reelFeedProvider.notifier).syncReel(widget.reel.id);
      ref.invalidate(reelByIdProvider(widget.reel.id));
      if (!mounted) return;
      setState(() => _saved = saved);
      _toast(saved ? 'Reel saved' : 'Removed from saved');
    } catch (_) {
      _toast('Could not update saved reels.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _report() async {
    Navigator.of(context).pop();
    await showReelReportDialog(widget.pageContext, ref, widget.reel.id);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final username = widget.reel.creator?.username ?? 'creator';
    // Live bookmark state from reel_saves — the same source the feed, viewer and
    // bookmarks use, so the Save toggle reflects real-time state. Falls back to
    // the local flag while the stream is still warming up.
    final liveSavedIds =
        ref.watch(savedReelIdsProvider).valueOrNull ?? const <String>{};
    final saved = liveSavedIds.isEmpty
        ? _saved
        : liveSavedIds.contains(widget.reel.id);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: palette.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Text(
                  'Share to',
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close_rounded, color: palette.textMuted),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 8,
              runSpacing: 16,
              children: [
                _ShareAction(
                  icon: Icons.link_rounded,
                  label: 'Copy link',
                  onTap: _copyLink,
                ),
                _ShareAction(
                  icon: Icons.ios_share_rounded,
                  label: 'Share via',
                  onTap: _shareToApps,
                ),
                _ShareAction(
                  icon: Icons.send_rounded,
                  label: 'Messages',
                  onTap: _sendInMessages,
                ),
                _ShareAction(
                  icon: saved
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                  label: saved ? 'Saved' : 'Save',
                  onTap: _toggleSave,
                ),
                _ShareAction(
                  icon: Icons.flag_outlined,
                  label: 'Report',
                  onTap: _report,
                ),
              ],
            ),
            const SizedBox(height: 20),
            // Link preview card
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: palette.border),
              ),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: palette.brandSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.play_circle_outline_rounded,
                      color: palette.brand,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '@$username · Reel',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _link,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.textMuted,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: _copyLink,
                    icon: Icon(
                      Icons.copy_rounded,
                      size: 18,
                      color: palette.brand,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Report dialog shared by the reel viewer, feed and share sheet.
Future<void> showReelReportDialog(
  BuildContext context,
  WidgetRef ref,
  String reelId,
) async {
  const reasons = [
    'Spam',
    'Harassment or bullying',
    'Hate speech',
    'Nudity or sexual content',
    'Misinformation',
    'Something else',
  ];
  final reason = await showDialog<String>(
    context: context,
    builder: (dialogContext) => SimpleDialog(
      title: const Text('Report reel'),
      children: reasons
          .map(
            (reason) => SimpleDialogOption(
              onPressed: () => Navigator.pop(dialogContext, reason),
              child: Text(reason),
            ),
          )
          .toList(),
    ),
  );
  if (reason == null || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  try {
    await ref
        .read(reelRepositoryProvider)
        .reportReel(reelId: reelId, reason: reason);
    messenger.showSnackBar(
      const SnackBar(content: Text('Report submitted for review.')),
    );
  } catch (_) {
    messenger.showSnackBar(
      const SnackBar(content: Text('Could not submit report. Try again.')),
    );
  }
}

class _ShareAction extends StatelessWidget {
  const _ShareAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SizedBox(
      width: 62,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: palette.surface,
                shape: BoxShape.circle,
                border: Border.all(color: palette.border),
              ),
              child: Icon(icon, color: palette.textPrimary, size: 23),
            ),
            const SizedBox(height: 7),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: palette.textSecondary,
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
