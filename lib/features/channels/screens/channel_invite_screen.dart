import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/postgram_ui_kit.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/channels/models/channel_models.dart';
import 'package:postgram/features/channels/repositories/channel_management.dart';
import 'package:postgram/features/channels/repositories/channel_repository.dart';
import 'package:postgram/features/channels/widgets/channel_access.dart';

/// Invite people to a channel: live people search, multi-select and
/// pending/member status from Firestore streams.
class InviteToChannelScreen extends ConsumerWidget {
  const InviteToChannelScreen({super.key, required this.channelId});

  final String channelId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ChannelPage(
      channelId: channelId,
      title: 'Invite people',
      minRole: ChannelRole.admin,
      actions: [
        TextButton(
          onPressed: () => context.push('/channel/$channelId/invite-link'),
          child: const Text('Link'),
        ),
      ],
      body: (context, access) => [
        _InviteBody(channelId: channelId, access: access),
      ],
    );
  }
}

class _InviteBody extends ConsumerStatefulWidget {
  const _InviteBody({required this.channelId, required this.access});

  final String channelId;
  final ChannelAccess access;

  @override
  ConsumerState<_InviteBody> createState() => _InviteBodyState();
}

class _InviteBodyState extends ConsumerState<_InviteBody> {
  final _search = TextEditingController();
  Timer? _debounce;
  Future<List<ChannelMember>>? _results;
  final Map<String, ChannelMember> _selected = {};
  bool _sending = false;

  ChannelRepository get _repo => ref.read(channelRepositoryProvider);

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      final query = value.trim().replaceFirst('@', '');
      setState(() {
        _results = query.isEmpty
            ? null
            : _repo.searchPeople(query).then((people) {
                final q = query.toLowerCase();
                return people
                    .where(
                      (p) =>
                          p.displayName.toLowerCase().contains(q) ||
                          p.username.toLowerCase().contains(q),
                    )
                    .toList();
              });
      });
    });
  }

  void _toggle(ChannelMember person) {
    setState(() {
      if (_selected.containsKey(person.uid)) {
        _selected.remove(person.uid);
      } else {
        _selected[person.uid] = person;
      }
    });
  }

  Future<void> _sendInvites() async {
    final inviter = ref.read(authStateProvider).valueOrNull?.uid;
    if (inviter == null || _selected.isEmpty) return;
    final messenger = ScaffoldMessenger.of(context);
    final palette = context.palette;
    setState(() => _sending = true);
    try {
      await _repo.management.sendInvitations(
        channelId: widget.channelId,
        invitedBy: inviter,
        members: _selected.values.toList(),
      );
      if (!mounted) return;
      final count = _selected.length;
      setState(() => _selected.clear());
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: palette.positive,
          content: Text('Sent $count invitation${count == 1 ? '' : 's'}'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: palette.negative,
          content: const Text('Could not send invitations. Try again.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final channel = widget.access.channel;
    final myUid = widget.access.uid;
    final members = ref.watch(_membersProvider(widget.channelId));
    final invites = ref.watch(_invitesProvider(widget.channelId));
    final memberUids = {for (final m in members.valueOrNull ?? const []) m.uid};
    final pendingUids = {
      for (final i in invites.valueOrNull ?? const <ChannelInvitation>[])
        if (i.status == 'pending') i.uid,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PkCard(
          child: Row(
            children: [
              ChannelAvatar(
                name: channel.name,
                photoUrl: channel.photoUrl,
                radius: 26,
                icon: Icons.campaign_rounded,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      channel.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${memberUids.length} members · '
                      '${pendingUids.length} pending',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const SectionLabel('Find people'),
        const SizedBox(height: 8),
        TextField(
          controller: _search,
          onChanged: _onQueryChanged,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Search by name or @username',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () {
                      _search.clear();
                      _onQueryChanged('');
                    },
                  ),
            filled: true,
            fillColor: palette.card,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (_results == null)
          _Hint(
            text: _selected.isEmpty
                ? 'Type a name or @username to find people to invite.'
                : 'Selected people are listed below. Search to add more.',
          )
        else
          FutureBuilder<List<ChannelMember>>(
            future: _results,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final people = (snap.data ?? const <ChannelMember>[])
                  .where((p) => p.uid != myUid)
                  .toList();
              if (people.isEmpty) {
                return const _Hint(text: 'No people match that search.');
              }
              return Column(
                children: [
                  for (final person in people)
                    _PersonRow(
                      person: person,
                      selected: _selected.containsKey(person.uid),
                      isMember: memberUids.contains(person.uid),
                      isPending: pendingUids.contains(person.uid),
                      onTap:
                          memberUids.contains(person.uid) ||
                              pendingUids.contains(person.uid)
                          ? null
                          : () => _toggle(person),
                    ),
                ],
              );
            },
          ),
        if (_selected.isNotEmpty) ...[
          const SizedBox(height: 20),
          SectionLabel('Selected (${_selected.length})'),
          const SizedBox(height: 8),
          Column(
            children: [
              for (final person in _selected.values)
                _PersonRow(
                  person: person,
                  selected: true,
                  isMember: false,
                  isPending: false,
                  onTap: () => _toggle(person),
                ),
            ],
          ),
        ],
        const SizedBox(height: 20),
        PrimaryButton(
          label: _sending
              ? 'Sending…'
              : _selected.isEmpty
              ? 'Select people to invite'
              : 'Send ${_selected.length} invitation'
                    '${_selected.length == 1 ? '' : 's'}',
          icon: Icons.send_rounded,
          onPressed: _selected.isEmpty || _sending ? null : _sendInvites,
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

final _membersProvider = StreamProvider.autoDispose
    .family<List<ChannelMember>, String>((ref, channelId) {
      return ref
          .watch(channelRepositoryProvider)
          .management
          .streamMembers(channelId);
    });

final _invitesProvider = StreamProvider.autoDispose
    .family<List<ChannelInvitation>, String>((ref, channelId) {
      return ref
          .watch(channelRepositoryProvider)
          .management
          .streamInvitations(channelId);
    });

class _Hint extends StatelessWidget {
  const _Hint({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 4),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(color: context.palette.textMuted, fontSize: 14),
      ),
    );
  }
}

class _PersonRow extends StatelessWidget {
  const _PersonRow({
    required this.person,
    required this.selected,
    required this.isMember,
    required this.isPending,
    required this.onTap,
  });

  final ChannelMember person;
  final bool selected;
  final bool isMember;
  final bool isPending;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final name = person.displayName.isNotEmpty
        ? person.displayName
        : person.username;
    final String status;
    final Color statusColor;
    if (isMember) {
      status = 'Member';
      statusColor = palette.textMuted;
    } else if (isPending) {
      status = 'Invited';
      statusColor = palette.caution;
    } else if (selected) {
      status = 'Selected';
      statusColor = palette.brand;
    } else {
      status = '';
      statusColor = palette.textMuted;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: PkCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            ChannelAvatar(name: name, photoUrl: person.photoUrl, radius: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (status.isNotEmpty)
              Text(
                status,
                style: TextStyle(
                  color: statusColor,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              )
            else
              Icon(Icons.add_circle_outline_rounded, color: palette.textMuted),
            if (selected && !isMember && !isPending) ...[
              const SizedBox(width: 6),
              Icon(Icons.check_circle_rounded, color: palette.brand),
            ],
          ],
        ),
      ),
    );
  }
}
