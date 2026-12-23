import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/avatar_widget.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/messaging/repositories/chat_repository.dart';
import 'package:postgram/features/presence/services/presence_service.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';
import 'package:postgram/features/stories/services/story_chat_message.dart';
import 'package:postgram/shared/models/story_model.dart';
import 'package:postgram/shared/models/user_profile.dart';

class NewChatScreen extends ConsumerStatefulWidget {
  const NewChatScreen({
    super.key,
    this.storyToShare,
    this.targetUid = '',
    this.targetName = 'Chat',
    this.targetPhotoUrl,
  });

  final StoryModel? storyToShare;
  final String targetUid;
  final String targetName;
  final String? targetPhotoUrl;

  @override
  ConsumerState<NewChatScreen> createState() => _NewChatScreenState();
}

class _NewChatScreenState extends ConsumerState<NewChatScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<UserProfile> _searchResults = [];
  Future<List<UserProfile>>? _suggestedUsersFuture;
  Timer? _searchDebounce;
  int _searchRequestId = 0;
  String? _searchError;
  bool _isSearching = false;

  @override
  void initState() {
    super.initState();
    _suggestedUsersFuture = ref
        .read(profileRepositoryProvider)
        .getSuggestedUsers(limit: 10);
    // When a caller (e.g. a profile's "Message" button) already knows the
    // recipient, skip the picker and open that direct conversation directly.
    if (widget.targetUid.isNotEmpty && widget.storyToShare == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _autoOpenTarget());
    }
  }

  void _autoOpenTarget() {
    if (!mounted) return;
    final chatRepository = ref.read(chatRepositoryProvider);
    final currentUser = ref.read(authRepositoryProvider).currentUser;
    if (currentUser == null) return;
    final conversationId = chatRepository.getConversationId(
      currentUser.uid,
      widget.targetUid,
    );
    context.pushReplacement(
      '/messaging/chat/$conversationId',
      extra: {
        'targetUid': widget.targetUid,
        'targetName': widget.targetName,
        'targetPhotoUrl': widget.targetPhotoUrl,
      },
    );
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _searchUsers(String query) {
    _searchDebounce?.cancel();
    final requestId = ++_searchRequestId;
    final normalizedQuery = query.trim();
    if (normalizedQuery.isEmpty) {
      setState(() {
        _searchResults = [];
        _isSearching = false;
        _searchError = null;
      });
      return;
    }

    setState(() {
      _isSearching = true;
      _searchError = null;
    });
    _searchDebounce = Timer(const Duration(milliseconds: 280), () async {
      try {
        final results = await ref
            .read(profileRepositoryProvider)
            .searchUsers(normalizedQuery);
        if (!mounted || requestId != _searchRequestId) return;
        setState(() {
          _searchResults = results;
          _isSearching = false;
        });
      } catch (_) {
        if (!mounted || requestId != _searchRequestId) return;
        setState(() {
          _searchResults = [];
          _isSearching = false;
          _searchError = 'Search failed. Check your connection and retry.';
        });
      }
    });
  }

  void _reloadSuggestedUsers() {
    setState(() {
      _suggestedUsersFuture = ref
          .read(profileRepositoryProvider)
          .getSuggestedUsers(limit: 10);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final hasSearchQuery = _searchController.text.trim().isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _searchController,
          decoration: const InputDecoration(
            hintText: 'Search users...',
            border: InputBorder.none,
            prefixIcon: Icon(Icons.search_rounded),
            contentPadding: EdgeInsets.symmetric(vertical: DesignTokens.space2),
          ),
          onChanged: _searchUsers,
        ),
        actions: [
          TextButton(
            onPressed: () => context.pop(),
            child: Text(
              'Cancel',
              style: theme.textTheme.bodyLarge?.copyWith(color: cs.primary),
            ),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(DesignTokens.space3),
            child: Text(
              hasSearchQuery ? 'Search results' : 'Suggested users',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: hasSearchQuery
                ? _buildSearchResults(context, theme, cs)
                : FutureBuilder<List<UserProfile>>(
                    future: _suggestedUsersFuture,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }

                      if (snapshot.hasError) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.all(DesignTokens.space4),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Suggested users could not be loaded.',
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: DesignTokens.space2),
                                TextButton(
                                  onPressed: _reloadSuggestedUsers,
                                  child: const Text('Retry'),
                                ),
                              ],
                            ),
                          ),
                        );
                      }

                      final suggestedUsers = snapshot.data ?? [];
                      if (suggestedUsers.isEmpty) {
                        return Center(
                          child: Text(
                            'No suggested users found',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        );
                      }

                      // Sort: online users first using live presence data
                      return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                        stream: FirebaseFirestore.instance
                            .collection('users')
                            .where(
                              FieldPath.documentId,
                              whereIn: suggestedUsers
                                  .map((u) => u.uid)
                                  .toList(),
                            )
                            .snapshots(),
                        builder: (context, snap) {
                          final onlineUids = <String>{};
                          if (snap.hasData) {
                            for (final doc in snap.data!.docs) {
                              if (isUserOnline(doc.data())) {
                                onlineUids.add(doc.id);
                              }
                            }
                          }
                          final sortedUsers =
                              List<UserProfile>.from(suggestedUsers)
                                ..sort((a, b) {
                                  final aOnline = onlineUids.contains(a.uid)
                                      ? 1
                                      : 0;
                                  final bOnline = onlineUids.contains(b.uid)
                                      ? 1
                                      : 0;
                                  return bOnline.compareTo(aOnline);
                                });

                          return ListView.builder(
                            padding: const EdgeInsets.symmetric(
                              vertical: DesignTokens.space2,
                            ),
                            itemCount: sortedUsers.length,
                            itemBuilder: (context, index) =>
                                _buildUserItem(context, sortedUsers[index]),
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchResults(
    BuildContext context,
    ThemeData theme,
    ColorScheme colorScheme,
  ) {
    if (_isSearching) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_searchError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(DesignTokens.space4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _searchError!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: DesignTokens.space2),
              TextButton(
                onPressed: () => _searchUsers(_searchController.text),
                child: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
    }

    if (_searchResults.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(DesignTokens.space4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.person_search_rounded,
                size: 48,
                color: colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: DesignTokens.space3),
              Text(
                'No users found for “${_searchController.text.trim()}”',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Sort search results: online users first
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .where(
            FieldPath.documentId,
            whereIn: _searchResults.map((u) => u.uid).toList(),
          )
          .snapshots(),
      builder: (context, snap) {
        final onlineUids = <String>{};
        if (snap.hasData) {
          for (final doc in snap.data!.docs) {
            if (isUserOnline(doc.data())) {
              onlineUids.add(doc.id);
            }
          }
        }
        final sortedUsers = List<UserProfile>.from(_searchResults)
          ..sort((a, b) {
            final aOnline = onlineUids.contains(a.uid) ? 1 : 0;
            final bOnline = onlineUids.contains(b.uid) ? 1 : 0;
            return bOnline.compareTo(aOnline);
          });

        return ListView.builder(
          padding: const EdgeInsets.all(DesignTokens.space2),
          itemCount: sortedUsers.length,
          itemBuilder: (context, index) =>
              _buildUserItem(context, sortedUsers[index]),
        );
      },
    );
  }

  Widget _buildUserItem(BuildContext context, UserProfile user) {
    final currentUser = ref.read(authRepositoryProvider).currentUser;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    // Don't show current user in results
    if (user.uid == currentUser?.uid) {
      return const SizedBox.shrink();
    }

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .snapshots(),
      builder: (context, snap) {
        final isOnline = isUserOnline(snap.data?.data());
        return ListTile(
          leading: AvatarWidget(
            photoUrl: user.photoUrl,
            name: user.displayName,
            radius: 24,
            isOnline: isOnline,
          ),
          title: Text(
            user.displayName,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: Row(
            children: [
              Text(
                user.username,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
              ),
              if (isOnline) ...[
                const SizedBox(width: 6),
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: context.palette.positive,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ],
          ),
          trailing: const Icon(Icons.chevron_right_rounded),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: DesignTokens.space3,
            vertical: DesignTokens.space2,
          ),
          onTap: () => _openChat(user),
        );
      },
    );
  }

  Future<void> _openChat(UserProfile recipient) async {
    final chatRepository = ref.read(chatRepositoryProvider);
    final currentUser = ref.read(authRepositoryProvider).currentUser;
    if (currentUser == null) return;

    final conversationId = chatRepository.getConversationId(
      currentUser.uid,
      recipient.uid,
    );
    final story = widget.storyToShare;
    if (story != null) {
      try {
        await chatRepository.ensureDirectConversation(
          firstUid: currentUser.uid,
          secondUid: recipient.uid,
        );
        await chatRepository.sendMessage(
          conversationId: conversationId,
          recipientUid: recipient.uid,
          message: createStoryChatMessage(
            sender: currentUser,
            story: story,
            conversationId: conversationId,
            content: 'Shared a story',
          ),
        );
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Story could not be shared.')),
          );
        }
        return;
      }
    }

    if (!mounted) return;
    context.pushReplacement(
      '/messaging/chat/$conversationId',
      extra: {
        'targetUid': recipient.uid,
        'targetName': recipient.displayName,
        'targetPhotoUrl': recipient.photoUrl,
      },
    );
  }
}
