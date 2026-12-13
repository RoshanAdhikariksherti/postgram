import 'package:flutter/material.dart';
import 'package:postgram/core/utils/constants.dart';
import 'package:postgram/features/two_factor_auth/models/two_factor_auth_model.dart';

/// Status card showing 2FA state
class TwoFactorStatusCard extends StatelessWidget {
  final TwoFactorAuthModel twoFactor;

  const TwoFactorStatusCard({super.key, required this.twoFactor});

  @override
  Widget build(BuildContext context) {
    final statusColor = twoFactor.enabled ? Colors.green : Colors.grey;
    final statusIcon = twoFactor.enabled ? Icons.check_circle : Icons.cancel;
    final statusText = twoFactor.enabled ? 'Enabled' : 'Disabled';

    return Card(
      margin: const EdgeInsets.all(AppSpacing.md),
      elevation: 0,
      color: statusColor.withValues(alpha: 0.1),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(statusIcon, color: statusColor, size: 24),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  'Two-Factor Authentication',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const Spacer(),
                Chip(
                  label: Text(
                    statusText,
                    style: TextStyle(color: statusColor),
                  ),
                  backgroundColor: statusColor.withValues(alpha: 0.2),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              twoFactor.method.methodDescription,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).disabledColor,
                  ),
            ),
            const SizedBox(height: AppSpacing.md),
            if (twoFactor.enabled) ...[
              Row(
                children: [
                  Icon(Icons.key, color: Theme.of(context).disabledColor),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    'Backup Codes: ${twoFactor.remainingBackupCodeCount} remaining',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Icon(Icons.calendar_today,
                      color: Theme.of(context).disabledColor),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    'Enabled: ${_formatDate(twoFactor.enabledAt)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime? date) {
    if (date == null) return 'Unknown';
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }
}

/// Status indicator for backup codes
class BackupCodesStatusIndicator extends StatelessWidget {
  final int totalCodes;
  final int usedCodes;

  const BackupCodesStatusIndicator({
    super.key,
    required this.totalCodes,
    required this.usedCodes,
  });

  @override
  Widget build(BuildContext context) {
    final remaining = totalCodes - usedCodes;
    final percentage = (remaining / totalCodes) * 100;
    final status = remaining == 0
        ? BackupCodeStatus.critical
        : remaining <= totalCodes / 2
            ? BackupCodeStatus.warning
            : BackupCodeStatus.good;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Backup Codes',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const Spacer(),
            Chip(
              label: Text('$remaining/$totalCodes remaining'),
              backgroundColor: status.color.withValues(alpha: 0.2),
              labelStyle: TextStyle(color: status.color),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        LinearProgressIndicator(
          value: percentage / 100,
          backgroundColor: Colors.grey[200],
          valueColor: AlwaysStoppedAnimation<Color>(status.color),
          minHeight: 4,
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          _getStatusMessage(status),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).disabledColor,
              ),
        ),
      ],
    );
  }

  String _getStatusMessage(BackupCodeStatus status) {
    switch (status) {
      case BackupCodeStatus.good:
        return 'Plenty of codes remaining';
      case BackupCodeStatus.warning:
        return 'Consider generating new codes soon';
      case BackupCodeStatus.critical:
        return 'No codes remaining - regenerate now!';
    }
  }
}

/// Method selection card
class TwoFactorMethodCard extends StatelessWidget {
  final TwoFactorMethod method;
  final bool isSelected;
  final VoidCallback onTap;

  const TwoFactorMethodCard({
    super.key,
    required this.method,
    this.isSelected = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: isSelected
          ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.1)
          : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isSelected
              ? Theme.of(context).colorScheme.primary
              : Colors.transparent,
          width: 2,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              Icon(method.methodIcon,
                  size: 32, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      method.methodDisplayName,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      method.methodDescription,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).disabledColor,
                          ),
                    ),
                  ],
                ),
              ),
              if (isSelected)
                Icon(
                  Icons.check_circle,
                  color: Theme.of(context).colorScheme.primary,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Backup code display card
class BackupCodeCard extends StatelessWidget {
  final String code;
  final int index;
  final bool isUsed;

  const BackupCodeCard({
    super.key,
    required this.code,
    required this.index,
    this.isUsed = false,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      elevation: 0,
      color: isUsed ? Colors.grey[100] : null,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            Text(
              '${index + 1}.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).disabledColor,
                  ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: SelectableText(
                code,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.bold,
                      decoration: isUsed ? TextDecoration.lineThrough : null,
                      color: isUsed ? Theme.of(context).disabledColor : null,
                    ),
              ),
            ),
            if (isUsed) const Icon(Icons.check, color: Colors.green, size: 16),
          ],
        ),
      ),
    );
  }
}
