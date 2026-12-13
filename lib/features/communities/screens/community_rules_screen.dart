import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/shared/models/community_model.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/postgram_ui_kit.dart';

/// Community rules matching UIUX `x (79).png`:
/// numbered guideline cards with an acknowledgement action.
class CommunityRulesScreen extends StatelessWidget {
  const CommunityRulesScreen({super.key, this.community});

  final CommunityModel? community;

  static const _violet = Pk.violet;

  @override
  Widget build(BuildContext context) {
    final name = community?.name ?? 'This Community';
    final rules = <(IconData, String, String)>[
      (
        Icons.volunteer_activism_rounded,
        'Be Respectful.',
        'Treat everyone with kindness and respect. No harassment, hate speech or personal attacks.'
      ),
      (
        Icons.forum_outlined,
        'Keep Discussions Constructive.',
        'Share thoughtful opinions, ask questions and help each other grow. Avoid unproductive arguments.'
      ),
      (
        Icons.block_rounded,
        'No Spam or Self-Promotion.',
        'Do not post repetitive content, unsolicited advertisements or excessive self-promotion.'
      ),
      (
        Icons.lightbulb_outline_rounded,
        'Share Original Content.',
        'Post your own work, ideas and creations. Give proper credit when sharing others’ content.'
      ),
      (
        Icons.shield_outlined,
        'Protect Member Privacy.',
        'Respect others’ privacy. Do not share personal content or contact details without permission.'
      ),
      (
        Icons.verified_user_outlined,
        'Follow Platform Guidelines.',
        'Comply with Postgram Terms of Service and local laws at all times.'
      ),
    ];

    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.surface,
        elevation: 0,
        leading: IconButton(
          onPressed: () => context.pop(),
          icon: Icon(Icons.arrow_back_rounded, color: context.palette.textPrimary),
        ),
        title: AppBarTitleWithLogo(child: Text('Community Rules',
            style: TextStyle(color: context.palette.textPrimary, fontWeight: FontWeight.w700))),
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
                    Text('General community safety guidance',
                        style:
                            TextStyle(color: context.palette.textSecondary, fontSize: 12)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          for (var i = 0; i < rules.length; i++)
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
                        Text(rules[i].$2,
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                                color: context.palette.textPrimary)),
                        const SizedBox(height: 4),
                        Text(rules[i].$3,
                            style: TextStyle(
                                color: context.palette.textSecondary, fontSize: 11.5)),
                      ],
                    ),
                  ),
                  Icon(rules[i].$1, color: _violet, size: 19),
                ],
              ),
            ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
                color: context.palette.brandSoft,
                borderRadius: BorderRadius.circular(13)),
            child: Text(
              'These are general Postgram safety guidelines. Community specific rules are not available in this build.',
              style: TextStyle(color: context.palette.textSecondary, fontSize: 11.5),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => context.pop(),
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
