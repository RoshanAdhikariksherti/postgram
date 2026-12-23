import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/communities/repositories/community_repository.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/shared/models/community_model.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/postgram_ui_kit.dart';

/// Community settings matching UIUX `x (39).png` and `x (24).png`:
/// general / membership / content / moderation settings groups.
class CommunitySettingsScreen extends ConsumerStatefulWidget {
  const CommunitySettingsScreen({super.key, this.community, this.communityId});

  final CommunityModel? community;
  final String? communityId;

  @override
  ConsumerState<CommunitySettingsScreen> createState() =>
      _CommunitySettingsScreenState();
}

class _CommunitySettingsScreenState
    extends ConsumerState<CommunitySettingsScreen> {
  static const _violet = Pk.violet;

  CommunityModel? _community;
  bool _memberApproval = false;
  bool _allowMemberInvites = false;
  bool _allowMediaSharing = true;
  bool _allowPolls = true;
  bool _postApprovals = false;
  bool _allowLinks = true;
  bool _saving = false;
  bool _loading = true;
  bool _hasChanges = false;

  String get _communityId => _community?.id ?? widget.communityId ?? '';
  String get _uid => ref.read(authRepositoryProvider).currentUser?.uid ?? '';

  /// Owner / moderator, or a member granted the `manageSettings` custom-role
  /// permission. Single source of truth for the settings screen.
  bool get _canManage =>
      _community?.hasPermission(_uid, CommunityPermissions.manageSettings) ??
      false;

  @override
  void initState() {
    super.initState();
    _community = widget.community;
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    if (_communityId.isEmpty) {
      setState(() => _loading = false);
      return;
    }
    try {
      final repository = ref.read(communityRepositoryProvider);
      final community = await repository.getCommunity(_communityId);
      final settings = await repository.getSettings(_communityId);
      if (!mounted) return;
      setState(() {
        _community = community;
        _memberApproval = settings['memberApproval'] as bool? ?? false;
        _allowMemberInvites = settings['allowMemberInvites'] as bool? ??
            settings['memberInvitations'] as bool? ??
            false;
        _allowMediaSharing = settings['allowMediaSharing'] as bool? ?? true;
        _allowPolls = settings['allowPolls'] as bool? ?? true;
        _postApprovals = settings['postApprovals'] as bool? ?? false;
        _allowLinks = settings['allowLinks'] as bool? ?? true;
        _loading = false;
      });
    } catch (e) {
      debugPrint('[Communities] settings operation failed: $e');
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Could not load community settings.'),
        ));
      }
    }
  }

  Future<void> _saveSettings() async {
    if (_communityId.isEmpty || _saving || !_hasChanges || !_canManage) {
      if (_communityId.isEmpty && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Open settings from a community to save changes.'),
        ));
      } else if (!_canManage && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Only community admins can change these settings.'),
        ));
      }
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(communityRepositoryProvider).updateSettings(
        _communityId,
        {
          'memberApproval': _memberApproval,
          'allowMemberInvites': _allowMemberInvites,
          'allowMediaSharing': _allowMediaSharing,
          'allowPolls': _allowPolls,
          'postApprovals': _postApprovals,
          'allowLinks': _allowLinks,
        },
        actorUid: _uid,
      );
      if (!mounted) return;
      setState(() => _hasChanges = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Community settings saved.')),
      );
    } catch (e) {
      debugPrint('[Communities] settings operation failed: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Could not save community settings. Check admin access.'),
      ));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _changeToggle(bool value, void Function(bool) update) {
    if (!_canManage) return;
    setState(() {
      update(value);
      _hasChanges = true;
    });
  }

  Future<void> _editText({
    required String title,
    required String initialValue,
    required Future<void> Function(String) save,
    bool allowEmpty = false,
  }) async {
    if (!_canManage) return;
    final controller = TextEditingController(text: initialValue);
    final value = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: title == 'Community description' ? 4 : 1,
          maxLength: title == 'Community description' ? 240 : 60,
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value == null || (!allowEmpty && value.trim().isEmpty) || !mounted) {
      return;
    }
    try {
      await save(value.trim());
      final latest = await ref
          .read(communityRepositoryProvider)
          .getCommunity(_communityId);
      if (mounted) setState(() => _community = latest);
    } catch (e) {
      debugPrint('[Communities] settings operation failed: $e');
      if (mounted) _showMessage('Could not update community information.');
    }
  }

  Future<void> _editTopics() => _editText(
        title: 'Community topics',
        initialValue: (_community?.topics ?? <String>[]).join(', '),
        allowEmpty: true,
        save: (value) =>
            ref.read(communityRepositoryProvider).updateCommunityInfo(
                  _communityId,
                  topics: value
                      .split(',')
                      .map((topic) => topic.trim())
                      .where((topic) => topic.isNotEmpty)
                      .take(8)
                      .toList(),
                  actorUid: _uid,
                ),
      );

  Future<void> _choosePrivacy() async {
    if (!_canManage) return;
    final isPrivate = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Community privacy'),
        content: const Text(
            'Private communities require approval before new members can join.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Public'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Private'),
          ),
        ],
      ),
    );
    if (isPrivate == null) return;
    try {
      await ref.read(communityRepositoryProvider).updateCommunityInfo(
            _communityId,
            isPrivate: isPrivate,
            actorUid: _uid,
          );
      final latest = await ref
          .read(communityRepositoryProvider)
          .getCommunity(_communityId);
      if (mounted) setState(() => _community = latest);
    } catch (e) {
      debugPrint('[Communities] settings operation failed: $e');
      if (mounted) _showMessage('Could not update community privacy.');
    }
  }

  Future<void> _leaveCommunity() async {
    final userUid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (userUid == null || _community == null) return;
    if (_community!.ownerUid == userUid) {
      _showMessage('Transfer ownership before leaving this community.');
      return;
    }
    final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Leave community?'),
            content: Text('You will leave ${_community!.name}.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Stay'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Leave'),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed) return;
    try {
      await ref.read(communityRepositoryProvider).leaveCommunity(
            communityId: _communityId,
            userUid: userUid,
          );
      if (mounted) context.go('/communities');
    } catch (e) {
      debugPrint('[Communities] settings operation failed: $e');
      if (mounted) _showMessage('Could not leave this community.');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final community = _community;
    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.surface,
        elevation: 0,
        leading: IconButton(
          onPressed: () => context.pop(),
          icon: Icon(Icons.arrow_back_rounded, color: context.palette.textPrimary),
        ),
        title: AppBarTitleWithLogo(child: Text('Community Settings',
            style: TextStyle(color: context.palette.textPrimary, fontWeight: FontWeight.w700))),
        actions: [
          TextButton(
            onPressed:
                _saving || !_hasChanges || !_canManage ? null : _saveSettings,
            child: Text(_saving ? 'Saving…' : 'Save'),
          )
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : community == null
              ? const Center(child: Text('This community could not be found.'))
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  children: [
                    if (!_canManage)
                      _notice('Only admins can edit settings.'),
                    _group('GENERAL', [
                      _valueTile(
                        Icons.edit_outlined,
                        'Community Name',
                        community.name,
                        onTap: () => _editText(
                          title: 'Community name',
                          initialValue: community.name,
                          save: (value) => ref
                              .read(communityRepositoryProvider)
                              .updateCommunityInfo(_communityId,
                                  name: value, actorUid: _uid),
                        ),
                      ),
                      _valueTile(
                        Icons.description_outlined,
                        'Community Description',
                        community.description.isEmpty
                            ? 'Add a description'
                            : community.description,
                        onTap: () => _editText(
                          title: 'Community description',
                          initialValue: community.description,
                          allowEmpty: true,
                          save: (value) => ref
                              .read(communityRepositoryProvider)
                              .updateCommunityInfo(_communityId,
                                  description: value, actorUid: _uid),
                        ),
                      ),
                      _valueTile(
                        Icons.category_outlined,
                        'Topics',
                        community.topics.isEmpty
                            ? 'Add topics'
                            : community.topics.join(', '),
                        onTap: _editTopics,
                      ),
                      _valueTile(
                        Icons.public_outlined,
                        'Group Privacy',
                        community.isPrivate ? 'Private' : 'Public',
                        onTap: _choosePrivacy,
                      ),
                    ]),
                    _group('MEMBERSHIP & ROLES', [
                      _valueTile(
                        Icons.people_alt_outlined,
                        'Members',
                        '${community.memberUids.length} members',
                        onTap: () => context.push(
                          '/communities/${Uri.encodeComponent(_communityId)}/members',
                          extra: community,
                        ),
                      ),
                      _switchTile(
                        Icons.how_to_reg_outlined,
                        'Member Approval',
                        'Admins approve requests to join',
                        _memberApproval,
                        (v) =>
                            _changeToggle(v, (next) => _memberApproval = next),
                      ),
                      _switchTile(
                        Icons.person_add_alt_outlined,
                        'Member Invitations',
                        'Members can invite friends to join',
                        _allowMemberInvites,
                        (v) => _changeToggle(
                            v, (next) => _allowMemberInvites = next),
                      ),
                      _valueTile(
                        Icons.rule_rounded,
                        'Join Requests',
                        'Review pending requests',
                        onTap: () => context.push(
                          '/communities/${Uri.encodeComponent(_communityId)}/join-requests',
                          extra: community,
                        ),
                      ),
                      _valueTile(
                        Icons.link_rounded,
                        'Invite Link',
                        'Share a link or QR code to invite people',
                        onTap: () => context.push(
                          '/communities/${Uri.encodeComponent(_communityId)}/invite-link',
                        ),
                      ),
                      _valueTile(
                        Icons.photo_library_outlined,
                        'Group Media',
                        'Photos and videos shared in this community',
                        onTap: () => context.push(
                          '/communities/${Uri.encodeComponent(_communityId)}/group-media',
                        ),
                      ),
                      _valueTile(
                        Icons.push_pin_outlined,
                        'Pinned Messages',
                        'Important posts and announcements pinned by moderators',
                        onTap: () => context.push(
                          '/communities/${Uri.encodeComponent(_communityId)}/pinned-messages',
                        ),
                      ),
                    ]),
                    _group('CONTENT & POSTING', [
                      _switchTile(
                        Icons.approval_outlined,
                        'Post Approvals',
                        'Moderators review posts before publishing',
                        _postApprovals,
                        (v) =>
                            _changeToggle(v, (next) => _postApprovals = next),
                      ),
                      _switchTile(
                        Icons.link_outlined,
                        'Allow Links',
                        'Allow external links in community posts',
                        _allowLinks,
                        (v) => _changeToggle(v, (next) => _allowLinks = next),
                      ),
                      _switchTile(
                        Icons.image_outlined,
                        'Media Sharing',
                        'Members can share images and media',
                        _allowMediaSharing,
                        (v) => _changeToggle(
                            v, (next) => _allowMediaSharing = next),
                      ),
                      _switchTile(
                        Icons.poll_outlined,
                        'Create Polls',
                        'Saved preference; poll enforcement is pending',
                        _allowPolls,
                        (v) => _changeToggle(v, (next) => _allowPolls = next),
                      ),
                    ]),
                    _group('MODERATION', [
                      _notice(
                          'Member blocking and reported-content review are not connected to a community moderation queue yet.'),
                    ]),
                    const SizedBox(height: 16),
                    if (community.ownerUid ==
                        ref.read(authRepositoryProvider).currentUser?.uid)
                      _notice(
                          'Community deletion is unavailable until its member requests and stored media can be cleaned up safely.'),
                    if (community.ownerUid !=
                        ref.read(authRepositoryProvider).currentUser?.uid)
                      _dangerTile(
                        Icons.exit_to_app_rounded,
                        'Leave Community',
                        'You will stop receiving community updates',
                        _leaveCommunity,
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
            child: Text(title,
                style: const TextStyle(
                    color: _violet,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6)),
          ),
          Container(
            decoration: BoxDecoration(
                color: context.palette.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: context.palette.border)),
            child: Column(children: children),
          ),
        ],
      );

  Widget _valueTile(IconData icon, String title, String value,
          {VoidCallback? onTap}) =>
      ListTile(
        leading: Icon(icon, color: _violet, size: 20),
        title: Text(title, style: TextStyle(color: context.palette.textPrimary, fontSize: 13.5)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(value, style: TextStyle(color: context.palette.textSecondary, fontSize: 12)),
            const SizedBox(width: 4),
            if (onTap != null)
              Icon(Icons.chevron_right_rounded, color: context.palette.textSecondary, size: 18),
          ],
        ),
        onTap: onTap,
      );

  Widget _switchTile(IconData icon, String title, String subtitle, bool value,
          ValueChanged<bool> onChanged) =>
      SwitchListTile(
        secondary: Icon(icon, color: _violet, size: 20),
        title: Text(title, style: TextStyle(color: context.palette.textPrimary, fontSize: 13.5)),
        subtitle:
            Text(subtitle, style: TextStyle(color: context.palette.textSecondary, fontSize: 11)),
        value: value,
        activeThumbColor: _violet,
        onChanged: _canManage ? onChanged : null,
      );

  Widget _notice(String message) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: context.palette.brandSoft,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(message,
              style: TextStyle(color: context.palette.textSecondary, fontSize: 12, height: 1.4)),
        ),
      );

  Widget _dangerTile(
          IconData icon, String title, String subtitle, VoidCallback onTap) =>
      Container(
        decoration: BoxDecoration(
            color: context.palette.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: context.palette.negativeSoft)),
        child: ListTile(
          leading: Icon(icon, color: context.palette.negative, size: 20),
          title: Text(title,
              style: TextStyle(
                  color: context.palette.negative,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600)),
          subtitle: Text(subtitle,
              style: TextStyle(color: context.palette.textSecondary, fontSize: 11)),
          onTap: onTap,
        ),
      );
}

/// Community members matching UIUX `x (29).png` and `x (20).png`:
/// member list with role chips, online state and manage actions.
class CommunityMembersScreen extends ConsumerStatefulWidget {
  const CommunityMembersScreen({super.key, this.community, this.communityId});

  final CommunityModel? community;
  final String? communityId;

  @override
  ConsumerState<CommunityMembersScreen> createState() =>
      _CommunityMembersScreenState();
}

class _CommunityMembersScreenState
    extends ConsumerState<CommunityMembersScreen> {
  static const _violet = Pk.violet;

  final _selected = <String>{};
  final _searchController = TextEditingController();
  bool _selectMode = false;
  Stream<List<Map<String, dynamic>>>? _membersStream;
  String? _streamCommunityId;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Stream<List<Map<String, dynamic>>>? _membersFor(String communityId) {
    if (communityId.isEmpty) return null;
    if (_streamCommunityId != communityId || _membersStream == null) {
      _streamCommunityId = communityId;
      _membersStream =
          ref.read(communityRepositoryProvider).streamMembers(communityId);
    }
    return _membersStream;
  }

  @override
  Widget build(BuildContext context) {
    final community = widget.community;
    final communityId = community?.id ?? widget.communityId ?? '';
    final name = community?.name ?? 'Community members';
    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.surface,
        elevation: 0,
        leading: IconButton(
          onPressed: () => context.pop(),
          icon: Icon(Icons.arrow_back_rounded, color: context.palette.textPrimary),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(name,
                style: TextStyle(
                    color: context.palette.textPrimary, fontSize: 15, fontWeight: FontWeight.w700)),
            Text('${community?.memberUids.length ?? 0} members',
                style: TextStyle(color: context.palette.textSecondary, fontSize: 11)),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () => setState(() => _selectMode = !_selectMode),
            icon: Icon(
                _selectMode ? Icons.close_rounded : Icons.checklist_rounded,
                color: context.palette.textPrimary),
          ),
          IconButton(
            onPressed: communityId.isEmpty
                ? null
                : () => context.push(
                      '/communities/${Uri.encodeComponent(communityId)}/add-members',
                      extra: community,
                    ),
            icon: Icon(Icons.person_add_alt_1_outlined, color: context.palette.textPrimary),
          ),
          IconButton(
            onPressed: communityId.isEmpty
                ? null
                : () => context.push(
                      '/communities/${Uri.encodeComponent(communityId)}/roles',
                      extra: community,
                    ),
            icon: Icon(Icons.verified_user_outlined, color: context.palette.textPrimary),
          ),
        ],
      ),
      body: communityId.isEmpty
          ? const Center(child: Text('Open members from a community.'))
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: TextField(
                    decoration: InputDecoration(
                      hintText: 'Search community members...',
                      hintStyle: TextStyle(color: context.palette.textSecondary, fontSize: 13),
                      prefixIcon:
                          Icon(Icons.search_rounded, color: context.palette.textSecondary),
                      suffixIcon: _searchController.text.isEmpty
                          ? null
                          : IconButton(
                              onPressed: () =>
                                  setState(_searchController.clear),
                              icon: const Icon(Icons.close_rounded)),
                      filled: true,
                      fillColor: context.palette.surface,
                      contentPadding: const EdgeInsets.symmetric(vertical: 0),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(13),
                          borderSide:
                              BorderSide(color: context.palette.border)),
                      enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(13),
                          borderSide:
                              BorderSide(color: context.palette.border)),
                    ),
                    controller: _searchController,
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                Expanded(
                  child: StreamBuilder<List<Map<String, dynamic>>>(
                    stream: _membersFor(communityId),
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return const Center(
                            child: Text('Members could not be loaded.'));
                      }
                      if (!snapshot.hasData) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final query = _searchController.text.trim().toLowerCase();
                      final members = snapshot.data!.where((member) {
                        final displayName = (member['displayName'] ??
                                member['name'] ??
                                member['username'] ??
                                member['userName'] ??
                                member['uid'])
                            .toString()
                            .toLowerCase();
                        return displayName.contains(query);
                      }).toList();
                      if (members.isEmpty) {
                        return const Center(
                            child: Text('No members match this search.'));
                      }
                      return ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
                        itemCount: members.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, i) {
                          final m = members[i];
                          final uid = m['uid'] as String;
                          final displayName = (m['displayName'] ??
                                  m['name'] ??
                                  m['username'] ??
                                  m['userName'] ??
                                  uid)
                              .toString();
                          final role = m['role'] as String? ?? 'Member';
                          final photoUrl = (m['photoURL'] ??
                                  m['photoUrl'] ??
                                  m['profileImage'] ??
                                  '')
                              .toString();
                          final selected = _selected.contains(uid);
                          return Container(
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color: context.palette.surface,
                              borderRadius: BorderRadius.circular(15),
                              border: Border.all(
                                  color: selected
                                      ? _violet
                                      : context.palette.border),
                            ),
                            child: Row(
                              children: [
                                if (_selectMode)
                                  Checkbox(
                                    value: selected,
                                    activeColor: _violet,
                                    onChanged: (_) => setState(() {
                                      selected
                                          ? _selected.remove(uid)
                                          : _selected.add(uid);
                                    }),
                                  ),
                                CircleAvatar(
                                  radius: 21,
                                  backgroundImage: photoUrl.isNotEmpty
                                      ? NetworkImage(photoUrl)
                                      : null,
                                  backgroundColor: context.palette.brandContainer,
                                  child: photoUrl.isNotEmpty
                                      ? null
                                      : Text(
                                          displayName.isEmpty
                                              ? '?'
                                              : displayName[0].toUpperCase(),
                                          style: const TextStyle(
                                              color: _violet,
                                              fontWeight: FontWeight.w800)),
                                ),
                                const SizedBox(width: 11),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Flexible(
                                            child: Text(displayName,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                    color: context.palette.textPrimary,
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 13.5)),
                                          ),
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 7, vertical: 2),
                                            decoration: BoxDecoration(
                                                color: context.palette.brandSoft,
                                                borderRadius:
                                                    BorderRadius.circular(7)),
                                            child: Text(role,
                                                style: const TextStyle(
                                                    color: _violet,
                                                    fontSize: 9.5,
                                                    fontWeight:
                                                        FontWeight.w700)),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text('Member account',
                                          style: TextStyle(
                                              color: context.palette.textSecondary, fontSize: 11)),
                                    ],
                                  ),
                                ),
                                PopupMenuButton<String>(
                                  icon: Icon(Icons.more_vert_rounded,
                                      color: context.palette.textSecondary, size: 19),
                                  onSelected: (v) async {
                                    final currentUid = ref
                                        .read(authRepositoryProvider)
                                        .currentUser
                                        ?.uid;
                                    final canManage = currentUid != null &&
                                        (community?.hasPermission(
                                                currentUid,
                                                CommunityPermissions
                                                    .manageMembers) ??
                                            false);
                                    if (!canManage ||
                                        uid == community?.ownerUid) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(const SnackBar(
                                              content: Text(
                                                  'You do not have permission to manage this member.')));
                                      return;
                                    }
                                    try {
                                      final repository =
                                          ref.read(communityRepositoryProvider);
                                      if (v == 'remove') {
                                        await repository.removeMember(
                                            communityId: communityId,
                                            userUid: uid,
                                            actorUid: currentUid);
                                      } else if (v == 'role') {
                                        await repository.setModerator(
                                            communityId: communityId,
                                            userUid: uid,
                                            isModerator: role != 'Moderator',
                                            actorUid: currentUid);
                                      } else if (v == 'profile') {
                                        if (!context.mounted) return;
                                        context.push(
                                            '/profile/${Uri.encodeComponent(uid)}');
                                      }
                                    } catch (e) {
      debugPrint('[Communities] settings operation failed: $e');
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(const SnackBar(
                                                content: Text(
                                                    'Could not update this member.')));
                                      }
                                    }
                                  },
                                  itemBuilder: (_) => [
                                    const PopupMenuItem(
                                        value: 'profile',
                                        child: Text('View Profile')),
                                    PopupMenuItem(
                                        value: 'role',
                                        child: Text(role == 'Moderator'
                                            ? 'Remove moderator role'
                                            : 'Make moderator')),
                                    const PopupMenuItem(
                                        value: 'remove',
                                        child: Text('Remove Member')),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
                if (_selectMode && _selected.isNotEmpty)
                  SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            try {
                              final repository =
                                  ref.read(communityRepositoryProvider);
                              final actorUid = ref
                                      .read(authRepositoryProvider)
                                      .currentUser
                                      ?.uid ??
                                  '';
                              for (final uid in _selected.toList()) {
                                await repository.removeMember(
                                    communityId: communityId,
                                    userUid: uid,
                                    actorUid: actorUid);
                              }
                              if (!mounted) return;
                              setState(() {
                                _selected.clear();
                                _selectMode = false;
                              });
                            } catch (e) {
      debugPrint('[Communities] settings operation failed: $e');
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                        content: Text(
                                            'Some members could not be removed.')));
                              }
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: context.palette.negative,
                            foregroundColor: context.palette.onBrand,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(13)),
                          ),
                          icon: const Icon(Icons.person_remove_outlined),
                          label: Text(
                              'Remove Selected Members (${_selected.length})'),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
