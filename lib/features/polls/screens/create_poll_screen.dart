import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/polls/models/poll_model.dart';
import 'package:postgram/features/polls/repositories/poll_repository.dart';

const _minOptions = 2;
const _maxOptions = 4;

const _durations = <(String, Duration)>[
  ('1 hour', Duration(hours: 1)),
  ('6 hours', Duration(hours: 6)),
  ('1 day', Duration(days: 1)),
  ('3 days', Duration(days: 3)),
  ('7 days', Duration(days: 7)),
];

/// Creates a standalone poll post through [PollRepository.createPollPost].
class CreatePollScreen extends ConsumerStatefulWidget {
  const CreatePollScreen({super.key});

  @override
  ConsumerState<CreatePollScreen> createState() => _CreatePollScreenState();
}

class _CreatePollScreenState extends ConsumerState<CreatePollScreen> {
  final _question = TextEditingController();
  final List<TextEditingController> _options = [
    TextEditingController(),
    TextEditingController(),
  ];
  final List<String?> _emojis = [null, null];
  Duration _duration = const Duration(days: 1);
  PollVisibility _visibility = PollVisibility.public;
  bool _publishing = false;

  @override
  void dispose() {
    _question.dispose();
    for (final controller in _options) {
      controller.dispose();
    }
    super.dispose();
  }

  void _addOption() {
    if (_options.length >= _maxOptions) return;
    setState(() {
      _options.add(TextEditingController());
      _emojis.add(null);
    });
  }

  void _removeOption(int index) {
    if (_options.length <= _minOptions) return;
    final removed = _options.removeAt(index);
    _emojis.removeAt(index);
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) => removed.dispose());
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
                  if (_emojis[index] != null)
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
    setState(() => _emojis[index] = chosen.isEmpty ? null : chosen);
  }

  void _feedback(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _publish() async {
    final question = _question.text.trim();
    final optionEntries = <(String text, String? emoji)>[
      for (var i = 0; i < _options.length; i++)
        if (_options[i].text.trim().isNotEmpty)
          (_options[i].text.trim(), _emojis[i]),
    ];
    final answers = [for (final e in optionEntries) e.$1];
    if (question.isEmpty) {
      _feedback('Enter a question.');
      return;
    }
    if (answers.length < _minOptions) {
      _feedback('Add at least two options.');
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
      final emailName = user.email?.split('@').first ?? 'user';
      final name = user.displayName?.trim();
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
            username: emailName,
            displayName: name?.isNotEmpty == true ? name! : emailName,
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

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final canAddOption = _options.length < _maxOptions;

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        title: const Text('Create poll'),
        actions: [
          TextButton(
            onPressed: _publishing ? null : _publish,
            child: Text(
              'Publish',
              style: TextStyle(
                color: _publishing ? p.textDisabled : p.brand,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                _SectionLabel('Question'),
                _PollField(
                  controller: _question,
                  hint: 'Ask a question',
                  maxLength: 200,
                ),
                const SizedBox(height: 20),
                _SectionLabel('Options'),
                for (var i = 0; i < _options.length; i++)
                  Padding(
                    key: ObjectKey(_options[i]),
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => _pickEmoji(i),
                          child: Container(
                            width: 44,
                            height: 48,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: p.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: p.border),
                            ),
                            child: _emojis[i] != null
                                ? Text(_emojis[i]!, style: const TextStyle(fontSize: 20))
                                : Icon(Icons.add_reaction_outlined,
                                    size: 20, color: p.textMuted),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _PollField(
                            controller: _options[i],
                            hint: 'Option ${i + 1}',
                            maxLength: 100,
                          ),
                        ),
                        if (_options.length > _minOptions)
                          IconButton(
                            tooltip: 'Remove option',
                            icon: Icon(Icons.remove_circle_outline_rounded,
                                color: p.textMuted),
                            onPressed: () => _removeOption(i),
                          ),
                      ],
                    ),
                  ),
                if (canAddOption)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: _addOption,
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Add option'),
                    ),
                  ),
                const SizedBox(height: 20),
                _SectionLabel('Duration'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (label, value) in _durations)
                      _OptionChip(
                        label: label,
                        selected: _duration == value,
                        onTap: () => setState(() => _duration = value),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                _SectionLabel('Who can vote'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final visibility in PollVisibility.values)
                      _OptionChip(
                        label: _visibilityLabel(visibility),
                        selected: _visibility == visibility,
                        onTap: () => setState(() => _visibility = visibility),
                      ),
                  ],
                ),
                const SizedBox(height: 28),
                FilledButton(
                  onPressed: _publishing ? null : _publish,
                  style: FilledButton.styleFrom(
                    backgroundColor: p.brand,
                    foregroundColor: p.onBrand,
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: _publishing
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: p.onBrand,
                          ),
                        )
                      : const Text(
                          'Publish poll',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _visibilityLabel(PollVisibility visibility) {
    return switch (visibility) {
      PollVisibility.public => 'Everyone',
      PollVisibility.followersOnly => 'Followers',
      PollVisibility.mentionedOnly => 'Mentioned only',
    };
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          color: context.palette.textSecondary,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _PollField extends StatelessWidget {
  const _PollField({
    required this.controller,
    required this.hint,
    required this.maxLength,
  });

  final TextEditingController controller;
  final String hint;
  final int maxLength;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    OutlineInputBorder border(Color color) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: color),
        );

    return TextField(
      controller: controller,
      maxLength: maxLength,
      style: TextStyle(color: p.textPrimary),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: p.textMuted),
        counterText: '',
        filled: true,
        fillColor: p.surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: border(p.border),
        enabledBorder: border(p.border),
        focusedBorder: border(p.brand),
      ),
    );
  }
}

class _OptionChip extends StatelessWidget {
  const _OptionChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      backgroundColor: p.surface,
      selectedColor: p.brandSoft,
      side: BorderSide(color: selected ? p.brand : p.border),
      labelStyle: TextStyle(
        color: selected ? p.brand : p.textPrimary,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
      ),
    );
  }
}
