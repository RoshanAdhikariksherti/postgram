import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/utils/constants.dart';
import 'package:postgram/core/widgets/app_scaffold.dart';
import 'package:postgram/core/widgets/loading_indicator.dart';
import 'package:postgram/features/sessions_management/cubits/sessions_cubit.dart';
import 'package:postgram/features/sessions_management/models/session_model.dart';
import 'package:postgram/features/sessions_management/widgets/session_app_bar.dart';

/// Sessions Statistics Screen - Show session statistics and analytics
class SessionsStatisticsScreen extends StatefulWidget {
  const SessionsStatisticsScreen({super.key});

  static const String routeName = '/settings/sessions/statistics';

  @override
  State<SessionsStatisticsScreen> createState() =>
      _SessionsStatisticsScreenState();
}

class _SessionsStatisticsScreenState extends State<SessionsStatisticsScreen> {
  final _cubit = SessionsCubit();
  SessionStatistics? _statistics;

  @override
  void initState() {
    super.initState();
    _loadStatistics();
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _loadStatistics() async {
    _statistics = await _cubit.getStatistics();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => _cubit,
      child: AppScaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: const SessionsAppBar(
            showBackButton: true,
            title: 'Session Statistics',
          ),
          body: _statistics == null
              ? const PostgramLoadingIndicator()
              : _buildContent(),
        ),
      ),
    );
  }

  Widget _buildContent() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Summary Cards
            _buildSummaryRow(),
            const SizedBox(height: AppSpacing.lg),

            // Charts Section
            _buildChartsSection(),
            const SizedBox(height: AppSpacing.lg),

            // Device Type Distribution
            _buildDeviceTypeSection(),
            const SizedBox(height: AppSpacing.lg),

            // Platform Distribution
            _buildPlatformSection(),
            const SizedBox(height: AppSpacing.lg),

            // Timeline
            _buildTimelineSection(),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryRow() {
    return Row(
      children: [
        Expanded(
          child: _buildSummaryCard(
            title: 'Total Sessions',
            value: _statistics!.totalSessions.toString(),
            icon: Icons.device_unknown,
            color: context.palette.info,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _buildSummaryCard(
            title: 'Active',
            value: _statistics!.activeSessions.toString(),
            icon: Icons.check_circle,
            color: context.palette.positive,
          ),
        ),
      ],
    );
  }

  Widget _buildSummaryCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Card(
      elevation: 0,
      color: color.withValues(alpha: 0.1),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: AppSpacing.sm),
            Text(
              value,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              title,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).disabledColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChartsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Session Overview',
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: AppSpacing.md),

        // Summary statistics
        Row(
          children: [
            Expanded(
              child: _buildStatCard(
                title: 'Trusted Sessions',
                value: _statistics!.trustedSessions.toString(),
                icon: Icons.security,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _buildStatCard(
                title: 'Expired Sessions',
                value: _statistics!.expiredSessions.toString(),
                icon: Icons.timer_off,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),

        // Newest session
        if (_statistics!.newestSession != null)
          _buildStatCard(
            title: 'Newest Session',
            value: _formatDate(_statistics!.newestSession!),
            icon: Icons.new_releases,
          ),

        const SizedBox(height: AppSpacing.sm),

        // Oldest active session
        if (_statistics!.oldestActiveSession != null)
          _buildStatCard(
            title: 'Oldest Active Session',
            value: _formatDate(_statistics!.oldestActiveSession!),
            icon: Icons.history,
          ),
      ],
    );
  }

  Widget _buildStatCard({
    required String title,
    required String value,
    required IconData icon,
  }) {
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            Icon(icon, color: Theme.of(context).colorScheme.primary, size: 20),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(value, style: Theme.of(context).textTheme.titleMedium),
                  Text(
                    title,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).disabledColor,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDeviceTypeSection() {
    final deviceCounts = _statistics!.deviceTypeCounts;

    if (deviceCounts.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Devices by Type',
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: AppSpacing.md),
        ...deviceCounts.map((count) => _buildDeviceTypeItem(count)).toList(),
      ],
    );
  }

  Widget _buildDeviceTypeItem(DeviceTypeCount count) {
    final percentage =
        '${_statistics!.totalSessions > 0 ? (count.count / _statistics!.totalSessions * 100).toStringAsFixed(1) : '0'}%';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: [
          Icon(_getDeviceTypeIcon(count.type), size: 20),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              _getDeviceTypeName(count.type),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(
            '${count.count} sessions',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(
            percentage,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).disabledColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlatformSection() {
    final platformCounts = _statistics!.platformCounts;

    if (platformCounts.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Sessions by Platform',
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: AppSpacing.md),
        ...platformCounts.map((count) => _buildPlatformItem(count)).toList(),
      ],
    );
  }

  Widget _buildPlatformItem(PlatformCount count) {
    final percentage =
        '${_statistics!.totalSessions > 0 ? (count.count / _statistics!.totalSessions * 100).toStringAsFixed(1) : '0'}%';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: [
          Icon(_getPlatformIcon(count.platform), size: 20),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              _getPlatformName(count.platform),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(
            '${count.count} sessions',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(
            percentage,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).disabledColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimelineSection() {
    // This would typically show a chart or timeline
    // For now, we'll show a simple list of sessions by date

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Session Timeline',
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Sessions are created and expire over time. '
          'Use the session list to see detailed information about each session.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).disabledColor,
          ),
        ),
      ],
    );
  }

  IconData _getDeviceTypeIcon(DeviceType type) {
    switch (type) {
      case DeviceType.mobile:
        return Icons.phone_iphone;
      case DeviceType.tablet:
        return Icons.tablet;
      case DeviceType.desktop:
        return Icons.desktop_windows;
      case DeviceType.web:
        return Icons.language;
      case DeviceType.unknown:
        return Icons.device_unknown;
    }
  }

  String _getDeviceTypeName(DeviceType type) {
    switch (type) {
      case DeviceType.mobile:
        return 'Mobile';
      case DeviceType.tablet:
        return 'Tablet';
      case DeviceType.desktop:
        return 'Desktop';
      case DeviceType.web:
        return 'Web';
      case DeviceType.unknown:
        return 'Unknown';
    }
  }

  IconData _getPlatformIcon(SessionPlatform platform) {
    switch (platform) {
      case SessionPlatform.android:
        return Icons.android;
      case SessionPlatform.ios:
        return Icons.phone_iphone;
      case SessionPlatform.web:
        return Icons.language;
      case SessionPlatform.windows:
        return Icons.desktop_windows;
      case SessionPlatform.macos:
        return Icons.desktop_mac;
      case SessionPlatform.linux:
        return Icons.computer;
      case SessionPlatform.unknown:
        return Icons.help;
    }
  }

  String _getPlatformName(SessionPlatform platform) {
    switch (platform) {
      case SessionPlatform.android:
        return 'Android';
      case SessionPlatform.ios:
        return 'iOS';
      case SessionPlatform.web:
        return 'Web';
      case SessionPlatform.windows:
        return 'Windows';
      case SessionPlatform.macos:
        return 'macOS';
      case SessionPlatform.linux:
        return 'Linux';
      case SessionPlatform.unknown:
        return 'Unknown';
    }
  }

  String _formatDate(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')} '
        '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}:${date.second.toString().padLeft(2, '0')}';
  }
}
