import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/widgets/postgram_ui_kit.dart';
import 'package:postgram/features/settings/providers/settings_providers.dart';
import 'package:postgram/features/settings/repositories/settings_preference_store.dart';
import 'package:postgram/features/settings/repositories/settings_repository.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// ============================================================================
/// LANGUAGE SUITE
/// ============================================================================
///
/// - [LanguageRegionScreen]        — app language, region and formats. The
///   choice is mirrored into the unified settings document so the app renders
///   in the selected locale.
/// - [TranslationPreferencesScreen] — auto translation preferences.
/// ============================================================================

class LanguageRegionScreen extends ConsumerStatefulWidget {
  const LanguageRegionScreen({super.key});

  @override
  ConsumerState<LanguageRegionScreen> createState() =>
      _LanguageRegionScreenState();
}

class _LanguageRegionScreenState extends ConsumerState<LanguageRegionScreen> {
  String _language = 'English';
  String _languageQuery = '';
  String _region = 'United States';
  String _dateFormat = 'MM/DD/YYYY';
  String _timeFormat = '12-hour (AM/PM)';
  String _translation = 'Ask me';
  bool _saving = false;
  String? _settingsError;

  static const _languages = [
    ('English', 'English (United States)'),
    ('Español', 'Español (España)'),
    ('Français', 'Français (France)'),
    ('Deutsch', 'Deutsch (Deutschland)'),
    ('नेपाली', 'नेपाली (नेपाल)'),
  ];

  /// ISO language codes used by Flutter's `Locale`.
  static const _languageCodes = <String, String>{
    'en': 'English',
    'es': 'Español',
    'fr': 'Français',
    'de': 'Deutsch',
    'ne': 'नेपाली',
  };

  static const _languageCodesByName = <String, String>{
    'English': 'en',
    'Español': 'es',
    'Français': 'fr',
    'Deutsch': 'de',
    'नेपाली': 'ne',
  };

  static const _regionCodes = <String, String>{
    'United States': 'US',
    'Spain': 'ES',
    'France': 'FR',
    'Germany': 'DE',
    'Nepal': 'NP',
    'India': 'IN',
    'United Kingdom': 'GB',
  };

  static const _regionNamesByCode = <String, String>{
    'US': 'United States',
    'ES': 'Spain',
    'FR': 'France',
    'DE': 'Germany',
    'NP': 'Nepal',
    'IN': 'India',
    'GB': 'United Kingdom',
  };

  List<(String, String)> get _filteredLanguages {
    final q = _languageQuery.trim().toLowerCase();
    if (q.isEmpty) return _languages;
    return _languages
        .where((l) =>
            l.$1.toLowerCase().contains(q) || l.$2.toLowerCase().contains(q))
        .toList();
  }

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    try {
      final values =
          await SettingsPreferenceStore.read('language_preferences');
      final unified = await ref.read(settingsRepositoryProvider).loadSettings();
      if (!mounted) return;
      setState(() {
        _language = values['language'] as String? ??
            _languageCodes[unified.languageCode] ??
            _language;
        _region = values['region'] as String? ??
            _regionNamesByCode[unified.regionCode] ??
            _region;
        _dateFormat = values['dateFormat'] as String? ?? _dateFormat;
        _timeFormat = values['timeFormat'] as String? ?? _timeFormat;
        _translation = values['translation'] as String? ?? _translation;
      });
    } catch (error) {
      if (mounted) setState(() => _settingsError = error.toString());
    }
  }

  Future<void> _saveSettings() async {
    setState(() => _saving = true);
    try {
      await SettingsPreferenceStore.write('language_preferences', {
        'language': _language,
        'region': _region,
        'dateFormat': _dateFormat,
        'timeFormat': _timeFormat,
        'translation': _translation,
      });
      // Mirror the choice into the unified settings document so the app
      // actually renders in the selected language/region.
      await ref.read(settingsControllerProvider.notifier).update({
        'languageCode': _languageCodesByName[_language] ?? 'en',
        'regionCode': _regionCodes[_region] ?? 'US',
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Language and region preferences saved')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save language settings: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Pk.page(context: context, title: 'Language & Region', children: [
      if (_settingsError != null)
        InfoNote(
          text: 'Saved preferences could not be loaded: $_settingsError',
          icon: Icons.cloud_off_outlined,
        ),
      Text(
        'Choose your preferred language, region and format settings for a better experience.',
        style: TextStyle(color: context.palette.textSecondary, fontSize: 13, height: 1.5),
      ),
      const SectionLabel('App Language'),
      PkCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'This will be used for the Postgram interface, menus and notifications.',
              style: TextStyle(color: context.palette.textSecondary, fontSize: 11.5, height: 1.5),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: context.palette.background,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(Icons.search_rounded, color: context.palette.textMuted, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      onChanged: (v) => setState(() => _languageQuery = v),
                      style: TextStyle(color: context.palette.textPrimary, fontSize: 13),
                      decoration: InputDecoration(
                        hintText: 'Search languages...',
                        hintStyle: TextStyle(color: context.palette.textMuted, fontSize: 12.5),
                        border: InputBorder.none,
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            RadioGroup<String>(
              groupValue: _language,
              onChanged: (value) {
                if (value != null) setState(() => _language = value);
              },
              child: Column(
                children: [
                  for (final language in _filteredLanguages)
                    RadioListTile<String>(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      value: language.$1,
                      activeColor: Pk.violet,
                      title: Text(language.$1,
                          style: TextStyle(color: context.palette.textPrimary, fontSize: 13.5)),
                      subtitle: Text(language.$2,
                          style: TextStyle(color: context.palette.textSecondary, fontSize: 11.5)),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      const SectionLabel('Region'),
      PkCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ValueRow(
              icon: Icons.flag_outlined,
              label: 'Region',
              value: _region,
              onTap: () => _pick(
                'Region',
                _regionCodes.keys.toList(),
                _region,
                (v) => setState(() => _region = v),
              ),
            ),
          ],
        ),
      ),
      const SectionLabel('Translation'),
      PkCard(
        child: NavRow(
          icon: Icons.translate_rounded,
          title: 'Translation Preferences',
          subtitle: 'Auto-translate, original text, and never-translate languages.',
          onTap: () => context.push('/settings/translation'),
        ),
      ),
      const SectionLabel('Formats'),
      PkCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ValueRow(
              icon: Icons.event_outlined,
              label: 'Date Format',
              value: _dateFormat,
              onTap: () => _pick(
                'Date Format',
                ['MM/DD/YYYY', 'DD/MM/YYYY', 'YYYY-MM-DD'],
                _dateFormat,
                (v) => setState(() => _dateFormat = v),
              ),
            ),
            const SizedBox(height: 8),
            ValueRow(
              icon: Icons.schedule_outlined,
              label: 'Time Format',
              value: _timeFormat,
              onTap: () => _pick(
                'Time Format',
                ['12-hour (AM/PM)', '24-hour'],
                _timeFormat,
                (v) => setState(() => _timeFormat = v),
              ),
            ),
            const SizedBox(height: 8),
            ValueRow(
              icon: Icons.translate_rounded,
              label: 'Post Translation',
              value: _translation,
              onTap: () => _pick(
                'Post Translation',
                ['Ask me', 'Always translate', 'Never translate'],
                _translation,
                (v) => setState(() => _translation = v),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      PrimaryButton(
        label: _saving ? 'Saving…' : 'Save Changes',
        icon: Icons.check_rounded,
        onPressed: _saving ? null : _saveSettings,
      ),
    ]);
  }

  void _pick(String title, List<String> options, String current,
      ValueChanged<String> onChanged) {
    showModalBottomSheet(
      context: context,
      backgroundColor: context.palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              child: Text(title,
                  style: TextStyle(
                      color: context.palette.textPrimary, fontSize: 16, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(height: 8),
            for (final option in options)
              ListTile(
                dense: true,
                title: Text(option,
                    style: TextStyle(color: context.palette.textPrimary, fontSize: 13.5)),
                trailing: option == current
                    ? const Icon(Icons.check_circle_rounded,
                        color: Pk.violet, size: 19)
                    : null,
                onTap: () {
                  onChanged(option);
                  Navigator.of(ctx).pop();
                },
              ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}

/// Translation preferences — auto translation, preferred language, languages
/// never to translate, per-surface toggles and original-text display.
class TranslationPreferencesScreen extends ConsumerStatefulWidget {
  const TranslationPreferencesScreen({super.key});

  @override
  ConsumerState<TranslationPreferencesScreen> createState() =>
      _TranslationPreferencesScreenState();
}

class _TranslationPreferencesScreenState
    extends ConsumerState<TranslationPreferencesScreen> {
  bool _autoTranslate = true;
  bool _postCaptions = true;
  bool _comments = true;
  bool _messages = false;
  bool _showOriginal = true;
  String _preferredLanguage = 'English';
  bool _saving = false;
  String? _settingsError;
  final List<String> _neverTranslate = ['Nepali', 'Japanese', 'Korean'];

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    try {
      final values =
          await SettingsPreferenceStore.read('translation_preferences');
      final unified = await ref.read(settingsRepositoryProvider).loadSettings();
      if (!mounted) return;
      setState(() {
        _autoTranslate =
            values['autoTranslate'] as bool? ?? unified.autoTranslate;
        _preferredLanguage = values['preferredLanguage'] as String? ??
            (_LanguageRegionScreenState._languageCodes[unified.translateTo] ??
                'English');
        _postCaptions = values['postCaptions'] as bool? ?? _postCaptions;
        _comments = values['comments'] as bool? ?? _comments;
        _messages = values['messages'] as bool? ?? _messages;
        _showOriginal = values['showOriginal'] as bool? ?? _showOriginal;
        final languages = values['neverTranslate'];
        if (languages is List) {
          _neverTranslate
            ..clear()
            ..addAll(languages.map((e) => e.toString()));
        }
      });
    } catch (error) {
      if (mounted) setState(() => _settingsError = error.toString());
    }
  }

  Future<void> _saveSettings() async {
    setState(() => _saving = true);
    try {
      await SettingsPreferenceStore.write('translation_preferences', {
        'autoTranslate': _autoTranslate,
        'preferredLanguage': _preferredLanguage,
        'postCaptions': _postCaptions,
        'comments': _comments,
        'messages': _messages,
        'showOriginal': _showOriginal,
        'neverTranslate': _neverTranslate,
      });
      // Mirror into the unified settings document used across the app.
      await ref.read(settingsControllerProvider.notifier).update({
        'autoTranslate': _autoTranslate,
        'translateTo':
            _LanguageRegionScreenState._languageCodesByName[_preferredLanguage] ??
                'en',
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Translation preferences saved')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save translation settings: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Pk.page(context: context, title: 'Translation', children: [
      if (_settingsError != null)
        InfoNote(
          text: 'Saved preferences could not be loaded: $_settingsError',
          icon: Icons.cloud_off_outlined,
        ),
      Text(
        'Choose how posts are translated for you.',
        style: TextStyle(color: context.palette.textSecondary, fontSize: 13, height: 1.5),
      ),
      const SectionLabel('General'),
      ToggleRow(
        icon: Icons.translate_rounded,
        title: 'Auto Translate Posts',
        subtitle: 'Translate posts automatically into your preferred language.',
        value: _autoTranslate,
        onChanged: (v) => setState(() => _autoTranslate = v),
      ),
      const SizedBox(height: 8),
      ToggleRow(
        icon: Icons.subtitles_outlined,
        title: 'Show Original Text',
        subtitle: 'Always keep the original text next to the translation.',
        value: _showOriginal,
        onChanged: (v) => setState(() => _showOriginal = v),
      ),
      const SectionLabel('Preferred Language'),
      PkCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ValueRow(
              icon: Icons.language_rounded,
              label: 'Preferred Language',
              value: _preferredLanguage,
              onTap: () => _pickLanguage(),
            ),
          ],
        ),
      ),
      const SectionLabel('Per Surface'),
      ToggleRow(
        icon: Icons.article_outlined,
        title: 'Post Captions',
        subtitle: 'Translate captions under posts.',
        value: _postCaptions,
        onChanged: (v) => setState(() => _postCaptions = v),
      ),
      const SizedBox(height: 8),
      ToggleRow(
        icon: Icons.chat_bubble_outline_rounded,
        title: 'Comments',
        subtitle: 'Translate comments.',
        value: _comments,
        onChanged: (v) => setState(() => _comments = v),
      ),
      const SizedBox(height: 8),
      ToggleRow(
        icon: Icons.mail_outline_rounded,
        title: 'Messages',
        subtitle: 'Translate direct messages.',
        value: _messages,
        onChanged: (v) => setState(() => _messages = v),
      ),
      const SectionLabel('Never Translate'),
      PkCard(
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _neverTranslate
              .map((language) => Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: context.palette.brand.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(language,
                        style: const TextStyle(
                            color: Pk.violet,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600)),
                  ))
              .toList(),
        ),
      ),
      const SizedBox(height: 16),
      PrimaryButton(
        label: _saving ? 'Saving…' : 'Save Preferences',
        icon: Icons.check_rounded,
        onPressed: _saving ? null : _saveSettings,
      ),
    ]);
  }

  void _pickLanguage() {
    final options = _LanguageRegionScreenState._languageCodes.values.toList();
    showModalBottomSheet(
      context: context,
      backgroundColor: context.palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
              child: Text('Preferred language',
                  style: TextStyle(
                      color: context.palette.textPrimary, fontSize: 16, fontWeight: FontWeight.w800)),
            ),
            for (final option in options)
              ListTile(
                dense: true,
                title: Text(option,
                    style: TextStyle(color: context.palette.textPrimary, fontSize: 13.5)),
                trailing: option == _preferredLanguage
                    ? const Icon(Icons.check_circle_rounded,
                        color: Pk.violet, size: 19)
                    : null,
                onTap: () {
                  setState(() => _preferredLanguage = option);
                  Navigator.of(ctx).pop();
                },
              ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}
