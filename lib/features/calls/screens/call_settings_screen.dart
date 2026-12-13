import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/calls/repositories/call_settings_repository.dart';

class CallSettingsScreen extends ConsumerStatefulWidget {
  const CallSettingsScreen({super.key});

  @override
  ConsumerState<CallSettingsScreen> createState() => _CallSettingsScreenState();
}

class _CallSettingsScreenState extends ConsumerState<CallSettingsScreen> {
  static const _labels = <String, Map<String, String>>{
    'defaultSpeaker': {
      'automatic': 'Automatic',
      'earpiece': 'Earpiece',
      'speaker': 'Speaker',
    },
    'speakerOutput': {
      'automatic': 'System default',
      'earpiece': 'Earpiece',
      'speaker': 'Loudspeaker',
    },
    'cameraSelection': {'front': 'Front camera', 'back': 'Back camera'},
    'videoQuality': {
      'low': 'Low · 360p',
      'standard': 'Standard · 480p',
      'high': 'High · 720p',
    },
    'backgroundEffect': {
      'none': 'None',
      'softBlur': 'Soft blur',
      'grayscale': 'Grayscale',
    },
    'groupGridCamera': {'fit': 'Fit to frame', 'fill': 'Fill frame'},
    'whoCanCallMe': {
      'everyone': 'Everyone',
      'followers': 'My followers',
      'following': 'People I follow',
      'mutuals': 'Mutual followers',
      'nobody': 'Nobody',
    },
    'callHistoryPrivacy': {
      'private': 'Only me',
      'followers': 'My followers',
      'everyone': 'Everyone',
    },
  };

  Map<String, bool> _booleans = Map.of(CallSettingsRepository.defaults);
  Map<String, String> _options = Map.of(CallSettingsRepository.optionDefaults);
  Map<String, String> _privacy = Map.of(CallSettingsRepository.privacyDefaults);
  bool _loadingPreferences = true;

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    try {
      final repository = ref.read(callSettingsRepositoryProvider);
      final values = await Future.wait<Object>([
        repository.load(),
        repository.loadOptions(),
        repository.loadPrivacy(),
      ]);
      if (!mounted) return;
      setState(() {
        _booleans = Map<String, bool>.from(values[0] as Map<String, bool>);
        _options = Map<String, String>.from(values[1] as Map<String, String>);
        _privacy = Map<String, String>.from(values[2] as Map<String, String>);
        _loadingPreferences = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingPreferences = false);
    }
  }

  Future<void> _updateBoolean(String key, bool value) async {
    final oldValue = _booleans[key] ?? false;
    setState(() => _booleans[key] = value);
    try {
      await ref.read(callSettingsRepositoryProvider).setBool(key, value);
    } catch (_) {
      if (!mounted) return;
      setState(() => _booleans[key] = oldValue);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save this call preference.')),
      );
    }
  }

  Future<void> _chooseValue({
    required String key,
    required bool isPrivacy,
  }) async {
    final choices = _labels[key];
    if (choices == null) return;
    final values = isPrivacy ? _privacy : _options;
    final selected = values[key] ?? choices.keys.first;
    final value = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: context.palette.card,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
          child: RadioGroup<String>(
            groupValue: selected,
            onChanged: (next) {
              if (next != null) Navigator.of(sheetContext).pop(next);
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    key == 'whoCanCallMe'
                        ? 'Who can call me'
                        : key == 'callHistoryPrivacy'
                        ? 'Call history privacy'
                        : choices[selected] ?? key,
                    style: TextStyle(
                      color: context.palette.textPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                for (final entry in choices.entries)
                  RadioListTile<String>(
                    value: entry.key,
                    activeColor: context.palette.brand,
                    title: Text(
                      entry.value,
                      style: TextStyle(color: context.palette.textPrimary),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    if (value == null || value == selected || !mounted) return;

    setState(() => values[key] = value);
    try {
      final repository = ref.read(callSettingsRepositoryProvider);
      if (isPrivacy) {
        await repository.setPrivacy(key, value);
      } else {
        await repository.setOption(key, value);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => values[key] = selected);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save this call setting.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          onPressed: () => context.pop(),
          icon: Icon(Icons.arrow_back_rounded, color: palette.textPrimary),
        ),
        title: AppBarTitleWithLogo(child: Text(
          'Call Settings',
          style: TextStyle(
            color: palette.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        )),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
        children: [
          if (_loadingPreferences) const LinearProgressIndicator(),
          _group('AUDIO SETTINGS', [
            _valueTile(
              Icons.headphones_outlined,
              'Default Speaker',
              'defaultSpeaker',
            ),
            _valueTile(
              Icons.volume_up_outlined,
              'Speaker Output',
              'speakerOutput',
            ),
            _switchTile(
              Icons.graphic_eq_rounded,
              'Noise Cancellation',
              'Reduce background noise during calls',
              'noiseCancellation',
            ),
            _switchTile(
              Icons.hearing_rounded,
              'Echo Cancellation',
              'Prevent echo during conversations',
              'echoCancellation',
            ),
          ]),
          _group('VIDEO SETTINGS', [
            _valueTile(
              Icons.cameraswitch_outlined,
              'Camera Selection',
              'cameraSelection',
            ),
            _valueTile(
              Icons.high_quality_outlined,
              'Video Quality',
              'videoQuality',
            ),
            _valueTile(
              Icons.blur_on_outlined,
              'Background Effects',
              'backgroundEffect',
            ),
            _valueTile(
              Icons.crop_rounded,
              'Group Grid Camera',
              'groupGridCamera',
            ),
          ]),
          _group('CALL BEHAVIOR', [
            _switchTile(
              Icons.notifications_active_outlined,
              'Incoming Call Notifications',
              'Play the incoming call alert',
              'incomingNotifications',
            ),
            _switchTile(
              Icons.groups_outlined,
              'Allow Group Calls',
              'Allow group members to include you in calls',
              'allowGroupCalls',
            ),
            _switchTile(
              Icons.call_rounded,
              'Auto Answer',
              'Automatically accept calls while the app is open',
              'autoAnswer',
            ),
          ]),
          _group('PRIVACY', [
            _valueTile(
              Icons.lock_outline_rounded,
              'Who Can Call Me',
              'whoCanCallMe',
              isPrivacy: true,
            ),
            ListTile(
              leading: Icon(
                Icons.block_outlined,
                color: context.palette.textMuted,
                size: 21,
              ),
              title: Text(
                'Blocked Callers',
                style: TextStyle(
                  color: context.palette.textPrimary,
                  fontSize: 13.5,
                ),
              ),
              subtitle: Text(
                'Review or unblock callers',
                style: TextStyle(
                  color: context.palette.textMuted,
                  fontSize: 11,
                ),
              ),
              trailing: Icon(
                Icons.chevron_right_rounded,
                color: context.palette.textMuted,
                size: 18,
              ),
              onTap: () => context.push('/calls/settings/blocked'),
            ),
            ListTile(
              leading: Icon(
                Icons.verified_user_outlined,
                color: context.palette.textMuted,
                size: 21,
              ),
              title: Text(
                'Call Permissions',
                style: TextStyle(
                  color: context.palette.textPrimary,
                  fontSize: 13.5,
                ),
              ),
              subtitle: Text(
                'Manage camera, microphone and call access',
                style: TextStyle(
                  color: context.palette.textMuted,
                  fontSize: 11,
                ),
              ),
              trailing: Icon(
                Icons.chevron_right_rounded,
                color: context.palette.textMuted,
                size: 18,
              ),
              onTap: () => context.push('/calls/permissions'),
            ),
            _valueTile(
              Icons.history_rounded,
              'Call History Privacy',
              'callHistoryPrivacy',
              isPrivacy: true,
            ),
          ]),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: context.palette.card,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(Icons.shield_outlined, color: context.palette.brand, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Preferences save to your account. Background effects change your local preview; actual device options depend on platform support.',
                    style: TextStyle(
                      color: context.palette.textMuted,
                      fontSize: 11.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _group(String title, List<Widget> children) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
        child: Text(
          title,
          style: TextStyle(
            color: context.palette.brand,
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.6,
          ),
        ),
      ),
      Container(
        decoration: BoxDecoration(
          color: context.palette.card,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(children: children),
      ),
    ],
  );

  Widget _valueTile(
    IconData icon,
    String title,
    String key, {
    bool isPrivacy = false,
  }) {
    final currentValue = (isPrivacy ? _privacy : _options)[key] ?? '';
    final label = _labels[key]?[currentValue] ?? currentValue;
    return ListTile(
      leading: Icon(icon, color: context.palette.textMuted, size: 21),
      title: Text(
        title,
        style: TextStyle(color: context.palette.textPrimary, fontSize: 13.5),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(color: context.palette.textMuted, fontSize: 12),
          ),
          const SizedBox(width: 4),
          Icon(
            Icons.chevron_right_rounded,
            color: context.palette.textMuted,
            size: 18,
          ),
        ],
      ),
      onTap: _loadingPreferences
          ? null
          : () => _chooseValue(key: key, isPrivacy: isPrivacy),
    );
  }

  Widget _switchTile(
    IconData icon,
    String title,
    String subtitle,
    String key,
  ) => SwitchListTile(
    secondary: Icon(icon, color: context.palette.textMuted, size: 21),
    title: Text(
      title,
      style: TextStyle(color: context.palette.textPrimary, fontSize: 13.5),
    ),
    subtitle: Text(
      subtitle,
      style: TextStyle(color: context.palette.textMuted, fontSize: 11),
    ),
    value: _booleans[key] ?? false,
    activeThumbColor: context.palette.brand,
    onChanged: _loadingPreferences
        ? null
        : (value) => _updateBoolean(key, value),
  );
}
