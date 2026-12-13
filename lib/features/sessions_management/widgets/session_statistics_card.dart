import 'package:postgram/core/theme/design_tokens.dart';
import 'package:flutter/material.dart';
import 'package:postgram/core/utils/constants.dart';
import 'package:postgram/features/sessions_management/models/session_model.dart';

/// Statistics card for sessions overview
class SessionStatisticsCard extends StatelessWidget {
  final SessionStatistics statistics;

  const SessionStatisticsCard({super.key, required this.statistics});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          children: [
            // Header
            Row(
              children: [
                Icon(
                  Icons.analytics,
                  color: Theme.of(context).colorScheme.primary,
                  size: 24,
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  'Session Overview',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),

            // Statistics grid
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 2,
              childAspectRatio: 2,
              crossAxisSpacing: AppSpacing.sm,
              mainAxisSpacing: AppSpacing.sm,
              children: [
                _buildStatItem(
                  context,
                  'Total Sessions',
                  statistics.totalSessions.toString(),
                  Icons.device_unknown,
                  context.palette.info,
                ),
                _buildStatItem(
                  context,
                  'Active',
                  statistics.activeSessions.toString(),
                  Icons.check_circle,
                  context.palette.positive,
                ),
                _buildStatItem(
                  context,
                  'Trusted',
                  statistics.trustedSessions.toString(),
                  Icons.security,
                  context.palette.brand,
                ),
                _buildStatItem(
                  context,
                  'Expired',
                  statistics.expiredSessions.toString(),
                  Icons.timer_off,
                  context.palette.caution,
                ),
              ],
            ),

            if (statistics.newestSession != null ||
                statistics.oldestActiveSession != null) ...[
              const SizedBox(height: AppSpacing.md),
              const Divider(height: 0),
              const SizedBox(height: AppSpacing.md),

              // Additional stats
              Row(
                children: [
                  if (statistics.newestSession != null)
                    Expanded(
                      child: _buildStatRow(
                        context,
                        Icons.new_releases,
                        'Newest Session',
                        _formatDate(statistics.newestSession!),
                      ),
                    ),
                  if (statistics.oldestActiveSession != null)
                    Expanded(
                      child: _buildStatRow(
                        context,
                        Icons.history,
                        'Oldest Active',
                        _formatDate(statistics.oldestActiveSession!),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem(
    BuildContext context,
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
    return Card(
      elevation: 0,
      color: color.withValues(alpha: 0.1),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 2),
            Text(
              value,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
            ),
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).disabledColor,
                  ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatRow(
      BuildContext context, IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: [
          Icon(icon, size: 16, color: Theme.of(context).disabledColor),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Text(
            value,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.primary,
                ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')} '
        '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}:${date.second.toString().padLeft(2, '0')}';
  }
}

/// Quick statistics bar
class SessionsQuickStats extends StatelessWidget {
  final int totalSessions;
  final int activeSessions;
  final int trustedSessions;
  final VoidCallback? onTap;

  const SessionsQuickStats({
    super.key,
    required this.totalSessions,
    required this.activeSessions,
    required this.trustedSessions,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildQuickStat(
                  context, 'Total', totalSessions, Icons.device_unknown),
              _buildQuickStat(context, 'Active', activeSessions,
                  Icons.check_circle, context.palette.positive),
              _buildQuickStat(context, 'Trusted', trustedSessions,
                  Icons.security, context.palette.brand),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuickStat(
    BuildContext context,
    String label,
    int value,
    IconData icon, [
    Color? color,
  ]) {
    return Column(
      children: [
        Icon(icon,
            size: 20, color: color ?? Theme.of(context).colorScheme.primary),
        const SizedBox(height: 2),
        Text(
          value.toString(),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).disabledColor,
              ),
        ),
      ],
    );
  }
}

/// Session status indicator
class SessionStatusIndicator extends StatelessWidget {
  final SessionModel session;
  final bool showLabel;

  const SessionStatusIndicator({
    super.key,
    required this.session,
    this.showLabel = true,
  });

  @override
  Widget build(BuildContext context) {
    final isExpired = session.expiresAt != null &&
        session.expiresAt!.isBefore(DateTime.now());

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          isExpired ? Icons.timer_off : Icons.timer,
          size: 16,
          color: isExpired ? context.palette.negative : context.palette.positive,
        ),
        if (showLabel) ...[
          const SizedBox(width: 4),
          Text(
            isExpired ? 'Expired' : 'Active',
            style: TextStyle(
              color: isExpired ? context.palette.negative : context.palette.positive,
              fontSize: 12,
            ),
          ),
        ],
      ],
    );
  }
}
