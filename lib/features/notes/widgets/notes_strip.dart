import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/effects/press_scale.dart';
import 'package:postgram/core/widgets/avatar_widget.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/messaging/repositories/chat_repository.dart';
import 'package:postgram/features/notes/models/note_model.dart';
import 'package:postgram/features/notes/repositories/notes_repository.dart';
import 'package:postgram/features/presence/services/presence_service.dart';
import 'package:postgram/shared/models/message_model.dart';

/// Instagram-style horizontal 24-hour Notes strip shown at the top of Messages.
///
/// When [includeOnlineUsers] is true, online users continue in the *same*
/// horizontal row after the note bubbles (deduped against users who already
/// have a note bubble), instead of a second strip below.
class NotesStrip extends ConsumerWidget {
  const NotesStrip({
    super.key,
    required this.currentUid,
    this.includeOnlineUsers = false,
  });

  final String currentUid;
  final bool includeOnlineUsers;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!includeOnlineUsers) {
      return _buildList(context, ref, const <QueryDocumentSnapshot<
        Map<String, dynamic>
      > >[]);
    }
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .limit(30)
          .snapshots(),
      builder: (context, snap) =>
          _buildList(context, ref, snap.data?.docs ?? const []),
    );
  }

  Widget _buildList(
    BuildContext context,
    WidgetRef ref,
    List<QueryDocumentSnapshot<Map<String, dynamic>>> userDocs,
  ) {
    final notesAsync = ref.watch(activeNotesProvider);
    final currentUser = ref.watch(authRepositoryProvider).currentUser;

    final allNotes = notesAsync.valueOrNull ?? const <NoteModel>[];
    NoteModel? ownNote;
    final friendNotes = <NoteModel>[];
    for (final note in allNotes) {
      if (note.uid == currentUid) {
        ownNote = note;
      } else {
        friendNotes.add(note);
      }
    }

    // Online users continue after the notes, skipping anyone who already has
    // a note bubble in this row (and the current user).
    final notedUids = <String>{
      if (ownNote != null) ownNote.uid,
      for (final note in friendNotes) note.uid,
    };
    final onlineUsers = userDocs
        .where((d) => d.id != currentUid)
        .where((d) => !notedUids.contains(d.id))
        .where((d) => isUserOnline(d.data()))
        .toList();

    final displayName = (currentUser?.displayName?.trim().isNotEmpty ?? false)
        ? currentUser!.displayName!.trim()
        : 'You';
    final username = (currentUser?.email?.split('@').first ?? '').isNotEmpty
        ? currentUser!.email!.split('@').first
        : 'user';
    final photoUrl = currentUser?.photoURL;

    final total = 1 + friendNotes.length + onlineUsers.length;

    return SizedBox(
      height: 118,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 6),
        itemCount: total,
        separatorBuilder: (_, __) => const SizedBox(width: 14),
        itemBuilder: (context, index) {
          if (index == 0) {
            return _NoteBubbleTile(
              label: 'Your note',
              bubbleText: ownNote?.displayText ?? 'Note...',
              photoUrl: ownNote?.photoUrl ?? photoUrl,
              fallbackName: displayName,
              hasNote: ownNote != null,
              isOwn: true,
              onTap: () => _openNoteComposer(
                context,
                ref,
                existing: ownNote,
                uid: currentUid,
                username: username,
                displayName: displayName,
                photoUrl: photoUrl,
              ),
            );
          }

          if (index <= friendNotes.length) {
            final note = friendNotes[index - 1];
            final label = note.displayName.isNotEmpty
                ? note.displayName.split(' ').first
                : note.username;
            return _NoteBubbleTile(
              label: label,
              bubbleText: note.displayText,
              photoUrl: note.photoUrl,
              fallbackName: label,
              hasNote: true,
              isOwn: false,
              onTap: () => showNoteReplySheet(context, ref, note),
            );
          }

          final doc = onlineUsers[index - friendNotes.length - 1];
          return _OnlineUserTile(
            currentUid: currentUid,
            uid: doc.id,
            data: doc.data(),
          );
        },
      ),
    );
  }

  Future<void> _openNoteComposer(
    BuildContext context,
    WidgetRef ref, {
    required NoteModel? existing,
    required String uid,
    required String username,
    required String displayName,
    String? photoUrl,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => _NoteComposerSheet(
        existing: existing,
        onSave: (text, emoji) async {
          await ref
              .read(notesRepositoryProvider)
              .publishNote(
                uid: uid,
                username: username,
                displayName: displayName,
                photoUrl: photoUrl,
                text: text,
                emoji: emoji,
              );
        },
        onDelete: existing == null
            ? null
            : () async {
                await ref.read(notesRepositoryProvider).deleteNote(uid);
              },
      ),
    );
  }
}

/// Opens the viewer/reply sheet for another user's active note. Sending a
/// reply creates (or reuses) a direct conversation through [ChatRepository],
/// posts the reply message, then jumps into that conversation.
Future<void> showNoteReplySheet(
  BuildContext context,
  WidgetRef ref,
  NoteModel note,
) async {
  final user = ref.read(authRepositoryProvider).currentUser;
  if (user == null) return;
  final currentUid = user.uid;

  final senderDisplayName = (user.displayName?.trim().isNotEmpty ?? false)
      ? user.displayName!.trim()
      : 'You';
  final emailUsername = user.email?.split('@').first ?? '';
  final senderUsername = emailUsername.isNotEmpty ? emailUsername : 'user';
  final senderPhotoUrl = user.photoURL;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) => _NoteViewerSheet(
      note: note,
      onReply: (replyText) async {
        final chatRepo = ref.read(chatRepositoryProvider);
        final conversationId = await chatRepo.ensureDirectConversation(
          firstUid: currentUid,
          secondUid: note.uid,
        );
        await chatRepo.sendMessage(
          conversationId: conversationId,
          recipientUid: note.uid,
          message: MessageModel(
            id: '',
            conversationId: conversationId,
            senderUid: currentUid,
            senderUsername: senderUsername,
            senderDisplayName: senderDisplayName,
            senderPhotoUrl: senderPhotoUrl,
            content: 'Replied to your note "${note.displayText}": $replyText',
            createdAt: DateTime.now(),
          ),
        );
        if (context.mounted) {
          Navigator.of(sheetContext).pop();
          context.push(
            '/messaging/chat/$conversationId',
            extra: <String, dynamic>{'targetUid': note.uid},
          );
        }
      },
    ),
  );
}

/// Online-user bubble that continues the Notes row: avatar with the live dot,
/// name below, tap opens (or creates) the direct conversation.
class _OnlineUserTile extends ConsumerWidget {
  const _OnlineUserTile({
    required this.currentUid,
    required this.uid,
    required this.data,
  });

  final String currentUid;
  final String uid;
  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final name = (data['displayName'] as String?)?.trim();
    final username = (data['username'] as String?)?.trim();
    final label = (name != null && name.isNotEmpty)
        ? name
        : (username != null && username.isNotEmpty ? username : 'User');
    final photoUrl = data['photoUrl'] as String?;

    return PressScale(
      child: GestureDetector(
        onTap: () async {
          final convId = await ref
              .read(chatRepositoryProvider)
              .ensureDirectConversation(
                firstUid: currentUid,
                secondUid: uid,
              );
          if (!context.mounted) return;
          context.push(
            '/messaging/chat/$convId',
            extra: {
              'targetUid': uid,
              'targetName': label,
              'targetPhotoUrl': photoUrl,
            },
          );
        },
        child: SizedBox(
          width: 78,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              AvatarWidget(
                photoUrl: photoUrl,
                name: label,
                radius: 28,
                isOnline: true,
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: cs.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Opens the signed-in user's existing note composer from any feature surface.
Future<void> showCurrentUserNoteComposer(
  BuildContext context,
  WidgetRef ref,
) async {
  final user = ref.read(authRepositoryProvider).currentUser;
  if (user == null) return;

  final displayName = (user.displayName?.trim().isNotEmpty ?? false)
      ? user.displayName!.trim()
      : 'You';
  final emailUsername = user.email?.split('@').first ?? '';
  final username = emailUsername.isNotEmpty ? emailUsername : 'user';
  var activeNotes = ref.read(activeNotesProvider).valueOrNull;
  if (activeNotes == null) {
    try {
      activeNotes = await ref.read(activeNotesProvider.future);
    } catch (_) {
      activeNotes = const <NoteModel>[];
    }
  }
  if (!context.mounted) return;
  final ownNote = (activeNotes ?? const <NoteModel>[])
      .where((note) => note.uid == user.uid)
      .firstOrNull;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) => _NoteComposerSheet(
      existing: ownNote,
      onSave: (text, emoji) async {
        await ref
            .read(notesRepositoryProvider)
            .publishNote(
              uid: user.uid,
              username: username,
              displayName: displayName,
              photoUrl: user.photoURL,
              text: text,
              emoji: emoji,
            );
      },
      onDelete: ownNote == null
          ? null
          : () async {
              await ref.read(notesRepositoryProvider).deleteNote(user.uid);
            },
    ),
  );
}

class _NoteBubbleTile extends StatelessWidget {
  const _NoteBubbleTile({
    required this.label,
    required this.bubbleText,
    required this.photoUrl,
    required this.fallbackName,
    required this.hasNote,
    required this.isOwn,
    required this.onTap,
  });

  final String label;
  final String bubbleText;
  final String? photoUrl;
  final String fallbackName;
  final bool hasNote;
  final bool isOwn;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 78,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: [
            Positioned(
              top: 22,
              child: AvatarWidget(
                photoUrl: photoUrl,
                name: fallbackName,
                radius: 28,
              ),
            ),
            if (isOwn && !hasNote)
              Positioned(
                top: 58,
                right: 8,
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: cs.primary,
                    shape: BoxShape.circle,
                    border: Border.all(color: cs.surface, width: 2),
                  ),
                  child: Icon(Icons.add, size: 13, color: cs.onPrimary),
                ),
              ),
            Positioned(
              top: 0,
              child: Container(
                constraints: const BoxConstraints(maxWidth: 78, minWidth: 52),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: hasNote
                      ? cs.surfaceContainerHighest
                      : cs.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: cs.outlineVariant.withValues(alpha: 0.45),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Text(
                  bubbleText,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: tt.labelSmall?.copyWith(
                    fontSize: 10.5,
                    height: 1.15,
                    color: hasNote ? cs.onSurface : cs.onSurfaceVariant,
                    fontWeight: hasNote ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: tt.labelSmall?.copyWith(
                  color: isOwn ? cs.onSurfaceVariant : cs.onSurface,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoteComposerSheet extends StatefulWidget {
  const _NoteComposerSheet({
    this.existing,
    required this.onSave,
    this.onDelete,
  });

  final NoteModel? existing;
  final Future<void> Function(String text, String? emoji) onSave;
  final Future<void> Function()? onDelete;

  @override
  State<_NoteComposerSheet> createState() => _NoteComposerSheetState();
}

class _NoteComposerSheetState extends State<_NoteComposerSheet> {
  static const _quickEmojis = ['✨', '🔥', '☕', '🎧', '💭', '📍', '😎'];

  late final TextEditingController _controller;
  String? _selectedEmoji;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.existing?.text ?? '');
    _selectedEmoji = widget.existing?.emoji;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _submitting) return;
    setState(() => _submitting = true);
    try {
      await widget.onSave(text, _selectedEmoji);
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _delete() async {
    final onDelete = widget.onDelete;
    if (onDelete == null || _submitting) return;
    setState(() => _submitting = true);
    try {
      await onDelete();
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, bottomInset + 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                widget.existing == null ? 'New 24h Note' : 'Edit 24h Note',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              Text(
                'Disappears in 24h',
                style: Theme.of(
                  context,
                ).textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: _quickEmojis.map((emoji) {
              final selected = _selectedEmoji == emoji;
              return ChoiceChip(
                label: Text(emoji, style: const TextStyle(fontSize: 16)),
                selected: selected,
                onSelected: (value) =>
                    setState(() => _selectedEmoji = value ? emoji : null),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            maxLength: NoteModel.maxLength,
            autofocus: true,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            decoration: const InputDecoration(
              hintText: 'Share a thought...',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (widget.onDelete != null)
                TextButton.icon(
                  onPressed: _submitting ? null : _delete,
                  icon: Icon(Icons.delete_outline, color: cs.error),
                  label: Text('Delete', style: TextStyle(color: cs.error)),
                ),
              const Spacer(),
              FilledButton(
                onPressed: _submitting ? null : _submit,
                child: _submitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Share'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NoteViewerSheet extends StatefulWidget {
  const _NoteViewerSheet({required this.note, required this.onReply});

  final NoteModel note;
  final Future<void> Function(String replyText) onReply;

  @override
  State<_NoteViewerSheet> createState() => _NoteViewerSheetState();
}

class _NoteViewerSheetState extends State<_NoteViewerSheet> {
  final _replyController = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _replyController.dispose();
    super.dispose();
  }

  String _remainingLabel() {
    final rem = widget.note.remainingTime;
    if (rem.inHours >= 1) return '${rem.inHours}h left';
    if (rem.inMinutes >= 1) return '${rem.inMinutes}m left';
    return 'Expiring soon';
  }

  Future<void> _sendReply() async {
    final text = _replyController.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await widget.onReply(text);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, bottomInset + 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AvatarWidget(
                photoUrl: widget.note.photoUrl,
                name: widget.note.displayName.isNotEmpty
                    ? widget.note.displayName
                    : widget.note.username,
                radius: 22,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.note.displayName.isNotEmpty
                          ? widget.note.displayName
                          : widget.note.username,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${widget.note.displayName} • ${_remainingLabel()}',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              widget.note.displayText,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _replyController,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _sendReply(),
                  decoration: const InputDecoration(
                    hintText: 'Send a reply...',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                onPressed: _sending ? null : _sendReply,
                icon: _sending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send_rounded),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
