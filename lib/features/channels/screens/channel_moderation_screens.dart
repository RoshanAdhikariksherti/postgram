import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/postgram_ui_kit.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/channels/models/channel_models.dart';
import 'package:postgram/features/channels/repositories/channel_management.dart';
import 'package:postgram/features/channels/repositories/channel_repository.dart';
import 'package:postgram/shared/models/channel_model.dart';

/// ============================================================================
/// CHANNEL MODERATION & CONTENT SUITE
/// ============================================================================
/// Live screens bound to `channels/{channelId}` through the existing
/// [ChannelManagement] helpers (no backend changes):
///
/// - [ChannelModerationQueueScreen] — pending reports, resolve actions.
/// - [ChannelPinnedPostsScreen]     — pinned posts, pin/unpin from recent posts.
/// - [ChannelScheduledPostsScreen]  — scheduled queue, reschedule/publish/delete.
/// - [ChannelAnalyticsScreen]       — aggregated channel performance.
///
/// All colours come from `context.palette`, so light / dark / OLED themes
/// switch at runtime.
/// ============================================================================

// ---------------------------------------------------------------- shared kit

ChannelManagement _mgmt(WidgetRef ref) =>
    ref.read(channelRepositoryProvider).management;

String _two(int v) => v.toString().padLeft(2, '0');

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String _fmtDate(DateTime t) => '${_months[t.month - 1]} ${t.day}, ${t.year}';

String _fmtDateTime(DateTime t) =>
    '${_fmtDate(t)} · ${_two(t.hour)}:${_two(t.minute)}';

String _ago(DateTime? t) {
  if (t == null) return '—';
  final d = DateTime.now().difference(t);
  if (d.isNegative || d.inMinutes < 1) return 'just now';
  if (d.inMinutes < 60) return '${d.inMinutes}m ago';
  if (d.inHours < 24) return '${d.inHours}h ago';
  if (d.inDays < 7) return '${d.inDays}d ago';
  return _fmtDate(t);
}

String _compact(num n) {
  if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
  if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
  return n.toString();
}

Color _priorityColor(String p) => switch (p.toLowerCase()) {
      'high' => Pk.red,
      'medium' => Pk.amber,
      _ => Pk.blue,
    };

void _snack(BuildContext context, String message) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Scaffold with palette-aware app bar. Body is responsible for its own frame.
class _ChannelPage extends StatelessWidget {
  const _ChannelPage({
    required this.title,
    required this.body,
  });

  final String title;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        backgroundColor: p.surface,
        surfaceTintColor: p.surface,
        elevation: 0,
        title: Text(
          title,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: p.textPrimary,
            fontWeight: FontWeight.w700,
            fontSize: 17,
          ),
        ),
      ),
      body: body,
    );
  }
}

/// Centered, width-capped content column with safe padding for phones/tablets.
class _Frame extends StatelessWidget {
  const _Frame({required this.child, this.onRefresh});

  final Widget child;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final list = ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [child],
    );
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: onRefresh == null
            ? list
            : RefreshIndicator(onRefresh: onRefresh!, child: list),
      ),
    );
  }
}

/// Empty / error / info state with an icon chip, title and message.
class _StateMessage extends StatelessWidget {
  const _StateMessage({
    required this.icon,
    required this.title,
    this.message,
    this.color,
  });

  final IconData icon;
  final String title;
  final String? message;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tone = color ?? Pk.violet;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: tone.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: tone, size: 30),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: p.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (message != null) ...[
            const SizedBox(height: 6),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: TextStyle(color: p.textSecondary, fontSize: 13, height: 1.4),
            ),
          ],
        ],
      ),
    );
  }
}

/// Small icon + label metadata chip (reason, time, counts…).
class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 260),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: p.textMuted),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: p.textMuted, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

/// Outlined action button that tints with [color] and shows a spinner when busy.
class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onPressed,
    this.busy = false,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: busy ? null : onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: color,
        side: BorderSide(color: color.withValues(alpha: 0.5)),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        visualDensity: VisualDensity.compact,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      icon: busy
          ? SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2, color: color),
            )
          : Icon(icon, size: 16),
      label: Text(label, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
    );
  }
}

/// Filter chip row that wraps on narrow screens.
class _FilterRow extends StatelessWidget {
  const _FilterRow({required this.options, required this.selected, required this.onSelected});

  final List<String> options;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final o in options)
          ChoiceChip(
            label: Text(o),
            selected: o == selected,
            onSelected: (_) => onSelected(o),
            selectedColor: p.brandSoft,
            backgroundColor: p.card,
            side: BorderSide(color: o == selected ? Pk.violet : p.border),
            labelStyle: TextStyle(
              color: o == selected ? Pk.violet : p.textSecondary,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
            showCheckmark: false,
          ),
      ],
    );
  }
}

/// Loads the channel and only builds [builder] for administrators.
class _ChannelAdminGate extends ConsumerWidget {
  const _ChannelAdminGate({required this.channelId, required this.builder});

  final String channelId;
  final Widget Function(BuildContext context, ChannelModel channel, String uid)
      builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(authStateProvider).valueOrNull?.uid;
    if (channelId.isEmpty) {
      return const _StateMessage(
        icon: Icons.tag_rounded,
        title: 'No channel selected',
      );
    }
    return StreamBuilder<ChannelModel?>(
      stream: ref.watch(channelRepositoryProvider).streamChannel(channelId),
      builder: (context, snap) {
        if (snap.hasError) {
          return _StateMessage(
            icon: Icons.error_outline_rounded,
            title: 'Could not load channel',
            message: '${snap.error}',
            color: Pk.red,
          );
        }
        if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final channel = snap.data;
        if (channel == null) {
          return const _StateMessage(
            icon: Icons.search_off_rounded,
            title: 'Channel not found',
          );
        }
        final isAdmin = uid != null &&
            (channel.ownerUid == uid || channel.adminUids.contains(uid));
        if (!isAdmin) {
          return const _StateMessage(
            icon: Icons.lock_outline_rounded,
            title: 'Admins only',
            message: 'You need administrator access to view this section.',
            color: Pk.amber,
          );
        }
        return builder(context, channel, uid);
      },
    );
  }
}

// ============================================================ 1. MODERATION

const _reasonLabels = {
  'harassment': 'Harassment',
  'violence': 'Violence',
  'illegal': 'Illegal',
  'spam': 'Spam',
  'misinformation': 'Misinformation',
  'other': 'Other',
};

/// Moderation Queue — pending reports with priority filter and actions.
class ChannelModerationQueueScreen extends ConsumerStatefulWidget {
  const ChannelModerationQueueScreen({super.key, this.channelId = ''});

  final String channelId;

  @override
  ConsumerState<ChannelModerationQueueScreen> createState() =>
      _ChannelModerationQueueScreenState();
}

class _ChannelModerationQueueScreenState
    extends ConsumerState<ChannelModerationQueueScreen> {
  String _priority = 'All';
  final Set<String> _busy = {};
  late final Stream<List<ChannelReport>> _reports = _mgmt(ref).streamReports(
    widget.channelId,
  );

  Future<void> _resolve(ChannelReport r, String action, String uid) async {
    if (_busy.contains(r.id)) return;
    setState(() => _busy.add(r.id));
    try {
      await _mgmt(ref).resolveReport(
        channelId: widget.channelId,
        reportId: r.id,
        action: action,
        moderatorUid: uid,
        targetId: r.targetId,
      );
      if (mounted) _snack(context, 'Report marked as $action.');
    } catch (e) {
      if (mounted) _snack(context, 'Action failed: $e');
    } finally {
      if (mounted) setState(() => _busy.remove(r.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return _ChannelPage(
      title: 'Moderation Queue',
      body: _ChannelAdminGate(
        channelId: widget.channelId,
        builder: (context, channel, uid) => StreamBuilder<List<ChannelReport>>(
          stream: _reports,
          builder: (context, snap) {
            if (snap.hasError) {
              return _StateMessage(
                icon: Icons.error_outline_rounded,
                title: 'Could not load reports',
                message: '${snap.error}',
                color: Pk.red,
              );
            }
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final all = snap.data!;
            final high = all.where((r) => r.priority == 'high').length;
            final medium = all.where((r) => r.priority == 'medium').length;
            final low = all.length - high - medium;
            final visible = _priority == 'All'
                ? all
                : all
                    .where((r) => r.priority == _priority.toLowerCase())
                    .toList();

            return _Frame(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '${channel.name} · @${channel.channelUsername}',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: p.textSecondary, fontSize: 13),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                          child: StatTile(value: '${all.length}', label: 'Pending')),
                      const SizedBox(width: 10),
                      Expanded(
                          child: StatTile(value: '$high', label: 'High')),
                      const SizedBox(width: 10),
                      Expanded(
                          child: StatTile(value: '$medium', label: 'Medium')),
                      const SizedBox(width: 10),
                      Expanded(
                          child: StatTile(value: '$low', label: 'Low')),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _FilterRow(
                    options: const ['All', 'High', 'Medium', 'Low'],
                    selected: _priority,
                    onSelected: (v) => setState(() => _priority = v),
                  ),
                  const SizedBox(height: 14),
                  if (visible.isEmpty)
                    const _StateMessage(
                      icon: Icons.verified_user_outlined,
                      title: 'Queue is clear',
                      message: 'No pending reports for this filter.',
                      color: Pk.green,
                    )
                  else
                    for (final r in visible) ...[
                      _ReportCard(
                        report: r,
                        busy: _busy.contains(r.id),
                        onAction: (action) => _resolve(r, action, uid),
                      ),
                      const SizedBox(height: 12),
                    ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({
    required this.report,
    required this.busy,
    required this.onAction,
  });

  final ChannelReport report;
  final bool busy;
  final ValueChanged<String> onAction;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tone = _priorityColor(report.priority);
    final author = report.targetAuthor.isEmpty ? 'Unknown author' : '@${report.targetAuthor}';
    return PkCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  author,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: p.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              StatusPill(label: report.priority.toUpperCase(), color: tone),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            report.targetContent.isEmpty ? '(no content)' : report.targetContent,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: p.textSecondary, fontSize: 13.5, height: 1.4),
          ),
          if (report.details.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Note: ${report.details}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: p.textMuted, fontSize: 12),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              _MetaChip(
                icon: Icons.flag_outlined,
                label: _reasonLabels[report.reason] ?? report.reason,
              ),
              _MetaChip(icon: Icons.schedule_rounded, label: _ago(report.createdAt)),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _ActionButton(
                icon: Icons.check_rounded,
                label: 'Approve',
                color: Pk.green,
                busy: busy,
                onPressed: () => onAction('approved'),
              ),
              _ActionButton(
                icon: Icons.delete_outline_rounded,
                label: 'Remove',
                color: Pk.red,
                busy: busy,
                onPressed: () => onAction('removed'),
              ),
              _ActionButton(
                icon: Icons.arrow_upward_rounded,
                label: 'Escalate',
                color: Pk.amber,
                busy: busy,
                onPressed: () => onAction('escalated'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ============================================================= 2. PINNED

/// Pinned Posts — live pinned list, unpin, and a picker to pin recent posts.
class ChannelPinnedPostsScreen extends ConsumerStatefulWidget {
  const ChannelPinnedPostsScreen({super.key, this.channelId = ''});

  final String channelId;

  @override
  ConsumerState<ChannelPinnedPostsScreen> createState() =>
      _ChannelPinnedPostsScreenState();
}

class _ChannelPinnedPostsScreenState
    extends ConsumerState<ChannelPinnedPostsScreen> {
  late final Stream<List<ChannelPostDoc>> _pinned = _mgmt(ref).streamPinnedPosts(
    widget.channelId,
  );

  Future<void> _setPinned(String postId, bool pinned) async {
    try {
      await _mgmt(ref).setPostPinned(
        channelId: widget.channelId,
        postId: postId,
        pinned: pinned,
      );
      if (mounted) {
        _snack(context, pinned ? 'Post pinned.' : 'Post unpinned.');
      }
    } catch (e) {
      if (mounted) _snack(context, 'Could not update pin: $e');
    }
  }

  void _openPicker() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _PinPicker(
        channelId: widget.channelId,
        onPin: (id) => _setPinned(id, true),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return _ChannelPage(
      title: 'Pinned Posts',
      body: _ChannelAdminGate(
        channelId: widget.channelId,
        builder: (context, channel, uid) => StreamBuilder<List<ChannelPostDoc>>(
          stream: _pinned,
          builder: (context, snap) {
            if (snap.hasError) {
              return _StateMessage(
                icon: Icons.error_outline_rounded,
                title: 'Could not load pinned posts',
                message: '${snap.error}',
                color: Pk.red,
              );
            }
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final posts = snap.data!;
            return _Frame(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${posts.length} of 3 recommended pinned',
                          style: TextStyle(color: p.textSecondary, fontSize: 13),
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: _openPicker,
                        style: FilledButton.styleFrom(
                          backgroundColor: Pk.violet,
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.push_pin_outlined, size: 18),
                        label: const Text('Pin a post'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (posts.isEmpty)
                    const _StateMessage(
                      icon: Icons.push_pin_outlined,
                      title: 'Nothing pinned',
                      message: 'Pin an important post so subscribers see it first.',
                    )
                  else
                    for (final post in posts) ...[
                      PkCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const StatusPill(
                                  label: 'Pinned',
                                  color: Pk.violet,
                                  icon: Icons.push_pin_rounded,
                                ),
                                const Spacer(),
                                Flexible(
                                  child: Text(
                                    _ago(post.createdAt),
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(color: p.textMuted, fontSize: 12),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              post.content.isEmpty ? '(media post)' : post.content,
                              maxLines: 4,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: p.textPrimary,
                                fontSize: 14,
                                height: 1.45,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 14,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                _MetaChip(
                                    icon: Icons.visibility_outlined,
                                    label: _compact(post.viewsCount)),
                                _MetaChip(
                                    icon: Icons.favorite_border_rounded,
                                    label: _compact(post.likesCount)),
                                _MetaChip(
                                    icon: Icons.chat_bubble_outline_rounded,
                                    label: _compact(post.commentsCount)),
                                _ActionButton(
                                  icon: Icons.push_pin_outlined,
                                  label: 'Unpin',
                                  color: Pk.red,
                                  onPressed: () => _setPinned(post.id, false),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Bottom sheet listing recent, unpinned posts with a pin action.
class _PinPicker extends ConsumerStatefulWidget {
  const _PinPicker({required this.channelId, required this.onPin});

  final String channelId;
  final ValueChanged<String> onPin;

  @override
  ConsumerState<_PinPicker> createState() => _PinPickerState();
}

class _PinPickerState extends ConsumerState<_PinPicker> {
  late final Stream<List<ChannelPostDoc>> _recent =
      _mgmt(ref).streamRecentPosts(widget.channelId);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final maxH = MediaQuery.sizeOf(context).height * 0.7;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxH),
      child: StreamBuilder<List<ChannelPostDoc>>(
        stream: _recent,
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          final posts = snap.data!.where((post) => !post.isPinned).toList();
          if (posts.isEmpty) {
            return const _StateMessage(
              icon: Icons.article_outlined,
              title: 'No posts to pin',
              message: 'Publish a channel post first.',
            );
          }
          return ListView.separated(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            itemCount: posts.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final post = posts[i];
              return PkCard(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            post.content.isEmpty ? '(media post)' : post.content,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: p.textPrimary, fontSize: 13.5),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _ago(post.createdAt),
                            style: TextStyle(color: p.textMuted, fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    _ActionButton(
                      icon: Icons.push_pin_outlined,
                      label: 'Pin',
                      color: Pk.violet,
                      onPressed: () {
                        Navigator.of(context).maybePop();
                        widget.onPin(post.id);
                      },
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

// ========================================================== 3. SCHEDULED

/// Scheduled Posts — queue with reschedule, publish-now and delete.
class ChannelScheduledPostsScreen extends ConsumerStatefulWidget {
  const ChannelScheduledPostsScreen({super.key, this.channelId = ''});

  final String channelId;

  @override
  ConsumerState<ChannelScheduledPostsScreen> createState() =>
      _ChannelScheduledPostsScreenState();
}

Future<DateTime?> _pickDateTime(BuildContext context, DateTime initial) async {
  final date = await showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: DateTime.now().subtract(const Duration(days: 1)),
    lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
  );
  if (date == null || !context.mounted) return null;
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(initial),
  );
  if (time == null) return null;
  return DateTime(date.year, date.month, date.day, time.hour, time.minute);
}

class _ChannelScheduledPostsScreenState
    extends ConsumerState<ChannelScheduledPostsScreen> {
  final Set<String> _busy = {};
  late final Stream<List<ChannelScheduledPost>> _scheduled =
      _mgmt(ref).streamScheduledPosts(widget.channelId);

  Future<void> _run(String id, Future<void> Function() action, String ok) async {
    if (_busy.contains(id)) return;
    setState(() => _busy.add(id));
    try {
      await action();
      if (mounted) _snack(context, ok);
    } catch (e) {
      if (mounted) _snack(context, 'Failed: $e');
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  Future<void> _reschedule(ChannelScheduledPost post) async {
    final when = await _pickDateTime(
      context,
      post.scheduledFor ?? DateTime.now().add(const Duration(hours: 1)),
    );
    if (when == null) return;
    if (!when.isAfter(DateTime.now())) {
      if (mounted) _snack(context, 'Pick a time in the future.');
      return;
    }
    await _run(
      post.id,
      () => _mgmt(ref).rescheduleChannelPost(
        channelId: widget.channelId,
        postId: post.id,
        scheduledFor: when,
      ),
      'Rescheduled.',
    );
  }

  Future<void> _publishNow(ChannelScheduledPost post, String uid) => _run(
        post.id,
        () => _mgmt(ref).publishScheduledChannelPost(
          channelId: widget.channelId,
          postId: post.id,
          publisherUid: uid,
        ),
        'Published now.',
      );

  Future<void> _delete(ChannelScheduledPost post) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete scheduled post?'),
        content: const Text('This removes it from the queue. It cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Pk.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _run(
      post.id,
      () => _mgmt(ref).deleteScheduledChannelPost(
        channelId: widget.channelId,
        postId: post.id,
      ),
      'Scheduled post deleted.',
    );
  }

  void _openScheduler(String uid) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _ScheduleSheet(channelId: widget.channelId, uid: uid),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return _ChannelPage(
      title: 'Scheduled Posts',
      body: _ChannelAdminGate(
        channelId: widget.channelId,
        builder: (context, channel, uid) => StreamBuilder<List<ChannelScheduledPost>>(
          stream: _scheduled,
          builder: (context, snap) {
            if (snap.hasError) {
              return _StateMessage(
                icon: Icons.error_outline_rounded,
                title: 'Could not load schedule',
                message: '${snap.error}',
                color: Pk.red,
              );
            }
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final posts = snap.data!;
            final now = DateTime.now();
            return _Frame(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${posts.length} in queue',
                          style: TextStyle(color: p.textSecondary, fontSize: 13),
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: () => _openScheduler(uid),
                        style: FilledButton.styleFrom(
                          backgroundColor: Pk.violet,
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Schedule'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (posts.isEmpty)
                    const _StateMessage(
                      icon: Icons.schedule_rounded,
                      title: 'No scheduled posts',
                      message: 'Schedule an update and it will publish automatically.',
                    )
                  else
                    for (final post in posts) ...[
                      PkCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                StatusPill(
                                  label: post.scheduledFor != null &&
                                          post.scheduledFor!.isBefore(now)
                                      ? 'Due'
                                      : 'Scheduled',
                                  color: post.scheduledFor != null &&
                                          post.scheduledFor!.isBefore(now)
                                      ? Pk.amber
                                      : Pk.violet,
                                  icon: Icons.schedule_rounded,
                                ),
                                const Spacer(),
                                Flexible(
                                  child: Text(
                                    post.scheduledFor == null
                                        ? 'No time set'
                                        : _fmtDateTime(post.scheduledFor!),
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(color: p.textMuted, fontSize: 12),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              post.content.isEmpty ? '(media post)' : post.content,
                              maxLines: 4,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: p.textPrimary, fontSize: 14, height: 1.45),
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _ActionButton(
                                  icon: Icons.edit_calendar_outlined,
                                  label: 'Reschedule',
                                  color: Pk.blue,
                                  busy: _busy.contains(post.id),
                                  onPressed: () => _reschedule(post),
                                ),
                                _ActionButton(
                                  icon: Icons.send_rounded,
                                  label: 'Publish now',
                                  color: Pk.green,
                                  busy: _busy.contains(post.id),
                                  onPressed: () => _publishNow(post, uid),
                                ),
                                _ActionButton(
                                  icon: Icons.delete_outline_rounded,
                                  label: 'Delete',
                                  color: Pk.red,
                                  busy: _busy.contains(post.id),
                                  onPressed: () => _delete(post),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Bottom sheet: compose text and pick a future publish time.
class _ScheduleSheet extends ConsumerStatefulWidget {
  const _ScheduleSheet({required this.channelId, required this.uid});

  final String channelId;
  final String uid;

  @override
  ConsumerState<_ScheduleSheet> createState() => _ScheduleSheetState();
}

class _ScheduleSheetState extends ConsumerState<_ScheduleSheet> {
  final _text = TextEditingController();
  late DateTime _when = DateTime.now().add(const Duration(hours: 1));
  bool _saving = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final content = _text.text.trim();
    if (content.isEmpty) return;
    if (!_when.isAfter(DateTime.now())) {
      _snack(context, 'Pick a time in the future.');
      return;
    }
    setState(() => _saving = true);
    try {
      await _mgmt(ref).schedulePost(
        channelId: widget.channelId,
        content: content,
        scheduledFor: _when,
        createdBy: widget.uid,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      _snack(context, 'Post scheduled.');
    } catch (e) {
      if (mounted) _snack(context, 'Could not schedule: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16, 0, 16, MediaQuery.viewInsetsOf(context).bottom + 16),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Schedule a post',
              style: TextStyle(
                color: p.textPrimary,
                fontWeight: FontWeight.w800,
                fontSize: 17,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _text,
              maxLength: 2200,
              minLines: 3,
              maxLines: 6,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Post',
                hintText: 'Write an update for your subscribers',
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Icon(Icons.schedule_rounded, size: 16, color: p.textMuted),
                Text(
                  _fmtDateTime(_when),
                  style: TextStyle(color: p.textSecondary, fontSize: 13),
                ),
                OutlinedButton(
                  onPressed: () async {
                    final picked = await _pickDateTime(context, _when);
                    if (picked != null) setState(() => _when = picked);
                  },
                  child: const Text('Change time'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving || _text.text.trim().isEmpty ? null : _save,
              style: FilledButton.styleFrom(
                backgroundColor: Pk.violet,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              child: Text(_saving ? 'Scheduling…' : 'Schedule'),
            ),
          ],
        ),
      ),
    );
  }
}

// ========================================================== 4. ANALYTICS

/// Channel Analytics — aggregated stats over a selectable window.
class ChannelAnalyticsScreen extends ConsumerStatefulWidget {
  const ChannelAnalyticsScreen({super.key, this.channelId = ''});

  final String channelId;

  @override
  ConsumerState<ChannelAnalyticsScreen> createState() =>
      _ChannelAnalyticsScreenState();
}

class _ChannelAnalyticsScreenState
    extends ConsumerState<ChannelAnalyticsScreen> {
  int _days = 7;
  late Future<ChannelAnalytics> _future = _load();

  Future<ChannelAnalytics> _load() => _mgmt(ref).loadAnalytics(
        widget.channelId,
        window: Duration(days: _days),
      );

  Future<void> _refresh() async {
    setState(() => _future = _load());
    await _future;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return _ChannelPage(
      title: 'Channel Analytics',
      body: FutureBuilder<ChannelAnalytics>(
        future: _future,
        builder: (context, snap) {
          if (snap.hasError) {
            return _Frame(
              onRefresh: _refresh,
              child: _StateMessage(
                icon: Icons.error_outline_rounded,
                title: 'Could not load analytics',
                message: '${snap.error}',
                color: Pk.red,
              ),
            );
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final a = snap.data!;
          return _Frame(
            onRefresh: _refresh,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${a.channel.name} · last $_days days',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: p.textSecondary, fontSize: 13),
                ),
                const SizedBox(height: 12),
                _FilterRow(
                  options: const ['7 days', '30 days'],
                  selected: '$_days days',
                  onSelected: (v) {
                    setState(() {
                      _days = v.startsWith('30') ? 30 : 7;
                      _future = _load();
                    });
                  },
                ),
                const SizedBox(height: 14),
                if (a.isEmpty)
                  const _StateMessage(
                    icon: Icons.insights_outlined,
                    title: 'No posts in this window',
                    message: 'Publish posts to start seeing performance here.',
                  )
                else ...[
                  _StatGrid(tiles: [
                    (_compact(a.subscribers), 'Subscribers'),
                    (_compact(a.views), 'Views'),
                    (_compact(a.likes), 'Likes'),
                    (_compact(a.comments), 'Comments'),
                    ('${a.engagementRate.toStringAsFixed(1)}%', 'Engagement'),
                    (_compact(a.averageViews), 'Avg views'),
                    ('${a.postsPerDay}', 'Posts / day'),
                    ('${a.postsInWindow}', 'Posts'),
                  ]),
                  if (a.topPosts.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    Text(
                      'Top posts',
                      style: TextStyle(
                        color: p.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 10),
                    for (final post in a.topPosts) ...[
                      PkCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              post.title.isEmpty ? '(media post)' : post.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: p.textPrimary, fontSize: 14, height: 1.4),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 14,
                              runSpacing: 6,
                              children: [
                                _MetaChip(icon: Icons.visibility_outlined, label: _compact(post.views)),
                                _MetaChip(icon: Icons.favorite_border_rounded, label: _compact(post.likes)),
                                _MetaChip(icon: Icons.chat_bubble_outline_rounded, label: _compact(post.comments)),
                                _MetaChip(icon: Icons.schedule_rounded, label: _ago(post.createdAt)),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                  ],
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Wrapping stat tiles: 2 columns on phones, more on wider screens.
class _StatGrid extends StatelessWidget {
  const _StatGrid({required this.tiles});

  final List<(String, String)> tiles;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 560 ? 4 : 2;
        const gap = 10.0;
        final w = (constraints.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final t in tiles)
              SizedBox(
                width: w,
                child: StatTile(value: t.$1, label: t.$2),
              ),
          ],
        );
      },
    );
  }
}
