import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/widgets/postgram_ui_kit.dart';
import 'package:postgram/features/settings/providers/settings_providers.dart';
import 'package:postgram/core/theme/design_tokens.dart' show PaletteOnBuildContext;


/// PRIVACY SUITE
/// ============================================================================
///
/// - [PrivacySettingsScreen]    — account visibility, who can message, mention
///   and tag you.
/// - [ContentPreferencesScreen] — feed and content preferences.
/// - [BlockedWordsScreen]      — the blocked word list.
///
/// Every choice is stored under `users/{uid}/preferences/…` and mirrored into
/// the unified settings document so the rest of the app can read it.
/// ============================================================================

class PrivacySettingsScreen extends ConsumerStatefulWidget {
  const PrivacySettingsScreen({super.key});

  @override
  ConsumerState<PrivacySettingsScreen> createState() =>
      _PrivacySettingsScreenState();
}

class _PrivacySettingsScreenState extends ConsumerState<PrivacySettingsScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  bool _privateAccount = false;
  bool _followApproval = true;
  bool _onlineStatus = true;
  bool _activityVisibility = true;
  bool _contentSharing = true;

  String _messagePermissions = 'Everyone';
  String _mentionPermissions = 'Everyone';
  String _taggingPermissions = 'Everyone';
  String _storyPrivacy = 'Everyone';
  bool _loading = true;
  bool _saving = false;
  bool _hasChanges = false;
  String? _loadError;
  String? _saveError;

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      setState(() {
        _loading = false;
        _loadError = 'Sign in to manage your privacy preferences.';
      });
      return;
    }
    try {
      final snapshot = await _firestore
          .collection('users')
          .doc(uid)
          .collection('preferences')
          .doc('privacy_preferences')
          .get();
      if (!mounted) return;
      final data = snapshot.data() ?? <String, dynamic>{};
      setState(() {
        _privateAccount = data['privateAccount'] as bool? ?? _privateAccount;
        _followApproval = data['followApproval'] as bool? ?? _followApproval;
        _onlineStatus = data['onlineStatus'] as bool? ?? _onlineStatus;
        _activityVisibility =
            data['activityVisibility'] as bool? ?? _activityVisibility;
        _contentSharing = data['contentSharing'] as bool? ?? _contentSharing;
        _messagePermissions =
            data['messagePermissions']?.toString() ?? _messagePermissions;
        _mentionPermissions =
            data['mentionPermissions']?.toString() ?? _mentionPermissions;
        _taggingPermissions =
            data['taggingPermissions']?.toString() ?? _taggingPermissions;
        _storyPrivacy = data['storyPrivacy']?.toString() ?? _storyPrivacy;
        _loading = false;
        _loadError = null;
        _hasChanges = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = 'Could not load privacy preferences.';
      });
    }
  }

  Future<void> _savePreferences() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null || uid.isEmpty || _saving || !_hasChanges) return;
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      await _firestore
          .collection('users')
          .doc(uid)
          .collection('preferences')
          .doc('privacy_preferences')
          .set({
        'privateAccount': _privateAccount,
        'followApproval': _followApproval,
        'onlineStatus': _onlineStatus,
        'activityVisibility': _activityVisibility,
        'contentSharing': _contentSharing,
        'messagePermissions': _messagePermissions,
        'mentionPermissions': _mentionPermissions,
        'taggingPermissions': _taggingPermissions,
        'storyPrivacy': _storyPrivacy,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      // Mirror the values the rest of the app reads.
      await ref.read(settingsControllerProvider.notifier).update({
        'activityStatus': _activityVisibility ? 'everyone' : 'nobody',
        'mentions': _mentionPermissions.toLowerCase(),
        'messages': _messagePermissions.toLowerCase(),
        'allowTagging': _taggingPermissions != 'Nobody',
        'storyDefaultAudience': _storyPrivacy == 'Close friends'
            ? 'closeFriends'
            : _storyPrivacy == 'Followers'
                ? 'followers'
                : 'everyone',
      });
      if (!mounted) return;
      setState(() => _hasChanges = false);
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Privacy preferences saved.')));
    } catch (_) {
      if (!mounted) return;
      setState(() => _saveError = 'Could not save your privacy preferences.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _changeBool(void Function(bool) update, bool value) {
    setState(() {
      update(value);
      _hasChanges = true;
    });
  }

  void _changePermission(void Function(String) update, String value) {
    setState(() {
      update(value);
      _hasChanges = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Pk.page(
        context: context,
        title: 'Privacy',
        children: [
          const SizedBox(
              height: 180, child: Center(child: CircularProgressIndicator())),
        ],
      );
    }
    if (_loadError != null) {
      return Pk.page(context: context, title: 'Privacy', children: [
        InfoNote(text: _loadError!, icon: Icons.cloud_off_outlined),
        const SizedBox(height: 12),
        PrimaryButton(
          label: 'Try Again',
          icon: Icons.refresh_rounded,
          onPressed: () {
            setState(() {
              _loading = true;
              _loadError = null;
            });
            _loadPreferences();
          },
        ),
      ]);
    }
    return Pk.page(context: context, title: 'Privacy', children: [
      Text(
        'Control who can see your content, interact with you and how your information is used.',
        style: TextStyle(color: context.palette.textSecondary, fontSize: 13, height: 1.5),
      ),
      const SizedBox(height: 14),
      const SectionLabel('Account Visibility'),
      ToggleRow(
        icon: Icons.lock_rounded,
        title: 'Private Account',
        subtitle: 'Only approved followers can see your posts and profile.',
        value: _privateAccount,
        onChanged: (v) => _changeBool((next) => _privateAccount = next, v),
      ),
      const SizedBox(height: 8),
      ToggleRow(
        icon: Icons.person_add_alt_rounded,
        title: 'Follow Approval',
        subtitle: 'Manually approve new followers.',
        value: _followApproval,
        onChanged: (v) => _changeBool((next) => _followApproval = next, v),
      ),
      const SizedBox(height: 8),
      ToggleRow(
        icon: Icons.circle_outlined,
        title: 'Show Online Status',
        subtitle: 'Let people see when you are active.',
        value: _onlineStatus,
        onChanged: (v) => _changeBool((next) => _onlineStatus = next, v),
      ),
      const SizedBox(height: 8),
      ToggleRow(
        icon: Icons.history_rounded,
        title: 'Activity Status',
        subtitle: 'Show likes, comments and posts on your profile.',
        value: _activityVisibility,
        onChanged: (v) =>
            _changeBool((next) => _activityVisibility = next, v),
      ),
      const SizedBox(height: 8),
      ToggleRow(
        icon: Icons.share_outlined,
        title: 'Content Sharing',
        subtitle: 'Allow others to share your public posts.',
        value: _contentSharing,
        onChanged: (v) => _changeBool((next) => _contentSharing = next, v),
      ),
      const SectionLabel('Interactions'),
      ValueRow(
        icon: Icons.mail_outline_rounded,
        label: 'Message Permissions',
        value: _messagePermissions,
        onTap: () => _permissionSheet(
          'Who can send you messages',
          _messagePermissions,
          (v) => _changePermission((next) => _messagePermissions = next, v),
        ),
      ),
      const SizedBox(height: 8),
      ValueRow(
        icon: Icons.alternate_email_rounded,
        label: 'Mention Permissions',
        value: _mentionPermissions,
        onTap: () => _permissionSheet(
          'Who can mention you in posts, stories and comments',
          _mentionPermissions,
          (v) => _changePermission((next) => _mentionPermissions = next, v),
        ),
      ),
      const SizedBox(height: 8),
      ValueRow(
        icon: Icons.sell_outlined,
        label: 'Tagging Permissions',
        value: _taggingPermissions,
        onTap: () => _permissionSheet(
          'Who can tag you in posts and stories',
          _taggingPermissions,
          (v) => _changePermission((next) => _taggingPermissions = next, v),
        ),
      ),
      const SizedBox(height: 8),
      ValueRow(
        icon: Icons.camera_alt_outlined,
        label: 'Story Privacy',
        value: _storyPrivacy,
        onTap: () => _permissionSheet(
          'Who can view your stories',
          _storyPrivacy,
          (v) => _changePermission((next) => _storyPrivacy = next, v),
          options: ['Everyone', 'Followers', 'Close friends'],
        ),
      ),
      const SectionLabel('Safety'),
      PkCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            NavRow(
              icon: Icons.block_rounded,
              title: 'Blocked Accounts',
              subtitle: 'People you blocked cannot interact with you.',
              onTap: () => _openRoute('/settings/blocked-accounts'),
            ),
            const SizedBox(height: 8),
            NavRow(
              icon: Icons.spellcheck_rounded,
              title: 'Blocked Words',
              subtitle: 'Hide comments that contain these words.',
              onTap: () => _openRoute('/settings/blocked-words'),
            ),
            const SizedBox(height: 8),
            NavRow(
              icon: Icons.tune_rounded,
              title: 'Content Preferences',
              subtitle: 'Autoplay, sensitive content, and comment visibility.',
              onTap: () => _openRoute('/settings/content-preferences'),
            ),
          ],
        ),
      ),
      if (_saveError != null) ...[
        const SizedBox(height: 12),
        InfoNote(text: _saveError!, icon: Icons.error_outline_rounded),
      ],
      const SizedBox(height: 16),
      PrimaryButton(
        label: _saving ? 'Saving…' : 'Save Preferences',
        icon: Icons.check_rounded,
        onPressed: _saving || !_hasChanges ? null : _savePreferences,
      ),
    ]);
  }

  void _openRoute(String route) {
    context.push(route);
  }

  void _permissionSheet(
    String title,
    String current,
    ValueChanged<String> onChanged, {
    List<String> options = const ['Everyone', 'Followers', 'Nobody'],
  }) {
    showModalBottomSheet(
      context: context,
      backgroundColor: context.palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              child: Text(title,
                  style: TextStyle(
                      color: context.palette.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w800)),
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
                  Navigator.of(sheetContext).pop();
                },
              ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}

/// Content preferences — autoplay, sensitive content and comment display.
class ContentPreferencesScreen extends ConsumerStatefulWidget {
  const ContentPreferencesScreen({super.key});

  @override
  ConsumerState<ContentPreferencesScreen> createState() =>
      _ContentPreferencesScreenState();
}

class _ContentPreferencesScreenState
    extends ConsumerState<ContentPreferencesScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  bool _autoplay = true;
  bool _showSensitive = false;
  bool _hideCommentCounts = false;
  bool _filterComments = true;
  bool _showReplies = true;
  String _language = 'English';
  bool _loading = true;
  bool _saving = false;
  bool _hasChanges = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      setState(() {
        _loading = false;
        _loadError = 'Sign in to manage content preferences.';
      });
      return;
    }
    try {
      final snapshot = await _firestore
          .collection('users')
          .doc(uid)
          .collection('preferences')
          .doc('content_preferences')
          .get();
      if (!mounted) return;
      final data = snapshot.data() ?? <String, dynamic>{};
      setState(() {
        _autoplay = data['autoplay'] as bool? ?? _autoplay;
        _showSensitive = data['showSensitive'] as bool? ?? _showSensitive;
        _hideCommentCounts =
            data['hideCommentCounts'] as bool? ?? _hideCommentCounts;
        _filterComments = data['filterComments'] as bool? ?? _filterComments;
        _showReplies = data['showReplies'] as bool? ?? _showReplies;
        _language = data['language']?.toString() ?? _language;
        _loading = false;
        _hasChanges = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = 'Could not load content preferences.';
      });
    }
  }

  Future<void> _savePreferences() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null || uid.isEmpty || _saving || !_hasChanges) return;
    setState(() => _saving = true);
    try {
      await _firestore
          .collection('users')
          .doc(uid)
          .collection('preferences')
          .doc('content_preferences')
          .set({
        'autoplay': _autoplay,
        'showSensitive': _showSensitive,
        'hideCommentCounts': _hideCommentCounts,
        'filterComments': _filterComments,
        'showReplies': _showReplies,
        'language': _language,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      await ref.read(settingsControllerProvider.notifier).update({
        'autoplayVideos': _autoplay,
        'showSensitiveContent': _showSensitive,
        'hideCommentCount': _hideCommentCounts,
        'filterComments': _filterComments,
      });
      if (!mounted) return;
      setState(() => _hasChanges = false);
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Content preferences saved.')));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save content preferences.')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _change(bool Function(bool) update, bool value) {
    setState(() {
      update(value);
      _hasChanges = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Pk.page(
        context: context,
        title: 'Content Preferences',
        children: [
          const SizedBox(
              height: 180, child: Center(child: CircularProgressIndicator())),
        ],
      );
    }
    if (_loadError != null) {
      return Pk.page(context: context, title: 'Content Preferences', children: [
        InfoNote(text: _loadError!, icon: Icons.cloud_off_outlined),
        const SizedBox(height: 12),
        PrimaryButton(
          label: 'Try Again',
          icon: Icons.refresh_rounded,
          onPressed: () {
            setState(() {
              _loading = true;
              _loadError = null;
            });
            _loadPreferences();
          },
        ),
      ]);
    }
    return Pk.page(context: context, title: 'Content Preferences', children: [
      Text(
        'Tune what you see in your feed and how you interact with posts.',
        style: TextStyle(color: context.palette.textSecondary, fontSize: 13, height: 1.5),
      ),
      const SectionLabel('Media'),
      ToggleRow(
        icon: Icons.play_circle_outline_rounded,
        title: 'Autoplay Videos',
        subtitle: 'Play videos automatically while scrolling.',
        value: _autoplay,
        onChanged: (v) => _change((next) => _autoplay = next, v),
      ),
      const SizedBox(height: 8),
      ToggleRow(
        icon: Icons.warning_amber_rounded,
        title: 'Show Sensitive Content',
        subtitle: 'Display posts flagged as sensitive.',
        value: _showSensitive,
        onChanged: (v) => _change((next) => _showSensitive = next, v),
      ),
      const SectionLabel('Comments'),
      ToggleRow(
        icon: Icons.visibility_off_outlined,
        title: 'Hide Comment Counts',
        subtitle: 'Hide how many comments a post has.',
        value: _hideCommentCounts,
        onChanged: (v) => _change((next) => _hideCommentCounts = next, v),
      ),
      const SizedBox(height: 8),
      ToggleRow(
        icon: Icons.filter_alt_outlined,
        title: 'Filter Comments',
        subtitle: 'Hide comments that contain blocked words.',
        value: _filterComments,
        onChanged: (v) => _change((next) => _filterComments = next, v),
      ),
      const SizedBox(height: 8),
      ToggleRow(
        icon: Icons.reply_rounded,
        title: 'Show Replies',
        subtitle: 'Show reply threads inside posts.',
        value: _showReplies,
        onChanged: (v) => _change((next) => _showReplies = next, v),
      ),
      const SizedBox(height: 16),
      PrimaryButton(
        label: _saving ? 'Saving…' : 'Save Preferences',
        icon: Icons.check_rounded,
        onPressed: _saving || !_hasChanges ? null : _savePreferences,
      ),
    ]);
  }
}

/// Blocked words — persisted in `users/{uid}/preferences/blocked_words`.
class BlockedWordsScreen extends ConsumerStatefulWidget {
  const BlockedWordsScreen({super.key});

  @override
  ConsumerState<BlockedWordsScreen> createState() =>
      _BlockedWordsScreenState();
}

class _BlockedWordsScreenState extends ConsumerState<BlockedWordsScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final TextEditingController _termController = TextEditingController();
  String _filterStrength = 'Moderate';
  String _termType = 'Word';
  final List<(String, String)> _terms = [];
  bool _loading = true;
  bool _saving = false;
  bool _hasChanges = false;
  String? _loadError;
  String? _saveError;

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  @override
  void dispose() {
    _termController.dispose();
    super.dispose();
  }

  Future<void> _loadPreferences() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      setState(() {
        _loading = false;
        _loadError = 'Sign in to manage blocked terms.';
      });
      return;
    }
    try {
      final snapshot = await _firestore
          .collection('users')
          .doc(uid)
          .collection('preferences')
          .doc('blocked_words')
          .get();
      if (!mounted) return;
      final data = snapshot.data() ?? <String, dynamic>{};
      final strength = data['filterStrength']?.toString();
      setState(() {
        if (['Strict', 'Moderate', 'Light', 'Off'].contains(strength)) {
          _filterStrength = strength!;
        }
        _terms
          ..clear()
          ..addAll((data['terms'] as List? ?? [])
              .whereType<Map>()
              .map((term) => (
                    term['type']?.toString() ?? 'Word',
                    term['value']?.toString() ?? '',
                  ))
              .where((term) => term.$2.isNotEmpty));
        _loading = false;
        _loadError = null;
        _hasChanges = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = 'Could not load blocked terms.';
      });
    }
  }

  Future<void> _savePreferences() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null || uid.isEmpty || _saving || !_hasChanges) return;
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      await _firestore
          .collection('users')
          .doc(uid)
          .collection('preferences')
          .doc('blocked_words')
          .set({
        'filterStrength': _filterStrength,
        'terms':
            _terms.map((term) => {'type': term.$1, 'value': term.$2}).toList(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      await ref
          .read(settingsControllerProvider.notifier)
          .saveBlockedWords(_terms.map((term) => term.$2).toList());
      if (!mounted) return;
      setState(() => _hasChanges = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Blocked terms saved.')));
    } catch (_) {
      if (!mounted) return;
      setState(() => _saveError = 'Could not save blocked terms.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _addTerm() {
    final value = _termController.text.trim();
    if (value.isEmpty ||
        _terms.any((term) => term.$2.toLowerCase() == value.toLowerCase())) {
      return;
    }
    setState(() {
      _terms.add((_termType, value));
      _termController.clear();
      _hasChanges = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Pk.page(
        context: context,
        title: 'Blocked Words',
        children: [
          const SizedBox(
              height: 180, child: Center(child: CircularProgressIndicator())),
        ],
      );
    }
    if (_loadError != null) {
      return Pk.page(context: context, title: 'Blocked Words', children: [
        InfoNote(text: _loadError!, icon: Icons.cloud_off_outlined),
        const SizedBox(height: 12),
        PrimaryButton(
          label: 'Try Again',
          icon: Icons.refresh_rounded,
          onPressed: () {
            setState(() {
              _loading = true;
              _loadError = null;
            });
            _loadPreferences();
          },
        ),
      ]);
    }
    return Pk.page(context: context, title: 'Blocked Words', children: [
      Text(
        'Hide comments and posts that contain the words you block.',
        style: TextStyle(color: context.palette.textSecondary, fontSize: 13, height: 1.5),
      ),
      const SectionLabel('Add a word or phrase'),
      PkCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _termController,
              decoration: InputDecoration(
                hintText: 'Enter a word or phrase',
                hintStyle: TextStyle(color: context.palette.textMuted, fontSize: 13),
                border: const OutlineInputBorder(),
                isDense: true,
              ),
              onSubmitted: (_) => _addTerm(),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                for (final type in ['Word', 'Phrase'])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(type),
                      selected: _termType == type,
                      onSelected: (_) => setState(() => _termType = type),
                    ),
                  ),
                const Spacer(),
                PrimaryButton(
                  label: 'Add',
                  onPressed: _addTerm,
                ),
              ],
            ),
          ],
        ),
      ),
      const SectionLabel('Filter strength'),
      PkCard(
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final strength in ['Strict', 'Moderate', 'Light', 'Off'])
              ChoiceChip(
                label: Text(strength),
                selected: _filterStrength == strength,
                onSelected: (_) => setState(() {
                  _filterStrength = strength;
                  _hasChanges = true;
                }),
              ),
          ],
        ),
      ),
      SectionLabel('Blocked terms (${_terms.length})'),
      if (_terms.isEmpty)
        const InfoNote(
          text: 'No blocked terms yet. Add the first one above.',
          icon: Icons.spellcheck_rounded,
        )
      else
        for (final term in _terms)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: PkCard(
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: context.palette.brand.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(term.$1,
                        style: const TextStyle(
                            color: Pk.violet,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(term.$2,
                        style: TextStyle(
                            color: context.palette.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600)),
                  ),
                  IconButton(
                    icon: Icon(Icons.close_rounded,
                        color: context.palette.textMuted, size: 18),
                    onPressed: () => setState(() {
                      _terms.remove(term);
                      _hasChanges = true;
                    }),
                  ),
                ],
              ),
            ),
          ),
      if (_saveError != null) ...[
        const SizedBox(height: 12),
        InfoNote(text: _saveError!, icon: Icons.error_outline_rounded),
      ],
      const SizedBox(height: 16),
      PrimaryButton(
        label: _saving ? 'Saving…' : 'Save Blocked Terms',
        icon: Icons.check_rounded,
        onPressed: _saving || !_hasChanges ? null : _savePreferences,
      ),
    ]);
  }
}
