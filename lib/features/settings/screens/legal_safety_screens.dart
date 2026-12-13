import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/effects/depth_surface.dart';
import 'package:postgram/core/effects/press_scale.dart';
import 'package:postgram/core/effects/staggered_reveal.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/app_logo.dart';

class _LegalDocumentScreen extends StatelessWidget {
  const _LegalDocumentScreen({
    required this.title,
    required this.subtitle,
    required this.lastUpdated,
    required this.sections,
  });

  final String title;
  final String subtitle;
  final String lastUpdated;
  final List<({String heading, String body})> sections;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final tt = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: AppBarTitleWithLogo(child: Text(title))),
      body: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: sections.length + 1,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          if (index == 0) {
            return GradientSurface(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: tt.titleLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    subtitle,
                    style: tt.bodyMedium?.copyWith(
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Last updated: $lastUpdated',
                    style: tt.labelSmall?.copyWith(
                      color: Colors.white.withValues(alpha: 0.8),
                    ),
                  ),
                ],
              ),
            );
          }

          final section = sections[index - 1];
          return StaggeredReveal(
            index: index - 1,
            child: DepthCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    section.heading,
                    style: tt.titleSmall?.copyWith(
                      color: palette.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    section.body,
                    style: tt.bodyMedium?.copyWith(
                      color: palette.textSecondary,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// #236 Terms of Service
class TermsOfServiceScreen extends StatelessWidget {
  const TermsOfServiceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const _LegalDocumentScreen(
      title: 'Terms of Service',
      subtitle: 'Rules and agreements for using Postgram across Android, iOS, and Web.',
      lastUpdated: 'December 2026',
      sections: [
        (
          heading: '1. Account & Eligibility',
          body: 'You are responsible for maintaining the security of your Postgram account, keeping your credentials private, and ensuring accurate account details.',
        ),
        (
          heading: '2. Content Ownership',
          body: 'You retain full ownership of posts, reels, stories, notes, and media you share on Postgram while granting Postgram a license to host and deliver them to your chosen audience.',
        ),
        (
          heading: '3. Acceptable Use',
          body: 'Harassment, impersonation, spam, unauthorized scraping, and illegal content are strictly prohibited and may result in content removal or account suspension.',
        ),
        (
          heading: '4. Service Availability',
          body: 'Postgram continuously improves reliability and features. Accounts may be deactivated or permanently deleted anytime from Account Management.',
        ),
      ],
    );
  }
}

/// #237 Privacy Policy
class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const _LegalDocumentScreen(
      title: 'Privacy Policy',
      subtitle: 'How Postgram collects, protects, and gives you control over your data.',
      lastUpdated: 'December 2026',
      sections: [
        (
          heading: '1. Data We Collect',
          body: 'We store account profile information, posts, messages, and notification tokens required to deliver core social networking and messaging features.',
        ),
        (
          heading: '2. Media & Cloud Delivery',
          body: 'Images, videos, audio, and documents are compressed and delivered via Cloudinary Cloud Storage, and real-time data via Firebase Cloud Firestore with strict security rules.',
        ),
        (
          heading: '3. Privacy Controls',
          body: 'You control account visibility (public/private), blocked and muted accounts, disappearing messages, and close-friends lists.',
        ),
        (
          heading: '4. Data Export & Deletion',
          body: 'You can request a data export or permanently delete your account and associated data directly from Account Management.',
        ),
      ],
    );
  }
}

/// #238 Community Guidelines
class CommunityGuidelinesScreen extends StatelessWidget {
  const CommunityGuidelinesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const _LegalDocumentScreen(
      title: 'Community Guidelines',
      subtitle: 'Standards that keep Postgram welcoming, authentic, and safe.',
      lastUpdated: 'December 2026',
      sections: [
        (
          heading: '1. Be Authentic & Respectful',
          body: 'Engage constructively. Hate speech, bullying, threats, and targeted harassment are not tolerated.',
        ),
        (
          heading: '2. Protect Privacy & Consent',
          body: 'Do not share private personal information, non-consensual media, or private conversations without permission.',
        ),
        (
          heading: '3. Sensitive Content Labeling',
          body: 'Mark sensitive media appropriately so users who enable content filters can browse safely.',
        ),
        (
          heading: '4. Reporting & Enforcement',
          body: 'Use the in-app Report controls on posts, profiles, messages, or communities. Repeated violations lead to feature restrictions or removal.',
        ),
      ],
    );
  }
}

/// #256 Safety Center
class SafetyCenterScreen extends StatelessWidget {
  const SafetyCenterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final tt = Theme.of(context).textTheme;

    final items = [
      (
        icon: Icons.lock_outline_rounded,
        title: 'Privacy Controls',
        subtitle: 'Manage account visibility, activity status, and mentions',
        route: '/settings/privacy',
      ),
      (
        icon: Icons.block_rounded,
        title: 'Blocked Accounts',
        subtitle: 'Review or unblock accounts you have blocked',
        route: '/settings/blocked-accounts',
      ),
      (
        icon: Icons.filter_alt_outlined,
        title: 'Blocked Words & Content Filters',
        subtitle: 'Hide comments and posts with filtered keywords',
        route: '/settings/blocked-words',
      ),
      (
        icon: Icons.verified_user_outlined,
        title: 'Two-Factor Authentication',
        subtitle: 'Protect your account with an authenticator app',
        route: '/settings/two-factor/manage',
      ),
      (
        icon: Icons.devices_rounded,
        title: 'Active Sessions',
        subtitle: 'Review devices currently signed into your account',
        route: '/settings/sessions',
      ),
      (
        icon: Icons.gavel_rounded,
        title: 'Community Guidelines',
        subtitle: 'Read Postgram safety standards and enforcement rules',
        route: '/settings/community-guidelines',
      ),
      (
        icon: Icons.flag_outlined,
        title: 'Report a Problem',
        subtitle: 'Send a safety or technical report to the Postgram team',
        route: '/settings/report-problem',
      ),
    ];

    return Scaffold(
      appBar: AppBar(title: const AppBarTitleWithLogo(child: Text('Safety Center'))),
      body: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: items.length + 1,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          if (index == 0) {
            return GradientSurface(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  const Icon(Icons.shield_rounded, color: Colors.white, size: 34),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Your Safety on Postgram',
                          style: tt.titleMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Manage privacy, blocks, 2FA, and reporting tools in one place.',
                          style: tt.bodySmall?.copyWith(
                            color: Colors.white.withValues(alpha: 0.9),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }

          final item = items[index - 1];
          return StaggeredReveal(
            index: index - 1,
            child: PressScale(
              child: DepthCard(
                onTap: () => context.push(item.route),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: palette.brandSoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(item.icon, color: palette.brand, size: 22),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: tt.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            item.subtitle,
                            style: tt.bodySmall?.copyWith(
                              color: palette.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: palette.textMuted,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
