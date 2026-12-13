import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/authentication/widgets/auth_ui.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Final onboarding confirmation.
class SetupCompleteScreen extends StatelessWidget {
  const SetupCompleteScreen({
    super.key,
    this.userPhotoUrl,
    this.userDisplayName,
    this.userUsername,
  });

  final String? userPhotoUrl;
  final String? userDisplayName;
  final String? userUsername;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final displayName = (userDisplayName?.trim().isNotEmpty ?? false)
        ? userDisplayName!.trim()
        : 'Postgram User';

    return Scaffold(
      backgroundColor: p.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                DesignTokens.space6,
                DesignTokens.space3,
                DesignTokens.space6,
                DesignTokens.space4,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight:
                      constraints.maxHeight -
                      DesignTokens.space3 -
                      DesignTokens.space4,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: IntrinsicHeight(
                      child: Column(
                        children: [
                          const AuthLogoLockup(size: 21),
                          const SizedBox(height: DesignTokens.space6),
                          _CelebrationArt(palette: p),
                          const SizedBox(height: DesignTokens.space6),
                          Text(
                            "You're All Set!",
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 27,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.6,
                              color: p.textPrimary,
                            ),
                          ),
                          const SizedBox(height: DesignTokens.space2),
                          Text(
                            'Your Postgram journey starts now.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14.5,
                              color: p.textSecondary,
                            ),
                          ),
                          const SizedBox(height: DesignTokens.space6),
                          _AvatarRing(
                            palette: p,
                            photoUrl: userPhotoUrl,
                            name: displayName,
                          ),
                          const SizedBox(height: DesignTokens.space5),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: List.generate(
                              3,
                              (i) => Container(
                                width: 34,
                                height: 4,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: p.brand,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: DesignTokens.space3),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.check_circle,
                                size: 15,
                                color: p.brand,
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  'Setup complete',
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: p.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (userUsername != null &&
                              userUsername!.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              '@$userUsername',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: p.textMuted,
                              ),
                            ),
                          ],
                          const SizedBox(height: DesignTokens.space8),
                          AuthPrimaryButton(
                            label: 'Explore Postgram',
                            onPressed: () => context.go('/permissions'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _AvatarRing extends StatelessWidget {
  const _AvatarRing({
    required this.palette,
    required this.photoUrl,
    required this.name,
  });

  final Palette palette;
  final String? photoUrl;
  final String name;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 132,
      height: 132,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 132,
            height: 132,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: palette.tint(palette.brand, 0.3),
                width: 4,
              ),
            ),
          ),
          ClipOval(
            child: SizedBox(
              width: 116,
              height: 116,
              child: photoUrl != null && photoUrl!.isNotEmpty
                  ? CachedNetworkImage(
                      imageUrl: photoUrl!,
                      fit: BoxFit.cover,
                      placeholder: (_, __) => _initials(),
                      errorWidget: (_, __, ___) => _initials(),
                    )
                  : _initials(),
            ),
          ),
          Positioned(
            right: 6,
            bottom: 8,
            child: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: palette.brand,
                shape: BoxShape.circle,
                border: Border.all(color: palette.background, width: 2.5),
              ),
              child: Icon(
                Icons.check_rounded,
                size: 16,
                color: palette.onBrand,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _initials() => ColoredBox(
    color: palette.tint(palette.brand, 0.16),
    child: Center(
      child: Text(
        name.isNotEmpty ? name[0].toUpperCase() : 'P',
        style: TextStyle(
          fontSize: 40,
          fontWeight: FontWeight.w800,
          color: palette.brand,
        ),
      ),
    ),
  );
}

class _CelebrationArt extends StatelessWidget {
  const _CelebrationArt({required this.palette});

  final Palette palette;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 150,
      width: 150,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 150,
            height: 150,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: palette.brandSoft,
            ),
          ),
          Icon(Icons.mark_email_read_rounded, size: 84, color: palette.brand),
          Positioned(
            top: 14,
            left: 30,
            child: Icon(
              Icons.auto_awesome,
              size: 20,
              color: palette.brand.withValues(alpha: 0.5),
            ),
          ),
          Positioned(
            bottom: 18,
            right: 34,
            child: Icon(
              Icons.auto_awesome,
              size: 16,
              color: palette.brand.withValues(alpha: 0.5),
            ),
          ),
        ],
      ),
    );
  }
}
