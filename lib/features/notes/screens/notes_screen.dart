import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/widgets/avatar_widget.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/notes/models/note_model.dart';
import 'package:postgram/features/notes/repositories/notes_repository.dart';
import 'package:postgram/features/notes/widgets/notes_strip.dart';

/// Standalone Notes hub: lists every active 24-hour note, lets the signed-in
/// user create/edit/delete their own note, all wired to [NotesRepository] via
/// [activeNotesProvider] (a live Firestore stream, so the list self-refreshes).
class NotesScreen extends ConsumerWidget {
  const NotesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final user = ref.watch(authRepositoryProvider).currentUser;
    final uid = user?.uid ?? '';
    final notesAsync = ref.watch(activeNotesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notes'),
        actions: [
          IconButton(
            tooltip: 'Add note',
            icon: const Icon(Icons.edit_note_rounded),
            onPressed: () => showCurrentUserNoteComposer(context, ref),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showCurrentUserNoteComposer(context, ref),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add note'),
      ),
      body: notesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.cloud_off_rounded, size: 40, color: cs.error),
                const SizedBox(height: 12),
                Text(
                  'Could not load notes',
                  style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  '$error',
                  textAlign: TextAlign.center,
                  style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 16),
                FilledButton.tonal(
                  onPressed: () => ref.invalidate(activeNotesProvider),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
        data: (notes) {
          NoteModel? ownNote;
          final others = <NoteModel>[];
          for (final note in notes) {
            if (note.uid == uid) {
              ownNote = note;
            } else {
              others.add(note);
            }
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
            children: [
              _YourNoteCard(
                ownNote: ownNote,
                onAddOrEdit: () => showCurrentUserNoteComposer(context, ref),
                onDelete: ownNote == null
                    ? null
                    : () => _confirmDelete(context, ref, uid),
              ),
              const SizedBox(height: 28),
              Text(
                'Active notes',
                style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                'Notes from people you follow · disappear after 24h',
                style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 12),
              if (others.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 32),
                  child: Center(
                    child: Text(
                      'No active notes right now.\nShare yours to start a conversation.',
                      textAlign: TextAlign.center,
                      style: tt.bodyMedium?.copyWith(
                        color: cs.onSurfaceVariant,
                        height: 1.4,
                      ),
                    ),
                  ),
                )
              else
                for (final note in others)
                  _NoteTile(
                    note: note,
                    onTap: () => showNoteReplySheet(context, ref, note),
                  ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    String uid,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete your note?'),
        content: const Text('This note will disappear immediately.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(
              context,
            ).colorScheme.error),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await ref.read(notesRepositoryProvider).deleteNote(uid);
      ref.invalidate(activeNotesProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Note deleted')),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not delete note: $error')),
        );
      }
    }
  }
}

/// Card showing the signed-in user's own note with create/edit/delete actions.
class _YourNoteCard extends StatelessWidget {
  const _YourNoteCard({
    required this.ownNote,
    required this.onAddOrEdit,
    required this.onDelete,
  });

  final NoteModel? ownNote;
  final VoidCallback onAddOrEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final note = ownNote;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: cs.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Your note',
                  style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                if (note != null)
                  Text(
                    _remainingLabel(note),
                    style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (note == null)
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: onAddOrEdit,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 18,
                  ),
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: cs.outlineVariant),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add_rounded, size: 18, color: cs.primary),
                      const SizedBox(width: 8),
                      Text(
                        'Share a note',
                        style: tt.bodyMedium?.copyWith(color: cs.primary),
                      ),
                    ],
                  ),
                ),
              )
            else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  note.displayText,
                  style: tt.bodyLarge,
                ),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                TextButton.icon(
                  onPressed: onAddOrEdit,
                  icon: Icon(
                    note == null ? Icons.add_rounded : Icons.edit_rounded,
                    size: 18,
                  ),
                  label: Text(note == null ? 'Add' : 'Edit'),
                ),
                if (onDelete != null)
                  TextButton.icon(
                    onPressed: onDelete,
                    icon: Icon(Icons.delete_outline_rounded, color: cs.error),
                    label: Text('Delete', style: TextStyle(color: cs.error)),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Row for another user's active note; tapping opens the reply/viewer sheet.
class _NoteTile extends StatelessWidget {
  const _NoteTile({required this.note, required this.onTap});

  final NoteModel note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final name = note.displayName.isNotEmpty ? note.displayName : note.username;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              AvatarWidget(
                photoUrl: note.photoUrl,
                name: name,
                radius: 24,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tt.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      note.displayText,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                _remainingLabel(note),
                style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: cs.onSurfaceVariant,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _remainingLabel(NoteModel note) {
  final rem = note.remainingTime;
  if (rem.inHours >= 1) return '${rem.inHours}h left';
  if (rem.inMinutes >= 1) return '${rem.inMinutes}m left';
  return 'Expiring soon';
}
