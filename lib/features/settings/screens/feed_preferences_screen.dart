import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/settings/controllers/feed_preferences_controller.dart';
import 'package:postgram/features/settings/models/feed_preferences_model.dart';

/// ============================================================================
/// FEED PREFERENCES SCREEN
/// ============================================================================
///
/// Lets the user choose which feeds appear, preferred languages, topics of
/// interest and muted keywords. All state is read from and written to
/// [feedPreferencesControllerProvider] (Firestore via the repository).
///
/// ============================================================================

class FeedPreferencesScreen extends ConsumerStatefulWidget {
  const FeedPreferencesScreen({super.key});

  @override
  ConsumerState<FeedPreferencesScreen> createState() =>
      _FeedPreferencesScreenState();
}

class _FeedPreferencesScreenState extends ConsumerState<FeedPreferencesScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref
        .read(feedPreferencesControllerProvider.notifier)
        .loadPreferences());
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final state = ref.watch(feedPreferencesControllerProvider);
    final controller = ref.read(feedPreferencesControllerProvider.notifier);
    final prefs = state.preferences;

    ref.listen<FeedPreferencesState>(feedPreferencesControllerProvider,
        (previous, next) {
      if (next.error != null && next.error != previous?.error) {
        _snack(next.error!);
      }
    });

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: palette.textPrimary),
          onPressed: () => context.pop(),
        ),
        title: Text(
          'Feed preferences',
          style: TextStyle(
            color: palette.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Reset to default',
            icon: Icon(Icons.restart_alt_rounded, color: palette.textSecondary),
            onPressed: state.isLoading
                ? null
                : () => _confirmReset(context, controller),
          ),
        ],
      ),
      body: SafeArea(
        child: state.isLoading && state.preferences == defaultFeedPreferences
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: controller.loadPreferences,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth >= 720;
                    final horizontal = wide ? 32.0 : 16.0;
                    final maxWidth = wide ? 720.0 : double.infinity;
                    return ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(
                          horizontal, 8, horizontal, 32),
                      children: [
                        Center(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(maxWidth: maxWidth),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _Section(
                                  title: 'Feeds',
                                  subtitle:
                                      'Choose which timelines appear on your home screen.',
                                  children: [
                                    _ToggleTile(
                                      icon: Icons.people_alt_rounded,
                                      title: 'Following',
                                      subtitle: 'Posts from people you follow',
                                      value: prefs.showFollowingFeed,
                                      onChanged: (v) => controller
                                          .toggleContentPreference(
                                              FeedContentType.following, v),
                                    ),
                                    _ToggleTile(
                                      icon: Icons.schedule_rounded,
                                      title: 'Recent',
                                      subtitle: 'Latest posts across Postgram',
                                      value: prefs.showRecentPosts,
                                      onChanged: (v) =>
                                          controller.toggleContentPreference(
                                              FeedContentType.recent, v),
                                    ),
                                    _ToggleTile(
                                      icon: Icons.auto_awesome_rounded,
                                      title: 'Recommended',
                                      subtitle:
                                          'Suggested posts based on your interests',
                                      value: prefs.showRecommendedContent,
                                      onChanged: (v) =>
                                          controller.toggleContentPreference(
                                              FeedContentType.recommended, v),
                                    ),
                                  ],
                                ),
                                if (!prefs.hasAnyFeedEnabled)
                                  const Padding(
                                    padding: EdgeInsets.only(top: 12),
                                    child: _InfoBanner(
                                      text:
                                          'Turn on at least one feed so your home screen has content.',
                                    ),
                                  ),
                                const SizedBox(height: 24),
                                _Section(
                                  title: 'Languages',
                                  subtitle:
                                      'Posts are prioritised in these languages.',
                                  trailing: TextButton(
                                    onPressed: () => _pickLanguages(
                                        context, controller, prefs),
                                    child: const Text('Edit'),
                                  ),
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.all(16),
                                      child: prefs.preferredLanguages.isEmpty
                                          ? Text(
                                              'No language selected',
                                              style: TextStyle(
                                                  color: palette.textMuted),
                                            )
                                          : Wrap(
                                              spacing: 8,
                                              runSpacing: 8,
                                              children: [
                                                for (final lang
                                                    in prefs.preferredLanguages)
                                                  Chip(
                                                    label: Text(lang),
                                                    backgroundColor:
                                                        palette.brandSoft,
                                                    labelStyle: TextStyle(
                                                        color: palette.brand,
                                                        fontWeight:
                                                            FontWeight.w600),
                                                    side: BorderSide.none,
                                                  ),
                                              ],
                                            ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 24),
                                _Section(
                                  title: 'Topics',
                                  subtitle:
                                      'Tap topics to show more of them in Recommended.',
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.all(16),
                                      child: Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: [
                                          for (final topic
                                              in FeedPreferences.allTopics)
                                            FilterChip(
                                              avatar: Icon(
                                                topic.icon,
                                                size: 18,
                                                color: prefs.selectedTopics
                                                        .contains(topic)
                                                    ? palette.onBrand
                                                    : palette.textSecondary,
                                              ),
                                              label: Text(topic.displayName),
                                              selected: prefs.selectedTopics
                                                  .contains(topic),
                                              showCheckmark: false,
                                              selectedColor: palette.brand,
                                              backgroundColor: palette.elevated,
                                              side: BorderSide(
                                                  color: palette.border),
                                              labelStyle: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                color: prefs.selectedTopics
                                                        .contains(topic)
                                                    ? palette.onBrand
                                                    : palette.textPrimary,
                                              ),
                                              onSelected: (v) => controller
                                                  .toggleTopic(topic, v),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 24),
                                _Section(
                                  title: 'Muted keywords',
                                  subtitle:
                                      'Posts containing these words are hidden from your feed.',
                                  trailing: TextButton.icon(
                                    onPressed: () =>
                                        _addKeyword(context, controller),
                                    icon: const Icon(Icons.add_rounded, size: 18),
                                    label: const Text('Add'),
                                  ),
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.all(16),
                                      child: prefs.mutedKeywords.isEmpty
                                          ? Text(
                                              'No muted keywords yet',
                                              style: TextStyle(
                                                  color: palette.textMuted),
                                            )
                                          : Wrap(
                                              spacing: 8,
                                              runSpacing: 8,
                                              children: [
                                                for (final word
                                                    in prefs.mutedKeywords)
                                                  InputChip(
                                                    label: Text(word),
                                                    backgroundColor:
                                                        palette.negativeSoft,
                                                    labelStyle: TextStyle(
                                                        color: palette.negative,
                                                        fontWeight:
                                                            FontWeight.w600),
                                                    side: BorderSide.none,
                                                    onDeleted: () => controller
                                                        .removeMutedKeyword(
                                                            word),
                                                    deleteIconColor:
                                                        palette.negative,
                                                  ),
                                              ],
                                            ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 32),
                                if (state.isLoading)
                                  const Center(
                                      child: Padding(
                                    padding: EdgeInsets.all(8),
                                    child: CircularProgressIndicator(),
                                  )),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
      ),
    );
  }

  Future<void> _confirmReset(
      BuildContext context, FeedPreferencesController controller) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset feed preferences?'),
        content: const Text(
            'All feeds, languages, topics and muted keywords will return to defaults.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Reset')),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await controller.resetToDefault();
      if (context.mounted) _snack('Feed preferences reset');
    }
  }

  Future<void> _addKeyword(
      BuildContext context, FeedPreferencesController controller) async {
    final text = await showDialog<String>(
      context: context,
      builder: (ctx) => const _KeywordDialog(),
    );
    final keyword = text?.trim().toLowerCase() ?? '';
    if (keyword.isEmpty) return;
    if (controller.isKeywordMuted(keyword)) {
      _snack('"$keyword" is already muted');
      return;
    }
    await controller.addMutedKeyword(keyword);
  }

  Future<void> _pickLanguages(BuildContext context,
      FeedPreferencesController controller, FeedPreferences prefs) async {
    final selected = await showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => _LanguageSheet(initial: prefs.preferredLanguages),
    );
    if (selected != null) {
      await controller.updatePreferredLanguages(selected);
    }
  }
}

/// --------------------------------------------------------------------------
/// Building blocks
/// --------------------------------------------------------------------------

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.subtitle,
    required this.children,
    this.trailing,
  });

  final String title;
  final String subtitle;
  final List<Widget> children;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(color: palette.textMuted, fontSize: 13),
                  ),
                ],
              ),
            ),
            if (trailing != null) trailing!,
          ],
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: palette.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: palette.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) Divider(height: 1, color: palette.border),
                children[i],
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ToggleTile extends StatelessWidget {
  const _ToggleTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SwitchListTile.adaptive(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      secondary: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: value ? palette.brandSoft : palette.subtle,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, size: 20, color: value ? palette.brand : palette.textMuted),
      ),
      title: Text(
        title,
        style: TextStyle(
            color: palette.textPrimary, fontWeight: FontWeight.w600),
      ),
      subtitle: Text(subtitle,
          style: TextStyle(color: palette.textMuted, fontSize: 13)),
      value: value,
      activeThumbColor: palette.brand,
      onChanged: onChanged,
    );
  }
}

class _InfoBanner extends StatelessWidget {
  const _InfoBanner({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.cautionSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded, color: palette.caution, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: palette.textPrimary, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _KeywordDialog extends StatefulWidget {
  const _KeywordDialog();

  @override
  State<_KeywordDialog> createState() => _KeywordDialogState();
}

class _KeywordDialogState extends State<_KeywordDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Mute a keyword'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 40,
        textInputAction: TextInputAction.done,
        onSubmitted: (v) => Navigator.pop(context, v),
        decoration: const InputDecoration(
          hintText: 'e.g. spoiler',
          border: OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel')),
        FilledButton(
            onPressed: () => Navigator.pop(context, _controller.text),
            child: const Text('Mute')),
      ],
    );
  }
}

class _LanguageSheet extends StatefulWidget {
  const _LanguageSheet({required this.initial});

  final List<String> initial;

  @override
  State<_LanguageSheet> createState() => _LanguageSheetState();
}

class _LanguageSheetState extends State<_LanguageSheet> {
  late final Set<String> _selected = {...widget.initial};

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Preferred languages',
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final lang in FeedPreferences.availableLanguages)
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(lang,
                          style: TextStyle(color: palette.textPrimary)),
                      value: _selected.contains(lang),
                      activeColor: palette.brand,
                      onChanged: (v) => setState(() {
                        if (v == true) {
                          _selected.add(lang);
                        } else {
                          _selected.remove(lang);
                        }
                      }),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.pop(
                  context,
                  FeedPreferences.availableLanguages
                      .where(_selected.contains)
                      .toList(),
                ),
                child: const Text('Save'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
