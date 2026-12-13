import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/widgets/postgram_ui_kit.dart';
import 'package:postgram/features/settings/providers/settings_providers.dart';
import 'package:postgram/features/settings/repositories/settings_repository.dart';
import 'package:postgram/features/sessions_management/repositories/sessions_repository.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// ============================================================================
/// DATA & STORAGE SUITE
/// ============================================================================
///
/// - [DataUsageScreen]        — real Cloudinary asset bytes per media folder
///   plus Firestore document counts.
/// - [StorageManagementScreen] — the real breakdown, a working "Clear Cache" and
///   "Sign out other sessions" that revoke real sessions.
/// ============================================================================

class DataUsageScreen extends ConsumerStatefulWidget {
  const DataUsageScreen({super.key});

  @override
  ConsumerState<DataUsageScreen> createState() => _DataUsageScreenState();
}

class _DataUsageScreenState extends ConsumerState<DataUsageScreen> {
  @override
  Widget build(BuildContext context) {
    final usage = ref.watch(storageUsageProvider);
    return Pk.page(
      context: context,
      title: 'Data Usage',
      children: [
        Text(
          'See how much data Postgram uses for your account.',
          style: TextStyle(
            color: context.palette.textSecondary,
            fontSize: 13,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 16),
        usage.when(
          loading: () => const SizedBox(
            height: 140,
            child: Center(child: CircularProgressIndicator(color: Pk.violet)),
          ),
          error: (error, _) => InfoNote(
            text: 'Could not measure your data usage: $error',
            icon: Icons.cloud_off_outlined,
          ),
          data: (report) => _UsageBody(report: report),
        ),
      ],
    );
  }
}

class _UsageBody extends ConsumerWidget {
  const _UsageBody({required this.report});

  final StorageUsageReport report;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final buckets = report.byBucket.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final maxBucket = buckets.isEmpty ? 1 : buckets.first.value;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PkCard(
          child: Column(
            children: [
              const Icon(Icons.cloud_queue_rounded, color: Pk.violet, size: 30),
              const SizedBox(height: 8),
              Text(
                report.formattedSize,
                style: TextStyle(
                  color: context.palette.textPrimary,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Total stored in Cloudinary',
                style: TextStyle(
                  color: context.palette.textSecondary,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  _pill(context, '${report.postCount}', 'Posts'),
                  _pill(context, '${report.commentCount}', 'Comments'),
                  _pill(context, '${report.likeCount}', 'Likes'),
                  _pill(context, '${report.bookmarkCount}', 'Bookmarks'),
                  _pill(context, '${report.mediaFileCount}', 'Media'),
                ],
              ),
            ],
          ),
        ),
        const SectionLabel('Storage by media folder'),
        if (buckets.isEmpty)
          const InfoNote(
            text: 'No Cloudinary files are stored for your account yet.',
            icon: Icons.folder_open_rounded,
          )
        else
          for (final bucket in buckets)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: PkCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            bucket.key,
                            style: TextStyle(
                              color: context.palette.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          StorageUsageReport.formatBytes(bucket.value),
                          style: const TextStyle(
                            color: Pk.violet,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: maxBucket == 0 ? 0 : bucket.value / maxBucket,
                        minHeight: 6,
                        backgroundColor: context.palette.brand.withValues(
                          alpha: 0.12,
                        ),
                        valueColor: const AlwaysStoppedAnimation(Pk.violet),
                      ),
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }

  static Widget _pill(BuildContext context, String value, String label) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: context.palette.brand.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: const TextStyle(
                color: Pk.violet,
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              label,
              style: TextStyle(
                color: context.palette.textSecondary,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
}

/// Storage management — the real breakdown plus working maintenance actions.
class StorageManagementScreen extends ConsumerStatefulWidget {
  const StorageManagementScreen({super.key});

  @override
  ConsumerState<StorageManagementScreen> createState() =>
      _StorageManagementScreenState();
}

class _StorageManagementScreenState
    extends ConsumerState<StorageManagementScreen> {
  final SessionsRepository _sessions = SessionsRepository();
  bool _clearing = false;
  bool _signingOut = false;
  String? _message;

  @override
  Widget build(BuildContext context) {
    final usage = ref.watch(storageUsageProvider);
    return Pk.page(
      context: context,
      title: 'Storage',
      children: [
        Text(
          'Review what takes up space and free it up when needed.',
          style: TextStyle(
            color: context.palette.textSecondary,
            fontSize: 13,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 16),
        usage.when(
          loading: () => const SizedBox(
            height: 120,
            child: Center(child: CircularProgressIndicator(color: Pk.violet)),
          ),
          error: (error, _) => InfoNote(
            text: 'Could not measure your storage: $error',
            icon: Icons.cloud_off_outlined,
          ),
          data: (report) => PkCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.sd_storage_outlined,
                      color: Pk.violet,
                      size: 22,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        report.formattedSize,
                        style: TextStyle(
                          color: context.palette.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Text(
                      '${report.mediaFileCount} file(s)',
                      style: TextStyle(
                        color: context.palette.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                for (final bucket
                    in report.byBucket.entries.toList()
                      ..sort((a, b) => b.value.compareTo(a.value)))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            bucket.key,
                            style: TextStyle(
                              color: context.palette.textSecondary,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                        Text(
                          StorageUsageReport.formatBytes(bucket.value),
                          style: TextStyle(
                            color: context.palette.textPrimary,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 6),
                Divider(color: context.palette.border, height: 22),
                Text(
                  'Posts and comments are stored in Firestore and do not count towards your media quota.',
                  style: TextStyle(
                    color: context.palette.textMuted,
                    fontSize: 11.5,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SectionLabel('Maintenance'),
        PkCard(
          child: Column(
            children: [
              NavRow(
                icon: Icons.cleaning_services_outlined,
                title: 'Clear Cache',
                subtitle:
                    'Remove temporarily downloaded images from this device.',
                trailing: _clearing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Pk.violet,
                        ),
                      )
                    : Icon(
                        Icons.chevron_right_rounded,
                        color: context.palette.textMuted,
                        size: 20,
                      ),
                onTap: _clearing ? null : _clearCache,
              ),
              const SizedBox(height: 8),
              NavRow(
                icon: Icons.logout_rounded,
                title: 'Sign Out Other Sessions',
                subtitle: 'Revoke every session except the one you are using.',
                trailing: _signingOut
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Pk.violet,
                        ),
                      )
                    : Icon(
                        Icons.chevron_right_rounded,
                        color: context.palette.textMuted,
                        size: 20,
                      ),
                onTap: _signingOut ? null : _signOutOtherSessions,
              ),
            ],
          ),
        ),
        if (_message != null) ...[
          const SizedBox(height: 12),
          InfoNote(text: _message!, icon: Icons.check_circle_outline_rounded),
        ],
        const SizedBox(height: 12),
        const InfoNote(
          text:
              'Postgram never deletes your posts or media automatically. Removing a post removes its media too.',
          icon: Icons.info_outline_rounded,
        ),
      ],
    );
  }

  Future<void> _clearCache() async {
    setState(() {
      _clearing = true;
      _message = null;
    });
    try {
      PaintingBinding.instance.imageCache
        ..clear()
        ..clearLiveImages();
      if (mounted) {
        setState(() => _message = 'Local cache cleared.');
      }
    } finally {
      if (mounted) setState(() => _clearing = false);
    }
  }

  Future<void> _signOutOtherSessions() async {
    setState(() {
      _signingOut = true;
      _message = null;
    });
    try {
      final sessions = await _sessions.getAllSessions();
      var revoked = 0;
      for (final session in sessions) {
        if (!session.isCurrent && session.revokedAt == null) {
          await _sessions.revokeSession(session.id);
          revoked++;
        }
      }
      if (mounted) {
        setState(
          () => _message = revoked == 0
              ? 'No other sessions were active.'
              : 'Signed out $revoked other session(s).',
        );
      }
    } catch (error) {
      if (mounted) {
        setState(() => _message = 'Could not sign out other sessions: $error');
      }
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }
}
