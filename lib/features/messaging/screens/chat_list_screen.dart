import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/effects/press_scale.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/avatar_widget.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/calls/models/call_model.dart';
import 'package:postgram/features/calls/repositories/call_repository.dart';
import 'package:postgram/features/messaging/repositories/chat_repository.dart';
import 'package:postgram/features/presence/services/presence_service.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';
import 'package:timeago/timeago.dart' as timeago;

enum _ChatFilter { all, unread, calls }

class ChatListScreen extends ConsumerStatefulWidget {
  const ChatListScreen({super.key});

  @override
  ConsumerState<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends ConsumerState<ChatListScreen> {
  String _query = '';
  _ChatFilter _filter = _ChatFilter.all;

  @override
  Widget build(BuildContext context) {
    final currentUser = ref.watch(authRepositoryProvider).currentUser;
    final cs = Theme.of(context).colorScheme;
    final theme = Theme.of(context);

    if (currentUser == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Row(
            children: [
              AppLogo(size: 28),
              SizedBox(width: 10),
              Text('Messages'),
            ],
          ),
        ),
        body: Center(
          child: Text(
            'Please sign in to view messages',
            style: theme.textTheme.bodyLarge?.copyWith(
              color: cs.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [AppLogo(size: 28), SizedBox(width: 10), Text('Messages')],
        ),
        actions: [
          IconButton(
            tooltip: 'Call history',
            icon: const Icon(Icons.call_rounded),
            onPressed: () => context.push('/calls'),
          ),
          IconButton(
            tooltip: 'Call settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push('/calls/settings'),
          ),
        ],
      ),
      body: Column(
        children: [
          _OnlineUsersStrip(currentUid: currentUser.uid),
          _ChatSearchBar(
            query: _query,
            filter: _filter,
            onQueryChanged: (value) => setState(() => _query = value),
            onFilterChanged: (value) => setState(() => _filter = value),
          ),
          Expanded(
            child: StreamBuilder<List<Map<String, dynamic>>>(
              stream: ref
                  .watch(chatRepositoryProvider)
                  .streamConversations(currentUser.uid),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return Center(
                    child: CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(cs.primary),
                    ),
                  );
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      'Error loading conversations',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  );
                }

                return StreamBuilder<List<CallModel>>(
                  stream: ref
                      .watch(callRepositoryProvider)
                      .streamCallHistory(limit: 100, userId: currentUser.uid),
                  builder: (context, callSnapshot) {
                    if (callSnapshot.connectionState ==
                            ConnectionState.waiting &&
                        (snapshot.data?.isEmpty ?? true)) {
                      return Center(
                        child: CircularProgressIndicator(
                          valueColor: AlwaysStoppedAnimation<Color>(cs.primary),
                        ),
                      );
                    }
                    final conversations = _mergeCallActivity(
                      snapshot.data ?? const [],
                      callSnapshot.data ?? const [],
                      currentUser.uid,
                    );

                    if (conversations.isEmpty) {
                      return Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.message_outlined,
                              size: 64,
                              color: cs.onSurfaceVariant,
                            ),
                            const SizedBox(height: DesignTokens.space4),
                            Text(
                              'No conversations yet',
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: DesignTokens.space2),
                            Text(
                              'Tap an online user above or start a new chat',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: cs.onSurfaceVariant.withValues(
                                  alpha: 0.7,
                                ),
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      );
                    }

                    final visible = _applyFilters(
                      conversations,
                      currentUser.uid,
                    );
                    if (visible.isEmpty) {
                      return Center(
                        child: Text(
                          'No chats match your search',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      );
                    }

                    return ListView.builder(
                      padding: const EdgeInsets.symmetric(
                        vertical: DesignTokens.space2,
                      ),
                      itemCount: visible.length,
                      itemBuilder: (context, index) {
                        final conv = visible[index];
                        final convId = conv['id'] as String;
                        final lastMessage =
                            conv['lastMessage'] as String? ?? '';
                        final participants =
                            (conv['participants'] as List<dynamic>?)
                                ?.map((e) => e.toString())
                                .toList() ??
                            [];
                        final otherUid = participants.firstWhere(
                          (uid) => uid != currentUser.uid,
                          orElse: () => '',
                        );

                        final profile = otherUid.isEmpty
                            ? null
                            : ref
                                  .watch(profileStreamProvider(otherUid))
                                  .valueOrNull;
                        final storedName = (conv['displayName'] as String?)
                            ?.trim();
                        final callName = (conv['callDisplayName'] as String?)
                            ?.trim();
                        final profileName = profile?.displayName.trim();
                        final displayName = (profileName?.isNotEmpty ?? false)
                            ? profileName!
                            : (storedName?.isNotEmpty ?? false)
                            ? storedName!
                            : (callName?.isNotEmpty ?? false)
                            ? callName!
                            : otherUid.isNotEmpty
                            ? 'User $otherUid'
                            : 'Unknown';
                        final photoUrl =
                            profile?.photoUrl ??
                            conv['photoUrl'] as String? ??
                            conv['callPhotoUrl'] as String?;
                        final dateTime =
                            conv['activityAt'] as DateTime? ??
                            _readDate(conv['lastMessageTime']) ??
                            _readDate(conv['updatedAt']);

                        return _buildConversationItem(
                          context: context,
                          ref: ref,
                          convId: convId,
                          otherUid: otherUid,
                          displayName: displayName,
                          photoUrl: photoUrl,
                          lastMessage: lastMessage,
                          lastMessageTime: dateTime,
                          isRead: conv['isRead'] as bool? ?? true,
                          currentUser: currentUser,
                          createConversationOnOpen:
                              conv['callOnly'] as bool? ?? false,
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          context.push('/messaging/new-chat');
        },
        child: const Icon(Icons.edit_rounded),
      ),
    );
  }

  Widget _buildConversationItem({
    required BuildContext context,
    required WidgetRef ref,
    required String convId,
    required String otherUid,
    required String displayName,
    String? photoUrl,
    required String lastMessage,
    DateTime? lastMessageTime,
    required bool isRead,
    required User? currentUser,
    required bool createConversationOnOpen,
  }) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return ListTile(
      leading: AvatarWidget(photoUrl: photoUrl, name: displayName, radius: 24),
      title: Text(
        displayName,
        style: theme.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w600,
        ),
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Row(
        children: [
          if (lastMessage.isNotEmpty)
            Expanded(
              child: Text(
                lastMessage,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: isRead ? cs.onSurfaceVariant : cs.primary,
                  fontWeight: isRead ? FontWeight.normal : FontWeight.w500,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          if (lastMessageTime != null) ...[
            const SizedBox(width: DesignTokens.space2),
            Text(
              timeago.format(lastMessageTime, locale: 'en_short'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: cs.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (!isRead)
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: cs.primary,
                shape: BoxShape.circle,
              ),
            ),
          if (!isRead) const SizedBox(height: DesignTokens.space1),
        ],
      ),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: DesignTokens.space3,
        vertical: DesignTokens.space2,
      ),
      onTap: () async {
        if (currentUser == null) return;

        final directConversationId = createConversationOnOpen
            ? await ref
                  .read(chatRepositoryProvider)
                  .ensureDirectConversation(
                    firstUid: currentUser.uid,
                    secondUid: otherUid,
                  )
            : convId;
        if (!context.mounted) return;
        context.push(
          '/messaging/chat/$directConversationId',
          extra: {
            'targetUid': otherUid,
            'targetName': displayName,
            'targetPhotoUrl': photoUrl,
          },
        );
      },
    );
  }

  List<Map<String, dynamic>> _mergeCallActivity(
    List<Map<String, dynamic>> chatConversations,
    List<CallModel> calls,
    String currentUid,
  ) {
    final conversations = <String, Map<String, dynamic>>{};
    for (final rawConversation in chatConversations) {
      final conversation = Map<String, dynamic>.from(rawConversation);
      final id = conversation['id'] as String?;
      if (id == null || id.isEmpty) continue;
      conversation['callOnly'] = false;
      conversation['activityAt'] =
          _readDate(conversation['lastMessageTime']) ??
          _readDate(conversation['updatedAt']);
      conversations[id] = conversation;
    }

    for (final call in calls) {
      // Group call records include the whole group roster for access control.
      // Each user's call record is created by the user who actually entered the
      // call, so use its caller as the joined account instead of showing every
      // member of the group as a caller.
      final participants = call.isGroupCall
          ? <String>{call.callerUid}
          : <String>{
              ...call.participantUids,
              if (call.callerUid.isNotEmpty) call.callerUid,
              if (call.calleeUid.isNotEmpty) call.calleeUid,
            };
      participants.removeWhere((uid) => uid.isEmpty || uid == currentUid);
      for (final peerUid in participants) {
        final canonicalId = _directConversationId(currentUid, peerUid);
        final existingId = conversations.entries
            .where((entry) {
              final members =
                  (entry.value['participants'] as List<dynamic>?)
                      ?.map((value) => value.toString())
                      .toSet() ??
                  <String>{};
              return members.length == 2 &&
                  members.contains(currentUid) &&
                  members.contains(peerUid);
            })
            .map((entry) => entry.key)
            .firstOrNull;
        final conversationId = existingId ?? canonicalId;
        final existing = conversations[conversationId];
        final activityAt = existing?['activityAt'] as DateTime?;
        if (activityAt != null && !call.startedAt.isAfter(activityAt)) continue;

        final callParticipant = call.participants
            .where((participant) => participant.uid == peerUid)
            .firstOrNull;
        final fallbackName = peerUid == call.callerUid
            ? call.callerName
            : peerUid == call.calleeUid
            ? call.calleeName
            : callParticipant?.name;
        final fallbackPhoto = peerUid == call.callerUid
            ? call.callerPhoto
            : peerUid == call.calleeUid
            ? call.calleePhoto
            : callParticipant?.photoUrl;
        final callLabel = _callActivityLabel(call);
        conversations[conversationId] = {
          ...?existing,
          'id': conversationId,
          'participants': existing?['participants'] ?? [currentUid, peerUid],
          'lastMessage': callLabel,
          'lastMessageTime': call.startedAt.toIso8601String(),
          'activityAt': call.startedAt,
          'callDisplayName': fallbackName,
          'callPhotoUrl': fallbackPhoto,
          'isRead': existing?['isRead'] ?? true,
          'callOnly': existing?['callOnly'] as bool? ?? true,
        };
      }
    }

    final result = conversations.values.toList();
    result.sort((a, b) {
      final aTime = a['activityAt'] as DateTime?;
      final bTime = b['activityAt'] as DateTime?;
      if (aTime == null) return bTime == null ? 0 : 1;
      if (bTime == null) return -1;
      return bTime.compareTo(aTime);
    });
    return result;
  }

  DateTime? _readDate(Object? value) {
    if (value is DateTime) return value;
    if (value is Timestamp) return value.toDate();
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  String _directConversationId(String firstUid, String secondUid) {
    return firstUid.compareTo(secondUid) < 0
        ? '${firstUid}_$secondUid'
        : '${secondUid}_$firstUid';
  }

  List<Map<String, dynamic>> _applyFilters(
    List<Map<String, dynamic>> conversations,
    String currentUid,
  ) {
    final q = _query.trim().toLowerCase();
    return conversations.where((conv) {
      final isRead = conv['isRead'] as bool? ?? true;
      final lastMessage = (conv['lastMessage'] as String? ?? '');
      switch (_filter) {
        case _ChatFilter.all:
          break;
        case _ChatFilter.unread:
          if (isRead) return false;
        case _ChatFilter.calls:
          if (!_isCallEntry(conv)) return false;
      }
      if (q.isEmpty) return true;
      final names = [
        conv['displayName'] as String? ?? '',
        conv['callDisplayName'] as String? ?? '',
      ];
      return lastMessage.toLowerCase().contains(q) ||
          names.any((n) => n.toLowerCase().contains(q));
    }).toList();
  }

  bool _isCallEntry(Map<String, dynamic> conv) {
    if (conv['callOnly'] as bool? ?? false) return true;
    final last = conv['lastMessage'] as String? ?? '';
    return RegExp(
      r'(Audio|Video) call|^(Missed|Declined|Group) ',
    ).hasMatch(last);
  }

  String _callActivityLabel(CallModel call) {
    final callType = call.type == CallType.video ? 'Video call' : 'Audio call';
    final prefix = call.isGroupCall ? 'Group $callType' : callType;
    if (call.status == CallStatus.missed) return 'Missed $prefix';
    if (call.status == CallStatus.declined) return 'Declined $prefix';
    if (call.durationSeconds > 0) return '$prefix · ${call.durationLabel}';
    return prefix;
  }
}

class _ChatSearchBar extends StatefulWidget {
  const _ChatSearchBar({
    required this.query,
    required this.filter,
    required this.onQueryChanged,
    required this.onFilterChanged,
  });

  final String query;
  final _ChatFilter filter;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<_ChatFilter> onFilterChanged;

  @override
  State<_ChatSearchBar> createState() => _ChatSearchBarState();
}

class _ChatSearchBarState extends State<_ChatSearchBar> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.query,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final palette = context.palette;
    const labels = {
      _ChatFilter.all: 'All',
      _ChatFilter.unread: 'Unread',
      _ChatFilter.calls: 'Calls',
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        DesignTokens.space3,
        DesignTokens.space2,
        DesignTokens.space3,
        DesignTokens.space1,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _controller,
            onChanged: widget.onQueryChanged,
            decoration: InputDecoration(
              hintText: 'Search chats',
              prefixIcon: const Icon(Icons.search_rounded),
              isDense: true,
              filled: true,
              fillColor: palette.subtle,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
                borderSide: BorderSide.none,
              ),
              suffixIcon: widget.query.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () {
                        _controller.clear();
                        widget.onQueryChanged('');
                      },
                    ),
            ),
          ),
          const SizedBox(height: DesignTokens.space2),
          Wrap(
            spacing: DesignTokens.space2,
            children: [
              for (final filter in _ChatFilter.values)
                ChoiceChip(
                  label: Text(labels[filter]!),
                  selected: widget.filter == filter,
                  selectedColor: cs.primary.withValues(alpha: 0.18),
                  onSelected: (_) => widget.onFilterChanged(filter),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OnlineUsersStrip extends ConsumerWidget {
  const _OnlineUsersStrip({required this.currentUid});

  final String currentUid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .limit(30)
            .snapshots(),
        builder: (context, snap) {
          // Filter to only show online users
          final docs =
              (snap.data?.docs ?? const [])
                  .where((d) => d.id != currentUid)
                  .where((d) => isUserOnline(d.data()))
                  .toList()
                ..sort((a, b) {
                  final aOnline = isUserOnline(a.data()) ? 1 : 0;
                  final bOnline = isUserOnline(b.data()) ? 1 : 0;
                  return bOnline.compareTo(aOnline);
                });

          // Hide the whole strip (and its divider) when nobody is online.
          if (docs.isEmpty) return const SizedBox.shrink();

          return Column(
            children: [
              SizedBox(
                height: 102,
                child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            itemCount: docs.length,
            separatorBuilder: (_, __) => const SizedBox(width: 14),
            itemBuilder: (context, index) {
              final doc = docs[index];
              final data = doc.data();
              final uid = doc.id;
              final name = (data['displayName'] as String?)?.trim();
              final username = (data['username'] as String?)?.trim();
              final label = (name != null && name.isNotEmpty)
                  ? name
                  : (username != null && username.isNotEmpty
                        ? username
                        : 'User');
              final photoUrl = data['photoUrl'] as String?;
              final isOnline = isUserOnline(data);

              return PressScale(
                child: GestureDetector(
                  onTap: () async {
                    final convId = await ref
                        .read(chatRepositoryProvider)
                        .ensureDirectConversation(
                          firstUid: currentUid,
                          secondUid: uid,
                        );
                    if (!context.mounted) return;
                    context.push(
                      '/messaging/chat/$convId',
                      extra: {
                        'targetUid': uid,
                        'targetName': label,
                        'targetPhotoUrl': photoUrl,
                      },
                    );
                  },
                  child: SizedBox(
                    width: 64,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            AvatarWidget(
                              photoUrl: photoUrl,
                              name: label,
                              radius: 26,
                              isOnline: isOnline,
                            ),
                            // The LivePulseIndicator is already handled by AvatarWidget when isOnline is true
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: isOnline
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: cs.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
                ),
              ),
              const Divider(height: 1),
            ],
          );
        },
      );
  }
}
