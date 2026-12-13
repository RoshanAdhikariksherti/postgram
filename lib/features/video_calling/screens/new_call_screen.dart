import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/services/permissions/app_permissions_service.dart';
import 'package:postgram/features/calls/models/call_model.dart';
import 'package:postgram/features/calls/repositories/call_repository.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';
import 'package:postgram/shared/models/user_profile.dart';

class NewCallScreen extends ConsumerStatefulWidget {
  const NewCallScreen({super.key, this.isVideo = true});
  final bool isVideo;
  @override
  ConsumerState<NewCallScreen> createState() => _NewCallScreenState();
}

class _NewCallScreenState extends ConsumerState<NewCallScreen> {
  List<UserProfile> _callableUsers = [];
  List<UserProfile> _users = [];
  bool _loading = true;
  String? _error;
  String _searchQuery = '';
  String? _startingUid;
  late bool _isVideo;

  @override
  void initState() {
    super.initState();
    _isVideo = widget.isVideo;
    _loadContacts();
  }

  Future<void> _loadContacts() async {
    try {
      final users = await ref
          .read(profileRepositoryProvider)
          .getCallEligibleUsers();
      final currentUid = FirebaseAuth.instance.currentUser?.uid;
      if (!mounted) return;
      setState(() {
        _callableUsers = users
            .where((user) => user.uid != currentUid)
            .toList(growable: false);
        _users = _filterContacts(_searchQuery);
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Could not load Postgram accounts.';
          _loading = false;
        });
      }
    }
  }

  List<UserProfile> _filterContacts(String query) {
    final normalizedQuery = query.trim().toLowerCase();
    if (normalizedQuery.isEmpty) return _callableUsers;
    return _callableUsers
        .where(
          (user) =>
              user.displayName.toLowerCase().contains(normalizedQuery) ||
              user.username.toLowerCase().contains(normalizedQuery),
        )
        .toList(growable: false);
  }

  void _search(String query) {
    setState(() {
      _searchQuery = query;
      _users = _filterContacts(query);
    });
  }

  Future<void> _startCall(UserProfile user) async {
    if (_startingUid != null) return;
    final permitted =
        await AppPermissionsService.ensureCallPermissions(isVideo: _isVideo);
    if (!permitted) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isVideo
                ? 'Camera and microphone permissions are required for video calls.'
                : 'Microphone permission is required for audio calls.',
          ),
        ),
      );
      return;
    }
    setState(() => _startingUid = user.uid);
    try {
      final callId = await ref
          .read(callRepositoryProvider)
          .startCall(
            calleeUid: user.uid,
            calleeName: user.displayName,
            calleePhoto: user.photoUrl,
            type: _isVideo ? CallType.video : CallType.voice,
          );
      if (!mounted) return;
      context.push(
        '/call/${Uri.encodeComponent(callId)}',
        extra: {
          'targetUid': user.uid,
          'targetName': user.displayName,
          'targetPhotoUrl': user.photoUrl,
          'isVideo': _isVideo,
        },
      );
    } catch (error) {
      debugPrint('Could not start call: $error');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is StateError
                ? error.message.toString()
                : 'Could not start the call. Check call permissions and try again.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _startingUid = null);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: AppBarTitleWithLogo(
        child: Text(_isVideo ? 'New video call' : 'New audio call'),
      ),
    ),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Row(
            children: [
              Expanded(child: _callModeButton(video: false)),
              const SizedBox(width: 10),
              Expanded(child: _callModeButton(video: true)),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Call any Postgram account with audio or video.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search Postgram accounts',
            ),
            onChanged: _search,
          ),
        ),
        if (_loading) const LinearProgressIndicator(),
        Expanded(
          child: _users.isEmpty && !_loading
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      _error ??
                          (_searchQuery.trim().isEmpty
                              ? 'No other Postgram accounts found.'
                              : 'No accounts match your search.'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : ListView.builder(
                  itemCount: _users.length,
                  itemBuilder: (context, index) {
                    final user = _users[index];
                    return ListTile(
                      leading: CircleAvatar(
                        child: Text(
                          user.displayName.isEmpty ? '?' : user.displayName[0],
                        ),
                      ),
                      title: Text(user.displayName),
                      subtitle: const Text('Postgram account'),
                      trailing: _startingUid == user.uid
                          ? const SizedBox.square(
                              dimension: 22,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Icon(_isVideo ? Icons.videocam : Icons.call),
                      onTap: _startingUid == null
                          ? () => _startCall(user)
                          : null,
                    );
                  },
                ),
        ),
      ],
    ),
  );

  Widget _callModeButton({required bool video}) {
    final selected = _isVideo == video;
    final label = video ? 'Video call' : 'Audio call';
    final icon = video ? Icons.videocam_rounded : Icons.call_rounded;
    final onPressed = () => setState(() => _isVideo = video);

    return SizedBox(
      width: double.infinity,
      child: selected
          ? FilledButton.icon(
              onPressed: onPressed,
              icon: Icon(icon, size: 18),
              label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
            )
          : OutlinedButton.icon(
              onPressed: onPressed,
              icon: Icon(icon, size: 18),
              label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
    );
  }
}
