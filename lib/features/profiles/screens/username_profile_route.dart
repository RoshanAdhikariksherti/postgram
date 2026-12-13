import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/features/profiles/screens/profile_screen.dart';

/// Resolves a username to its user id and shows the profile.
///
/// Mentions inside a post link to `/u/<username>`, because a mention stores the
/// username and not the user id.
class UsernameProfileRoute extends ConsumerStatefulWidget {
  const UsernameProfileRoute({super.key, required this.username});

  final String username;

  @override
  ConsumerState<UsernameProfileRoute> createState() =>
      _UsernameProfileRouteState();
}

class _UsernameProfileRouteState extends ConsumerState<UsernameProfileRoute> {
  String? _uid;
  bool _notFound = false;

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  Future<void> _resolve() async {
    final username = widget.username.trim().toLowerCase();
    if (username.isEmpty) {
      setState(() => _notFound = true);
      return;
    }
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('usernames')
          .doc(username)
          .get();
      final uid = snapshot.data()?['uid'] as String?;
      if (!mounted) return;
      setState(() {
        _uid = uid;
        _notFound = uid == null || uid.isEmpty;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _notFound = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_notFound) {
      return Scaffold(
        appBar: AppBar(title: AppBarTitleWithLogo(child: const Text('Profile'))),
        body: const Center(
          child: Text('This account could not be found.'),
        ),
      );
    }
    if (_uid == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    return ProfileScreen(uid: _uid!);
  }
}
