import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/discovery/repositories/contact_sync_repository.dart';
import 'package:postgram/shared/models/user_profile.dart';

class ContactMatchesScreen extends StatefulWidget {
  const ContactMatchesScreen({super.key});

  @override
  State<ContactMatchesScreen> createState() => _ContactMatchesScreenState();
}

class _ContactMatchesScreenState extends State<ContactMatchesScreen> {
  final _repository = ContactSyncRepository();
  List<UserProfile> _matches = [];
  bool _isLoading = true;
  bool _isSyncing = false;
  bool _isConnected = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadSavedMatches();
  }

  Future<void> _loadSavedMatches() async {
    try {
      final results = await Future.wait([
        _repository.getSavedMatches(),
        _repository.isSyncEnabled(),
      ]);
      if (!mounted) return;
      setState(() {
        _matches = results[0] as List<UserProfile>;
        _isConnected = results[1] as bool;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Your contact matches could not be loaded. Try again.';
        _isLoading = false;
      });
    }
  }

  Future<void> _syncContacts() async {
    setState(() {
      _isSyncing = true;
      _error = null;
    });
    try {
      final matches = await _repository.syncContacts();
      if (!mounted) return;
      setState(() {
        _matches = matches;
        _isConnected = true;
      });
    } on ContactSyncException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
      if (error.openSettings) {
        await showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Contacts access is off'),
            content: Text(error.message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Not now'),
              ),
              TextButton(
                onPressed: () async {
                  Navigator.pop(dialogContext);
                  await FlutterContacts.permissions.openSettings();
                },
                child: const Text('Open settings'),
              ),
            ],
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Could not sync contacts. Check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _isSyncing = false);
    }
  }

  Future<void> _disconnect() async {
    try {
      await _repository.disconnect();
      if (!mounted) return;
      setState(() {
        _matches = [];
        _isConnected = false;
        _error = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Contact matches removed from your account.'),
        ),
      );
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not remove contact matches. Try again.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        title: AppBarTitleWithLogo(child: const Text('Find friends')),
        backgroundColor: colors.surface,
        foregroundColor: colors.textPrimary,
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadSavedMatches,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: colors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.contacts_rounded, size: 30),
                        const SizedBox(height: 12),
                        Text(
                          'Connect with people you know',
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Postgram reads contact phone numbers on this device and compares them with phone numbers on Postgram accounts. Contact names and numbers stay on your device. Only matching account IDs are saved to your private list. Call history is not accessed.',
                          style: TextStyle(
                            color: colors.textSecondary,
                            fontSize: 13,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: _isSyncing ? null : _syncContacts,
                            icon: _isSyncing
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.sync_rounded),
                            label: Text(
                              _isSyncing
                                  ? 'Checking contacts…'
                                  : _isConnected
                                  ? 'Sync again'
                                  : 'Sync contacts',
                            ),
                          ),
                        ),
                        if (_isConnected) ...[
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: TextButton(
                              onPressed: _disconnect,
                              child: const Text('Remove synced matches'),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!, style: TextStyle(color: colors.negative)),
                  ],
                  const SizedBox(height: 20),
                  Text(
                    _matches.isEmpty
                        ? (_isConnected
                              ? 'No matching accounts yet'
                              : 'Your matches will appear here')
                        : 'On Postgram (${_matches.length})',
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_matches.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      child: Text(
                        _isConnected
                            ? 'When someone in your contacts joins Postgram with a matching phone number, sync again to find them.'
                            : 'Sync is optional. You can use Postgram without granting contacts access.',
                        style: TextStyle(
                          color: colors.textSecondary,
                          fontSize: 13,
                          height: 1.5,
                        ),
                      ),
                    )
                  else
                    ..._matches.map(_matchTile),
                ],
              ),
            ),
    );
  }

  Widget _matchTile(UserProfile profile) {
    final colors = context.palette;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundImage: profile.photoUrl?.isNotEmpty == true
            ? NetworkImage(profile.photoUrl!)
            : null,
        child: profile.photoUrl?.isNotEmpty == true
            ? null
            : Text(
                profile.displayName.isNotEmpty
                    ? profile.displayName.characters.first.toUpperCase()
                    : '?',
              ),
      ),
      title: Text(
        profile.displayName,
        style: TextStyle(
          color: colors.textPrimary,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        profile.displayNameOrUsername,
        style: TextStyle(color: colors.textSecondary),
      ),
      trailing: Icon(Icons.chevron_right_rounded, color: colors.textMuted),
      onTap: () => context.push('/profile/${profile.uid}'),
    );
  }
}
