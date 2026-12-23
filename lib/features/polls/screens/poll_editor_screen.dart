import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/polls/models/poll_model.dart';
import 'package:postgram/features/polls/repositories/poll_repository.dart';
import 'package:postgram/features/posts/models/composer_state.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Poll composer matching crosscheck poll creation screens without demo data.
///
/// When [attachToPost] is true the editor does not publish a poll on its own:
/// it returns the drafted poll to the post composer, which attaches it to the
/// post when the post is published.
class PollEditorScreen extends ConsumerStatefulWidget {
  const PollEditorScreen({super.key, this.imageUrl, this.attachToPost = false});

  final String? imageUrl;
  final bool attachToPost;

  @override
  ConsumerState<PollEditorScreen> createState() => _PollEditorScreenState();
}

class _PollEditorScreenState extends ConsumerState<PollEditorScreen> {
  Color get _purple => context.palette.brand;
  Color get _ink => context.palette.textPrimary;
  Color get _line => context.palette.border;

  final _questionController = TextEditingController();
  final List<TextEditingController> _optionControllers = [
    TextEditingController(),
    TextEditingController(),
  ];
  final List<String?> _optionEmojis = [null, null];
  Duration _duration = const Duration(hours: 24);
  PollVisibility _visibility = PollVisibility.public;
  bool _publishing = false;

  @override
  void dispose() {
    _questionController.dispose();
    for (final controller in _optionControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _publish() async {
    if (_publishing) return;
    final question = _questionController.text.trim();
    final optionEntries = <(String text, String? emoji)>[
      for (var i = 0; i < _optionControllers.length; i++)
        if (_optionControllers[i].text.trim().isNotEmpty)
          (_optionControllers[i].text.trim(), _optionEmojis[i]),
    ];
    final answers = [for (final e in optionEntries) e.$1];
    if (question.isEmpty) {
      _feedback('Write a question before publishing.');
      return;
    }
    if (answers.length < 2) {
      _feedback('Add at least two poll options.');
      return;
    }
    if (answers.toSet().length != answers.length) {
      _feedback('Options must be different.');
      return;
    }
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null) {
      context.go('/login');
      return;
    }

    setState(() => _publishing = true);
    try {
      if (widget.attachToPost) {
        if (!mounted) return;
        context.pop(
          PostPollDraft(
            question: question,
            options: answers,
            durationHours: _duration.inHours,
            visibility: _visibility.name,
          ),
        );
        return;
      }
      final profileName = user.displayName?.trim();
      final result = await ref.read(pollRepositoryProvider).createPollPost(
            question: question,
            options: [
              for (var i = 0; i < optionEntries.length; i++)
                PollOption(
                  id: 'option_$i',
                  text: optionEntries[i].$1,
                  emoji: optionEntries[i].$2,
                ),
            ],
            username: user.email?.split('@').first ?? 'user',
            displayName: profileName?.isNotEmpty == true
                ? profileName!
                : user.email?.split('@').first ?? 'Postgram User',
            userAvatar: user.photoURL,
            duration: _duration,
            visibility: _visibility,
          );
      if (!mounted) return;
      context.pushReplacement('/publish-success', extra: result.post);
    } catch (error) {
      if (!mounted) return;
      _feedback('Could not publish poll: $error');
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  void _feedback(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _chooseDuration() async {
    final selected = await showModalBottomSheet<Duration>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final value in PollDuration.options)
              ListTile(
                title: Text(PollDuration.format(value)),
                trailing: value == _duration
                    ? Icon(Icons.check_rounded, color: _purple)
                    : null,
                onTap: () => Navigator.of(context).pop(value),
              ),
          ],
        ),
      ),
    );
    if (selected != null) setState(() => _duration = selected);
  }

  Future<void> _chooseVisibility() async {
    final selected = await showModalBottomSheet<PollVisibility>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final value in PollVisibility.values)
              ListTile(
                title: Text(_visibilityName(value)),
                trailing: value == _visibility
                    ? Icon(Icons.check_rounded, color: _purple)
                    : null,
                onTap: () => Navigator.of(context).pop(value),
              ),
          ],
        ),
      ),
    );
    if (selected != null) setState(() => _visibility = selected);
  }

  String _visibilityName(PollVisibility value) => switch (value) {
        PollVisibility.public => 'Public',
        PollVisibility.followersOnly => 'Followers',
        PollVisibility.mentionedOnly => 'Mentioned people',
      };

  String get _durationLabel {
    final value = _duration;
    if (value.inDays >= 1) {
      return '${value.inDays} ${value.inDays == 1 ? 'day' : 'days'}';
    }
    if (value.inHours >= 1) {
      return '${value.inHours} ${value.inHours == 1 ? 'hour' : 'hours'}';
    }
    return '${value.inMinutes} minutes';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.background,
        elevation: 0,
        leadingWidth: 76,
        leading: TextButton(
          onPressed: _publishing ? null : () => context.pop(),
          child: Text('Cancel', style: TextStyle(color: _ink)),
        ),
        title: AppBarTitleWithLogo(child: Text(
          'Create a Poll',
          style: TextStyle(color: _ink, fontWeight: FontWeight.w700),
        )),
        centerTitle: true,
        actions: [
          TextButton(
            onPressed: _publishing ? null : _publish,
            child: _publishing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(
                    'Done',
                    style:
                        TextStyle(color: _purple, fontWeight: FontWeight.w700),
                  ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _SectionHeading(
                  icon: Icons.bar_chart_rounded,
                  title: 'Poll Question',
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _questionController,
                  maxLength: 300,
                  maxLines: 2,
                  onChanged: (_) => setState(() {}),
                  decoration: _fieldDecoration('What would you like to ask?'),
                  style: TextStyle(color: _ink, fontSize: 14),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    '${_questionController.text.characters.length}/300',
                    style: TextStyle(color: context.palette.textSecondary, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: _SectionHeading(
                        icon: Icons.add_circle_outline_rounded,
                        title: 'Poll Options',
                      ),
                    ),
                    Text('${_optionControllers.length}/4',
                        style: TextStyle(color: context.palette.textSecondary, fontSize: 13)),
                  ],
                ),
                const SizedBox(height: 8),
                for (var i = 0; i < _optionControllers.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      children: [
                        InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => _pickEmoji(i),
                          child: Container(
                            width: 34,
                            height: 34,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: context.palette.brandSoft,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: _optionEmojis[i] != null
                                ? Text(_optionEmojis[i]!,
                                    style: const TextStyle(fontSize: 17))
                                : Text('${i + 1}',
                                    style: TextStyle(
                                        color: _purple, fontWeight: FontWeight.w700)),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _optionControllers[i],
                            maxLength: 80,
                            onChanged: (_) => setState(() {}),
                            decoration: _fieldDecoration('Option ${i + 1}')
                                .copyWith(counterText: ''),
                            style: TextStyle(color: _ink, fontSize: 14),
                          ),
                        ),
                        if (_optionControllers.length > 2)
                          IconButton(
                            tooltip: 'Remove option',
                            onPressed: () => _removeOption(i),
                            icon: Icon(Icons.delete_outline_rounded,
                                color: _purple, size: 20),
                          ),
                      ],
                    ),
                  ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _optionControllers.length < 4 ? _addOption : null,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Add Option'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _purple,
                    side: BorderSide(color: _line),
                    minimumSize: const Size.fromHeight(42),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _card(
            child: Column(
              children: [
                _settingRow(
                  icon: Icons.access_time_rounded,
                  title: 'Poll Duration',
                  value: _durationLabel,
                  onTap: _chooseDuration,
                ),
                Divider(height: 22, color: context.palette.border),
                _settingRow(
                  icon: Icons.visibility_outlined,
                  title: 'Voting Visibility',
                  value: _visibilityName(_visibility),
                  onTap: _chooseVisibility,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _SectionHeading(
                  icon: Icons.visibility_outlined,
                  title: 'Preview',
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: context.palette.background,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: context.palette.brandSoft),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _questionController.text.trim().isEmpty
                            ? 'Your poll question will appear here'
                            : _questionController.text.trim(),
                        style: TextStyle(
                            color: _ink,
                            fontSize: 14,
                            fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 10),
                      for (var i = 0; i < _optionControllers.length; i++)
                        if (_optionControllers[i].text.trim().isNotEmpty)
                          Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: context.palette.surface,
                              border:
                                  Border.all(color: context.palette.brandSoft),
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Text(
                                _optionEmojis[i] != null
                                    ? '${_optionEmojis[i]} ${_optionControllers[i].text.trim()}'
                                    : _optionControllers[i].text.trim(),
                                style: TextStyle(color: _ink)),
                          ),
                      Text(
                        'Ends in $_durationLabel · ${_visibilityName(_visibility)}',
                        style: TextStyle(color: context.palette.textSecondary, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _publishing ? null : _publish,
              style: FilledButton.styleFrom(
                backgroundColor: _purple,
                foregroundColor: context.palette.onBrand,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              child: Text(_publishing ? 'Publishing…' : 'Create Poll'),
            ),
          ),
          if (widget.imageUrl?.isNotEmpty == true) ...[
            const SizedBox(height: 8),
            Text('Poll will be attached to the selected media',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(color: context.palette.textSecondary)),
          ],
        ],
      ),
    );
  }

  InputDecoration _fieldDecoration(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: context.palette.textMuted, fontSize: 14),
        filled: true,
        fillColor: context.palette.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: _line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: _line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: _purple, width: 1.5),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        counterStyle: TextStyle(color: context.palette.textSecondary, fontSize: 10),
      );

  Widget _card({required Widget child}) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.palette.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: context.palette.border),
          boxShadow: [
            BoxShadow(
              color: context.palette.subtle,
              blurRadius: 10,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: child,
      );

  Widget _settingRow({
    required IconData icon,
    required String title,
    required String value,
    required VoidCallback onTap,
  }) =>
      InkWell(
        onTap: onTap,
        child: Row(
          children: [
            Icon(icon, color: _purple, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(title,
                  style: TextStyle(
                      color: _ink, fontSize: 14, fontWeight: FontWeight.w600)),
            ),
            Text(value, style: TextStyle(color: context.palette.textSecondary, fontSize: 13)),
            const SizedBox(width: 4),
            Icon(Icons.keyboard_arrow_down_rounded,
                color: context.palette.textSecondary, size: 18),
          ],
        ),
      );

  void _addOption() {
    if (_optionControllers.length >= 4) return;
    setState(() {
      _optionControllers.add(TextEditingController());
      _optionEmojis.add(null);
    });
  }

  void _removeOption(int index) {
    if (_optionControllers.length <= 2) return;
    setState(() {
      _optionControllers.removeAt(index).dispose();
      _optionEmojis.removeAt(index);
    });
  }

  Future<void> _pickEmoji(int index) async {
    const quickEmojis = ['🔥', '❤️', '👍', '🎉', '😂', '😮', '🤔', '💯', '✅', '⭐', '🚀', '🎵'];
    final chosen = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Text('Pick option emoji',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  const Spacer(),
                  if (_optionEmojis[index] != null)
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(''),
                      child: const Text('Clear'),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final emoji in quickEmojis)
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => Navigator.of(ctx).pop(emoji),
                      child: Container(
                        width: 44,
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: context.palette.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: context.palette.border),
                        ),
                        child: Text(emoji, style: const TextStyle(fontSize: 22)),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (chosen == null || !mounted) return;
    setState(() => _optionEmojis[index] = chosen.isEmpty ? null : chosen);
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          const Icon(Icons.circle, size: 0),
          Icon(icon, color: context.palette.brand, size: 20),
          const SizedBox(width: 8),
          Flexible(
            child: Text(title,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: context.palette.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700)),
          ),
        ],
      );
}
