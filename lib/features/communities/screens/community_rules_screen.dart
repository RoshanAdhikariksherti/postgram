import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:postgram/core/widgets/postgram_ui_kit.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/communities/repositories/community_repository.dart';
import 'package:postgram/shared/models/community_model.dart';

/// Community rules matching UIUX `x (79).png`:
/// Firestore-backed community rules (via [CommunityRepository]) with fallback
/// default guidelines and owner/moderator editing. All reads/writes go through
/// the repository — no direct Firestore access here.
class CommunityRulesScreen extends ConsumerWidget {
  const CommunityRulesScreen({super.key, this.community});

  final CommunityModel? community;

  static const _violet = Pk.violet;

  static const _defaultRules = <({String title, String description})>[
    (
      title: 'Be Respectful.',
      description:
          'Treat everyone with kindness and respect. No harassment, hate speech or personal attacks.',
    ),
    (
      title: 'Keep Discussions Constructive.',
      description:
          'Share thoughtful opinions, ask questions and help each other grow. Avoid unproductive arguments.',
    ),
    (
      title: 'No Spam or Self-Promotion.',
      description:
          'Do not post repetitive content, unsolicited advertisements or excessive self-promotion.',
    ),
    (
      title: 'Share Original Content.',
      description:
          'Post your own work, ideas and creations. Give proper credit when sharing others’ content.',
    ),
    (
      title: 'Protect Member Privacy.',
      description:
          'Respect others’ privacy. Do not share personal content or contact details without permission.',
    ),
    (
      title: 'Follow Platform Guidelines.',
      description:
          'Comply with Postgram Terms of Service and local laws at all times.',
    ),
  ];

  static const _ruleIcons = <IconData>[
    Icons.volunteer_activism_rounded,
    Icons.forum_outlined,
    Icons.block_rounded,
    Icons.lightbulb_outline_rounded,
    Icons.shield_outlined,
    Icons.verified_user_outlined,
  ];

  bool _canManage(WidgetRef ref, CommunityModel? c) {
    if (c == null) return false;
    final uid = ref.read(authRepositoryProvider).currentUser?.uid ?? '';
    return c.hasPermission(uid, CommunityPermissions.manageSettings);
  }

  String _uid(WidgetRef ref) =>
      ref.read(authRepositoryProvider).currentUser?.uid ?? '';

  Future<void> _showAddRuleDialog(
    BuildContext context,
    WidgetRef ref,
    String communityId,
    List<Map<String, dynamic>> currentRules,
  ) async {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Add Community Rule'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(labelText: 'Rule title'),
              maxLength: 80,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: descCtrl,
              decoration: const InputDecoration(labelText: 'Description'),
              maxLines: 3,
              maxLength: 240,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    final title = titleCtrl.text.trim();
    final desc = descCtrl.text.trim();
    titleCtrl.dispose();
    descCtrl.dispose();

    if (saved != true || title.isEmpty) return;

    final updated = [
      ...currentRules,
      {'title': title, 'description': desc},
    ];
    try {
      await ref
          .read(communityRepositoryProvider)
          .updateCommunityRules(communityId, updated, actorUid: _uid(ref));
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save rule: $e')),
        );
      }
    }
  }

  Future<void> _deleteRule(
    BuildContext context,
    WidgetRef ref,
    String communityId,
    List<Map<String, dynamic>> currentRules,
    int index,
  ) async {
    final updated = [...currentRules]..removeAt(index);
    try {
      await ref
          .read(communityRepositoryProvider)
          .updateCommunityRules(communityId, updated, actorUid: _uid(ref));
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not remove rule: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final target = community;
    if (target == null || target.id.isEmpty) {
      return _buildScaffold(
        context,
        ref,
        name: 'This Community',
        canManage: false,
        customRules: const [],
      );
    }

    final canManage = _canManage(ref, target);
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: ref.read(communityRepositoryProvider).streamCommunityRules(target.id),
      builder: (context, snapshot) {
        final customRules = snapshot.data ?? const <Map<String, dynamic>>[];
        return _buildScaffold(
          context,
          ref,
          communityId: target.id,
          name: target.name,
          canManage: canManage,
          customRules: customRules,
        );
      },
    );
  }

  Widget _buildScaffold(
    BuildContext context,
    WidgetRef ref, {
    String? communityId,
    required String name,
    required bool canManage,
    required List<Map<String, dynamic>> customRules,
  }) {
    final hasCustom = customRules.isNotEmpty;
    final displayRules = hasCustom
        ? customRules
            .map((r) => (
                  title: (r['title'] ?? 'Rule').toString(),
                  description: (r['description'] ?? '').toString(),
                ))
            .toList()
        : _defaultRules;

    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.surface,
        elevation: 0,
        leading: IconButton(
          onPressed: () => context.pop(),
          icon:
              Icon(Icons.arrow_back_rounded, color: context.palette.textPrimary),
        ),
        title: AppBarTitleWithLogo(
          child: Text(
            'Community Rules',
            style: TextStyle(
              color: context.palette.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        actions: [
          if (canManage && communityId != null)
            IconButton(
              tooltip: 'Add rule',
              icon: Icon(Icons.add_rounded, color: context.palette.brand),
              onPressed: () =>
                  _showAddRuleDialog(context, ref, communityId, customRules),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: context.palette.brandContainer,
                child: Text(
                  name.isEmpty ? 'C' : name[0].toUpperCase(),
                  style: const TextStyle(
                      color: _violet, fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                            color: context.palette.textPrimary)),
                    const SizedBox(height: 2),
                    Text(
                      hasCustom
                          ? '${displayRules.length} community rules'
                          : 'General community safety guidance',
                      style: TextStyle(
                          color: context.palette.textSecondary, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          for (var i = 0; i < displayRules.length; i++)
            Container(
              margin: const EdgeInsets.only(bottom: 11),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: context.palette.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: context.palette.border),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                        color: context.palette.brandContainer,
                        borderRadius: BorderRadius.circular(9)),
                    child: Text('${i + 1}',
                        style: const TextStyle(
                            color: _violet,
                            fontWeight: FontWeight.w800,
                            fontSize: 13)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(displayRules[i].title,
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                                color: context.palette.textPrimary)),
                        if (displayRules[i].description.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(displayRules[i].description,
                              style: TextStyle(
                                  color: context.palette.textSecondary,
                                  fontSize: 11.5)),
                        ],
                      ],
                    ),
                  ),
                  if (hasCustom && canManage && communityId != null)
                    IconButton(
                      icon: Icon(Icons.delete_outline_rounded,
                          color: context.palette.textMuted, size: 19),
                      onPressed: () => _deleteRule(
                          context, ref, communityId, customRules, i),
                    )
                  else
                    Icon(
                      _ruleIcons[i % _ruleIcons.length],
                      color: _violet,
                      size: 19,
                    ),
                ],
              ),
            ),
          if (!hasCustom) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                  color: context.palette.brandSoft,
                  borderRadius: BorderRadius.circular(13)),
              child: Text(
                canManage
                    ? 'Showing default guidelines. Tap + above to add custom rules for $name.'
                    : 'Showing default Postgram community safety guidelines.',
                style: TextStyle(
                    color: context.palette.textSecondary, fontSize: 11.5),
              ),
            ),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => context.pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: _violet,
                foregroundColor: context.palette.onBrand,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              child: const Text('I Understand',
                  style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }
}
