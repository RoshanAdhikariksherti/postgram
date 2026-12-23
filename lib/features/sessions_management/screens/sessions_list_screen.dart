import 'package:postgram/core/theme/design_tokens.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/sessions_management/repositories/sessions_repository.dart';
import 'package:postgram/core/utils/constants.dart';
import 'package:postgram/core/widgets/app_scaffold.dart';
import 'package:postgram/core/widgets/loading_indicator.dart';
import 'package:postgram/core/design_system/components/empty_states.dart';
import 'package:postgram/features/sessions_management/cubits/sessions_cubit.dart';
import 'package:postgram/features/sessions_management/models/session_model.dart';
import 'package:postgram/features/sessions_management/widgets/session_app_bar.dart';
import 'package:postgram/features/sessions_management/widgets/session_card.dart';
import 'package:postgram/features/sessions_management/widgets/sessions_filter_chips.dart';

/// Sessions List Screen - Main screen for managing sessions
class SessionsListScreen extends StatefulWidget {
  const SessionsListScreen({super.key});

  static const String routeName = '/settings/sessions';

  @override
  State<SessionsListScreen> createState() => _SessionsListScreenState();
}

class _SessionsListScreenState extends State<SessionsListScreen> {
  final _cubit = SessionsCubit();

  SessionFilter _currentFilter = const SessionFilter(showActiveOnly: true);
  SessionSortBy _currentSort = SessionSortBy.lastActiveAt;
  bool _sortDescending = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _loadData() async {
    try {
      await SessionsRepository().ensureCurrentDeviceSession();
    } catch (_) {
      // Non-fatal; still load existing sessions.
    }
    await _cubit.loadSessionsByFilter(_currentFilter);
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => _cubit,
      child: AppScaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: SessionsAppBar(
            showBackButton: true,
            title: 'Devices',
            actions: [
              IconButton(
                tooltip: 'Session settings',
                icon: const Icon(Icons.settings_outlined),
                onPressed: () => context.push('/settings/sessions/settings'),
              ),
            ],
          ),
          body: BlocConsumer<SessionsCubit, SessionsState>(
            listener: (context, state) {
              if (state is SessionsError) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text(state.message)));
              }

              if (state is SessionsSignOutRequired) {
                AuthRepository(FirebaseAuth.instance).signOut().whenComplete(
                  () {
                    if (context.mounted) context.go('/login');
                  },
                );
              }
            },
            builder: (context, state) {
              if (state is SessionsInitial || state is SessionsLoading) {
                return const PostgramLoadingIndicator();
              }

              if (state is SessionsError) {
                return PostgramErrorState(
                  message: state.message,
                  onRetry: _loadData,
                );
              }

              if (state is SessionsLoaded) {
                return _buildContent(state);
              }

              return const PostgramEmptyState(
                icon: Icons.device_unknown,
                title: 'No Sessions',
                message: 'You have no active sessions',
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildContent(SessionsLoaded state) {
    final sessions = _applySort(state.sessions);

    return RefreshIndicator(
      onRefresh: _loadData,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          children: [
            _buildDeviceOverview(state),

            const SizedBox(height: AppSpacing.md),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Active Devices',
                      style: Theme.of(
                        context,
                      ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),
                  Text(
                    '${state.statistics?.activeSessions ?? state.sessions.length} records',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).disabledColor,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: AppSpacing.sm),

            // Filter Chips
            SessionsFilterChips(
              selectedFilter: _currentFilter,
              selectedSort: _currentSort,
              sortDescending: _sortDescending,
              onFilterChanged: (filter) => _applyFilter(filter),
              onSortChanged: (sort, descending) => _applySortBy(sort, descending),
            ),

            const SizedBox(height: AppSpacing.md),

            // Sessions List
            _buildSessionsList(sessions, state.currentSession),

            // Bottom Actions
            _buildBottomActions(state),
          ],
        ),
      ),
    );
  }

  Widget _buildDeviceOverview(SessionsLoaded state) {
    final activeCount =
        state.statistics?.activeSessions ?? state.sessions.length;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: Theme.of(
                context,
              ).colorScheme.primary.withValues(alpha: 0.12),
              child: Icon(
                Icons.shield_outlined,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$activeCount active session record${activeCount == 1 ? '' : 's'}',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'These are Postgram app records. Ending a remote record does not sign that device out of Firebase Auth.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<SessionModel> _applySort(List<SessionModel> sessions) {
    return sessions.sortedBy(_currentSort, descending: _sortDescending);
  }

  void _applyFilter(SessionFilter filter) {
    setState(() {
      _currentFilter = filter;
    });
    _cubit.loadSessionsByFilter(filter);
  }

  void _applySortBy(SessionSortBy sort, bool descending) {
    setState(() {
      _currentSort = sort;
      _sortDescending = descending;
    });
    // Re-sort without reloading
    _cubit.loadSessionsByFilter(_currentFilter);
  }

  Widget _buildSessionsList(
    List<SessionModel> sessions,
    SessionModel? currentSession,
  ) {
    if (sessions.isEmpty) {
      return const PostgramEmptyState(
        icon: Icons.device_unknown,
        title: 'No Sessions Found',
        message: 'No sessions match the current filter',
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      itemCount: sessions.length,
      separatorBuilder: (context, index) =>
          const SizedBox(height: AppSpacing.sm),
      itemBuilder: (context, index) {
        final session = sessions[index];
        final isCurrent = session.id == currentSession?.id;

        return SessionCard(
          session: session.copyWith(isCurrent: isCurrent),
          isCurrent: isCurrent,
          onTap: () => _onSessionTap(session.copyWith(isCurrent: isCurrent)),
          onRevoke: () =>
              _onRevokeSession(session.copyWith(isCurrent: isCurrent)),
          onRename: () => _renameSession(session),
        );
      },
    );
  }

  void _onSessionTap(SessionModel session) {
    context.push('/settings/sessions/detail', extra: session);
  }

  Future<void> _renameSession(SessionModel session) async {
    final controller = TextEditingController(text: session.deviceName);
    final newName = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Rename device record'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 40,
          decoration: const InputDecoration(labelText: 'Device name'),
          textCapitalization: TextCapitalization.words,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    final trimmedName = newName?.trim() ?? '';
    if (trimmedName.isEmpty || trimmedName == session.deviceName || !mounted) {
      return;
    }
    try {
      await _cubit.updateSession(session.copyWith(deviceName: trimmedName));
      if (mounted) await _cubit.loadSessionsByFilter(_currentFilter);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not rename device record: $error')),
        );
      }
    }
  }

  void _onRevokeSession(SessionModel session) {
    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Mark Session Record Ended'),
          content: Text(
            session.isCurrent
                ? 'Use Sign Out to end the Firebase Auth session on this device.'
                : 'This ends the app record only. The remote device may remain signed in.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            if (!session.isCurrent)
              FilledButton(
                onPressed: () async {
                  Navigator.of(context).pop();
                  await _cubit.revokeSession(session.id);
                },
                style: FilledButton.styleFrom(
                  backgroundColor: context.palette.negative,
                  foregroundColor: context.palette.onBrand,
                ),
                child: const Text('Mark Ended'),
              ),
          ],
        );
      },
    );
  }

  Widget _buildBottomActions(SessionsLoaded state) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        children: [
          FilledButton(
            onPressed: () => _showSignOutOptions(state),
            style: FilledButton.styleFrom(
              backgroundColor: context.palette.negative,
              foregroundColor: context.palette.onBrand,
            ),
            child: const Text('End Other Session Records'),
          ),
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton(
            onPressed: () => _showSessionManagementOptions(state),
            child: const Text('Session Management Options'),
          ),
        ],
      ),
    );
  }

  void _showSignOutOptions(SessionsLoaded state) {
    showModalBottomSheet<void>(
      context: context,
      builder: (BuildContext context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Icon(
                  Icons.device_unknown,
                  color: context.palette.negative,
                ),
                title: const Text('Sign Out from This Device'),
                subtitle: const Text('End this session only'),
                onTap: () {
                  Navigator.of(context).pop();
                  _showSignOutConfirmation(state.currentSession);
                },
              ),
              ListTile(
                leading: Icon(
                  Icons.devices_other,
                  color: context.palette.negative,
                ),
                title: const Text('End Other Session Records'),
                subtitle: const Text('Remote devices may remain signed in'),
                onTap: () {
                  Navigator.of(context).pop();
                  _showSignOutFromOthersConfirmation();
                },
              ),
              ListTile(
                leading: Icon(Icons.logout, color: context.palette.negative),
                title: const Text('End All Session Records'),
                subtitle: const Text('Then sign out on this device'),
                onTap: () {
                  Navigator.of(context).pop();
                  _showSignOutFromAllConfirmation();
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              ListTile(
                leading: const Icon(Icons.cancel),
                title: const Text('Cancel'),
                onTap: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showSignOutConfirmation(SessionModel? session) {
    if (session == null) return;

    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Sign Out'),
          content: const Text(
            'Are you sure you want to sign out from this device? '
            'You will need to sign in again.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final router = GoRouter.of(context);
                final messenger = ScaffoldMessenger.of(context);
                Navigator.of(context).pop();
                try {
                  await AuthRepository(null).signOut();
                  router.go('/login');
                } catch (error) {
                  messenger.showSnackBar(
                    SnackBar(content: Text('Could not sign out: $error')),
                  );
                }
              },
              style: FilledButton.styleFrom(
                backgroundColor: context.palette.negative,
                foregroundColor: context.palette.onBrand,
              ),
              child: const Text('Sign Out'),
            ),
          ],
        );
      },
    );
  }

  void _showSignOutFromOthersConfirmation() {
    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('End Other Session Records'),
          content: const Text(
            'This marks other records ended in Postgram. Firebase Auth does not let this app force those remote devices to sign out.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                Navigator.of(context).pop();
                final currentSession = await _cubit.getCurrentSession();
                if (currentSession != null) {
                  await _cubit.revokeAllOtherSessions(currentSession.id);
                }
              },
              style: FilledButton.styleFrom(
                backgroundColor: context.palette.negative,
                foregroundColor: context.palette.onBrand,
              ),
              child: const Text('Mark Ended'),
            ),
          ],
        );
      },
    );
  }

  void _showSignOutFromAllConfirmation() {
    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('End All Session Records'),
          content: const Text(
            'This marks stored records ended and signs out this device. Other Firebase Auth devices may remain signed in.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                Navigator.of(context).pop();
                await _cubit.signOutFromAllDevices();
              },
              style: FilledButton.styleFrom(
                backgroundColor: context.palette.negative,
                foregroundColor: context.palette.onBrand,
              ),
              child: const Text('End Records and Sign Out Here'),
            ),
          ],
        );
      },
    );
  }

  void _showSessionManagementOptions(SessionsLoaded state) {
    showModalBottomSheet<void>(
      context: context,
      builder: (BuildContext context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.info),
                title: const Text('Session Statistics'),
                onTap: () {
                  Navigator.of(context).pop();
                  context.push('/settings/sessions/statistics');
                },
              ),
              const ListTile(
                leading: Icon(Icons.device_unknown),
                title: Text('Active Devices'),
                subtitle: Text('Already shown on this screen'),
              ),
              ListTile(
                leading: const Icon(Icons.settings),
                title: const Text('Session Settings'),
                onTap: () {
                  Navigator.of(context).pop();
                  context.push('/settings/sessions/settings');
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              ListTile(
                leading: const Icon(Icons.cancel),
                title: const Text('Cancel'),
                onTap: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        );
      },
    );
  }
}
