import 'package:postgram/core/theme/design_tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/theme/theme_provider.dart';
import 'package:postgram/core/widgets/postgram_ui_kit.dart';
import 'package:postgram/features/settings/providers/settings_providers.dart';
import 'package:postgram/features/settings/repositories/settings_repository.dart';

/// ============================================================================
/// APPEARANCE SUITE
/// ============================================================================
///
/// - [AppearanceThemeScreen] — UIUX "Appearance & Theme" reference, wired to
///   the persisted theme controller so Light / Dark / OLED / System apply.
/// - [AccessibilityScreen]   — UIUX "Accessibility" reference.
/// ============================================================================

class AppearanceThemeScreen extends ConsumerStatefulWidget {
  const AppearanceThemeScreen({super.key});

  @override
  ConsumerState<AppearanceThemeScreen> createState() =>
      _AppearanceThemeScreenState();
}

class _AppearanceThemeScreenState extends ConsumerState<AppearanceThemeScreen> {
  String _density = 'Comfortable';
  String _chatBackground = 'Default';
  double _fontSize = 1;
  bool _mediaPreviews = true;
  bool _haptics = true;
  bool _autoBrightness = false;
  bool _saving = false;
  String? _settingsError;

  static const _accentColors = [
    Color(0xFF7C3AED),
    Color(0xFF3B82F6),
    Color(0xFF22C55E),
    Color(0xFFF59E0B),
    Color(0xFFEF4444),
    Color(0xFFEC4899),
  ];
  Color _accent = const Color(0xFF7C3AED);

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    try {
      final settings =
          await ref.read(settingsRepositoryProvider).loadSettings();
      final extras =
          await ref.read(settingsRepositoryProvider).loadRawSettings();
      if (!mounted) return;
      setState(() {
        _fontSize = settings.textScale;
        _accent = _parseHex(settings.accentColor);
        _density = (extras['density'] as String?) ?? _density;
        _chatBackground =
            (extras['chatBackground'] as String?) ?? _chatBackground;
        _mediaPreviews = (extras['mediaPreviews'] as bool?) ?? _mediaPreviews;
        _haptics = (extras['haptics'] as bool?) ?? _haptics;
        _autoBrightness =
            (extras['autoBrightness'] as bool?) ?? _autoBrightness;
      });
    } catch (error) {
      if (mounted) setState(() => _settingsError = error.toString());
    }
  }

  static Color _parseHex(String hex) {
    final normalized = hex.startsWith('#') ? hex.substring(1) : hex;
    final value = int.tryParse(normalized, radix: 16);
    if (value == null) return const Color(0xFF7C3AED);
    return Color(normalized.length == 6 ? 0xFF000000 | value : value);
  }

  Future<void> _saveSettings() async {
    setState(() => _saving = true);
    try {
      await ref.read(settingsControllerProvider.notifier).update({
        'textScale': _fontSize,
        'accentColor': _accent.toARGB32().toRadixString(16).padLeft(8, '0'),
        'density': _density,
        'chatBackground': _chatBackground,
        'mediaPreviews': _mediaPreviews,
        'haptics': _haptics,
        'autoBrightness': _autoBrightness,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Appearance preferences saved')),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save appearance: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Persists the accent colour immediately so the whole app updates.
  Future<void> _applyAccent(Color color) async {
    setState(() => _accent = color);
    await ref.read(settingsControllerProvider.notifier).setAccentColor(color);
  }

  Future<void> _applyTheme(AppearanceSetting setting) async {
    await ref.read(settingsControllerProvider.notifier).setTheme(setting);
  }

  @override
  Widget build(BuildContext context) {
    final setting = ref.watch(themeControllerProvider);
    final activeAccent = ref.watch(accentColorProvider);

    return Pk.page(context: context, title: 'Appearance & Theme', actions: [
      TextButton(
        onPressed: _saving ? null : _saveSettings,
        child: Text(_saving ? 'Saving…' : 'Save',
            style: TextStyle(
                color: activeAccent, fontWeight: FontWeight.w700)),
      ),
    ], children: [
      if (_settingsError != null)
        InfoNote(
          text: 'Saved preferences could not be loaded: $_settingsError',
          icon: Icons.cloud_off_outlined,
        ),
      const InfoNote(
        text:
            'Theme changes apply immediately and sync to your account. Other appearance preferences are saved with this account.',
        icon: Icons.info_outline_rounded,
      ),
      Text(
        'Personalize your Postgram experience.',
        style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 13),
      ),
      const SectionLabel('Theme'),
      ..._themeCards(context, setting, activeAccent),
      const SectionLabel('Accent Color'),
      PkCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Choose the main color for buttons, links and highlights.',
                style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 11.5)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: _accentColors
                  .map((c) => GestureDetector(
                        onTap: () => _applyAccent(c),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: c,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: activeAccent.toARGB32() == c.toARGB32()
                                  ? Theme.of(context).colorScheme.onSurface
                                  : Colors.transparent,
                              width: 3,
                            ),
                          ),
                          child: activeAccent.toARGB32() == c.toARGB32()
                              ? Icon(Icons.check_rounded,
                                  color: context.palette.onBrand, size: 20)
                              : null,
                        ),
                      ))
                  .toList(),
            ),
          ],
        ),
      ),
      const SectionLabel('Interface Density'),
      PkCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Control how much space the app uses.',
                style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 11.5)),
            const SizedBox(height: 12),
            ChoiceChips(
              options: const ['Compact', 'Comfortable'],
              selected: _density,
              onSelected: (v) => setState(() => _density = v),
            ),
            const SizedBox(height: 8),
            Text(
              _density == 'Compact'
                  ? 'More content, less space.'
                  : 'More space, easier reading.',
              style: TextStyle(
                  color: Theme.of(context)
                      .colorScheme
                      .onSurfaceVariant
                      .withValues(alpha: 0.72),
                  fontSize: 11),
            ),
          ],
        ),
      ),
      const SectionLabel('Chat Background'),
      PkCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Choose a background for your messages.',
                style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 11.5)),
            const SizedBox(height: 12),
            ChoiceChips(
              options: const ['Default', 'Ocean', 'Aurora', 'Forest'],
              selected: _chatBackground,
              onSelected: (v) => setState(() => _chatBackground = v),
            ),
            const SizedBox(height: 8),
            Text(
              switch (_chatBackground) {
                'Ocean' => 'Cool blue waves for a calm feel.',
                'Aurora' => 'Soft gradient glow.',
                'Forest' => 'Deep greens for focus.',
                _ => 'Balanced — perfect balance.',
              },
              style: TextStyle(
                  color: Theme.of(context)
                      .colorScheme
                      .onSurfaceVariant
                      .withValues(alpha: 0.72),
                  fontSize: 11),
            ),
          ],
        ),
      ),
      const SectionLabel('Font Size'),
      PkCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Adjust text size across the app.',
                style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 11.5)),
            Slider(
              value: _fontSize,
              min: 0.8,
              max: 1.3,
              divisions: 5,
              activeColor: Pk.violet,
              label: '${(_fontSize * 100).round()}%',
              onChanged: (v) => setState(() => _fontSize = v),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('80%',
                    style: TextStyle(
                        color: Theme.of(context)
                            .colorScheme
                            .onSurfaceVariant
                            .withValues(alpha: 0.72),
                        fontSize: 10)),
                Text('100%',
                    style: TextStyle(
                        color: Theme.of(context)
                            .colorScheme
                            .onSurfaceVariant
                            .withValues(alpha: 0.72),
                        fontSize: 10)),
                Text('130%',
                    style: TextStyle(
                        color: Theme.of(context)
                            .colorScheme
                            .onSurfaceVariant
                            .withValues(alpha: 0.72),
                        fontSize: 10)),
              ],
            ),
          ],
        ),
      ),
      const SectionLabel('Preferences'),
      ToggleRow(
        icon: Icons.play_circle_rounded,
        title: 'Show Media Previews',
        subtitle: 'Auto-play videos and show image previews.',
        value: _mediaPreviews,
        onChanged: (v) => setState(() => _mediaPreviews = v),
      ),
      const SizedBox(height: 8),
      ToggleRow(
        icon: Icons.vibration_rounded,
        title: 'Haptic Feedback',
        subtitle: 'Vibrate for interactions.',
        value: _haptics,
        onChanged: (v) => setState(() => _haptics = v),
      ),
      const SizedBox(height: 8),
      ToggleRow(
        icon: Icons.brightness_auto_rounded,
        title: 'Auto-Brightness',
        subtitle: 'Adjust screen brightness to your environment.',
        value: _autoBrightness,
        onChanged: (v) => setState(() => _autoBrightness = v),
      ),
      const SectionLabel('Live Preview'),
      PkCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('See how your appearance settings affect the app.',
                style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 11.5)),
            const SizedBox(height: 12),
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: const BoxDecoration(
                    gradient: Pk.brandGradient,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                      child: Text('S',
                          style: TextStyle(
                              color: context.palette.onBrand,
                              fontWeight: FontWeight.w800))),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text('sophia_lee',
                              style: TextStyle(
                                  color:
                                      Theme.of(context).colorScheme.onSurface,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700)),
                          const SizedBox(width: 4),
                          const VerifiedSeal(size: 13),
                        ],
                      ),
                      Text(
                        'Better accessibility creates a more connected world.',
                        style: TextStyle(
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                            fontSize: 12 * _fontSize,
                            height: 1.4),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(children: [
              Icon(Icons.favorite_rounded, color: Pk.violet, size: 17),
              const SizedBox(width: 4),
              Text('842',
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 11)),
              const SizedBox(width: 14),
              Icon(Icons.chat_bubble_rounded, color: Pk.violet, size: 16),
              const SizedBox(width: 4),
              Text('56',
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 11)),
              const SizedBox(width: 14),
              Icon(Icons.share_rounded, color: Pk.violet, size: 16),
              const SizedBox(width: 4),
              Text('24',
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 11)),
            ]),
          ],
        ),
      ),
    ]);
  }

  List<Widget> _themeCards(
      BuildContext context, AppearanceSetting current, Color accent) {
    const options = [
      (
        AppearanceSetting.light,
        Icons.light_mode_rounded,
        'Light',
        'Clean, bright and fresh'
      ),
      (
        AppearanceSetting.dark,
        Icons.dark_mode_rounded,
        'Dark',
        'Easy on your eyes'
      ),
      (
        AppearanceSetting.oled,
        Icons.brightness_2_rounded,
        'True Black (OLED)',
        'Black pixels for OLED displays'
      ),
      (
        AppearanceSetting.system,
        Icons.settings_suggest_rounded,
        'System Default',
        'Follows your device'
      ),
    ];
    final primaryColor = Theme.of(context).colorScheme.primary;
    return options
        .map((o) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: PkCard(
                onTap: () => _applyTheme(o.$1),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(o.$2, color: primaryColor, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(o.$3,
                              style: TextStyle(
                                  color:
                                      Theme.of(context).colorScheme.onSurface,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700)),
                          Text(o.$4,
                              style: TextStyle(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                  fontSize: 11.5)),
                        ],
                      ),
                    ),
                    Icon(
                      current == o.$1
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_off_rounded,
                      color: current == o.$1
                          ? primaryColor
                          : Theme.of(context)
                              .colorScheme
                              .onSurfaceVariant
                              .withValues(alpha: 0.72),
                      size: 21,
                    ),
                  ],
                ),
              ),
            ))
        .toList();
  }
}

/// Accessibility — text size, bold text, contrast, motion, captions, screen
/// reader, animation prefs, touch target size + live preview.
class AccessibilityScreen extends ConsumerStatefulWidget {
  const AccessibilityScreen({super.key});

  @override
  ConsumerState<AccessibilityScreen> createState() =>
      _AccessibilityScreenState();
}

class _AccessibilityScreenState extends ConsumerState<AccessibilityScreen> {
  bool _boldText = false;
  bool _highContrast = false;
  bool _reducedMotion = true;
  bool _captions = true;
  bool _screenReader = false;
  String _textSize = 'Medium';
  String _animation = 'Reduced';
  String _touchSize = 'Medium';
  bool _saving = false;
  String? _settingsError;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    try {
      final settings =
          await ref.read(settingsRepositoryProvider).loadSettings();
      final extras =
          await ref.read(settingsRepositoryProvider).loadRawSettings();
      if (!mounted) return;
      setState(() {
        _boldText = settings.boldText;
        _highContrast = settings.highContrast;
        _reducedMotion = settings.reduceMotion;
        _captions = settings.captionsAlwaysOn;
        _screenReader = settings.screenReaderHints;
        _textSize = switch (settings.textScale) {
          < 0.95 => 'Small',
          >= 1.15 => 'Large',
          _ => 'Medium',
        };
        _animation = (extras['animation'] as String?) ?? _animation;
        _touchSize = (extras['touchSize'] as String?) ?? _touchSize;
      });
    } catch (error) {
      if (mounted) setState(() => _settingsError = error.toString());
    }
  }

  Future<void> _saveSettings() async {
    setState(() => _saving = true);
    try {
      await ref.read(settingsControllerProvider.notifier).update({
        'boldText': _boldText,
        'highContrast': _highContrast,
        'reduceMotion': _reducedMotion,
        'captionsAlwaysOn': _captions,
        'screenReaderHints': _screenReader,
        'textScale': switch (_textSize) {
          'Small' => 0.9,
          'Large' => 1.2,
          _ => 1.0,
        },
        'animation': _animation,
        'touchSize': _touchSize,
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Accessibility preferences saved')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Could not save accessibility settings: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Persists accessibility changes immediately so they apply app-wide.
  Future<void> _persistAccessibility() async {
    try {
      await ref.read(settingsControllerProvider.notifier).update({
        'boldText': _boldText,
        'highContrast': _highContrast,
        'reduceMotion': _reducedMotion,
        'captionsAlwaysOn': _captions,
        'screenReaderHints': _screenReader,
        'textScale': switch (_textSize) {
          'Small' => 0.9,
          'Large' => 1.2,
          _ => 1.0,
        },
        'animation': _animation,
        'touchSize': _touchSize,
      });
    } catch (error) {
      if (mounted) setState(() => _settingsError = error.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Pk.page(context: context, title: 'Accessibility', children: [
      if (_settingsError != null)
        InfoNote(
          text: 'Saved preferences could not be loaded: $_settingsError',
          icon: Icons.cloud_off_outlined,
        ),
      const InfoNote(
        text:
            'Accessibility choices are saved to your account and apply across the app: text size and bold text change the live layout, high contrast and reduced motion are passed to the platform, captions and screen-reader hints are stored for media playback.',
        icon: Icons.info_outline_rounded,
      ),
      Text(
        'A more inclusive Postgram for everyone.',
        style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 13),
      ),
      const SectionLabel('Text'),
      PkCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Text Size — make text easier to read.',
                style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 11.5)),
            const SizedBox(height: 12),
            ChoiceChips(
              options: const ['Small', 'Medium', 'Large'],
              selected: _textSize,
              onSelected: (v) {
                setState(() => _textSize = v);
                _persistAccessibility();
              },
            ),
          ],
        ),
      ),
      const SizedBox(height: 8),
      ToggleRow(
        icon: Icons.format_bold_rounded,
        title: 'Bold Text',
        subtitle: 'Increase text weight for better visibility.',
        value: _boldText,
        onChanged: (v) {
          setState(() => _boldText = v);
          _persistAccessibility();
        },
      ),
      const SizedBox(height: 8),
      ToggleRow(
        icon: Icons.contrast_rounded,
        title: 'High Contrast',
        subtitle: 'Enhance color contrast for better clarity.',
        value: _highContrast,
        onChanged: (v) {
          setState(() => _highContrast = v);
          _persistAccessibility();
        },
      ),
      const SectionLabel('Motion & Media'),
      ToggleRow(
        icon: Icons.motion_photos_off_rounded,
        title: 'Reduced Motion',
        subtitle: 'Minimize animations and movement.',
        value: _reducedMotion,
        onChanged: (v) {
          setState(() => _reducedMotion = v);
          _persistAccessibility();
        },
      ),
      const SizedBox(height: 8),
      ToggleRow(
        icon: Icons.closed_caption_rounded,
        title: 'Captions',
        subtitle: 'Show captions for videos and audio.',
        value: _captions,
        onChanged: (v) {
          setState(() => _captions = v);
          _persistAccessibility();
        },
      ),
      const SizedBox(height: 8),
      ToggleRow(
        icon: Icons.record_voice_over_rounded,
        title: 'Screen Reader Support',
        subtitle: 'Optimize for screen reader compatibility.',
        value: _screenReader,
        onChanged: (v) {
          setState(() => _screenReader = v);
          _persistAccessibility();
        },
      ),
      const SectionLabel('Animation Preferences'),
      PkCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Control app animations and transitions.',
                style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 11.5)),
            const SizedBox(height: 12),
            ChoiceChips(
              options: const ['Full', 'Reduced', 'Minimal'],
              selected: _animation,
              onSelected: (v) {
                setState(() => _animation = v);
                _persistAccessibility();
              },
            ),
          ],
        ),
      ),
      const SectionLabel('Touch Target Size'),
      PkCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Make buttons and interactive elements larger.',
                style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 11.5)),
            const SizedBox(height: 12),
            ChoiceChips(
              options: const ['Small', 'Medium', 'Large'],
              selected: _touchSize,
              onSelected: (v) {
                setState(() => _touchSize = v);
                _persistAccessibility();
              },
            ),
          ],
        ),
      ),
      const SectionLabel('Live Preview'),
      PkCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('See how your accessibility settings affect the app.',
                style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 11.5)),
            const SizedBox(height: 12),
            Row(
              children: [
                CircleAvatar(
                  radius: 19,
                  backgroundColor:
                      Theme.of(context).colorScheme.primaryContainer,
                  child: const Text('S',
                      style: TextStyle(
                          color: Pk.violet, fontWeight: FontWeight.w800)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'sophia_lee — Better accessibility creates a more connected world.',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: _textSize == 'Large'
                          ? 15
                          : _textSize == 'Small'
                              ? 11
                              : 13,
                      fontWeight: _boldText ? FontWeight.w800 : FontWeight.w500,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(children: [
              Icon(Icons.favorite_rounded, color: Pk.violet, size: 17),
              const SizedBox(width: 4),
              Text('842',
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 11)),
              const SizedBox(width: 14),
              Icon(Icons.chat_bubble_rounded, color: Pk.violet, size: 16),
              const SizedBox(width: 4),
              Text('56',
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 11)),
            ]),
          ],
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
}
