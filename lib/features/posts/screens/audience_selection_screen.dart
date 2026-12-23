import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:postgram/core/design_system/colors.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/theme/app_text_styles.dart';

/// Audience options for post visibility
enum AudienceType {
  public,
  followers,
  closeFriends,
  onlyMe,
}

/// Model for audience selection
class AudienceOption {
  final AudienceType type;
  final String title;
  final String description;
  final IconData icon;

  const AudienceOption({
    required this.type,
    required this.title,
    required this.description,
    required this.icon,
  });

  static const List<AudienceOption> options = [
    AudienceOption(
      type: AudienceType.public,
      title: 'Public',
      description: 'Everyone on or off Postgram can see this post.',
      icon: Icons.public,
    ),
    AudienceOption(
      type: AudienceType.followers,
      title: 'Followers',
      description: 'Only people who follow you can see this post.',
      icon: Icons.people_outline,
    ),
    AudienceOption(
      type: AudienceType.closeFriends,
      title: 'Close Friends',
      description: 'Only a specific list of close friends can see this post.',
      icon: Icons.star_outline,
    ),
    AudienceOption(
      type: AudienceType.onlyMe,
      title: 'Only Me',
      description: 'Only you can see this post.',
      icon: Icons.lock_outline,
    ),
  ];
}

/// Screen for selecting post audience/visibility
class AudienceSelectionScreen extends StatefulWidget {
  final AudienceType? initialSelection;
  final Function(AudienceType)? onSelectionChanged;

  const AudienceSelectionScreen({
    super.key,
    this.initialSelection,
    this.onSelectionChanged,
  });

  @override
  State<AudienceSelectionScreen> createState() =>
      _AudienceSelectionScreenState();
}

class _AudienceSelectionScreenState extends State<AudienceSelectionScreen> {
  AudienceType? _selectedAudience;

  @override
  void initState() {
    super.initState();
    _selectedAudience = widget.initialSelection ?? AudienceType.public;
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final backgroundColor = palette.background;

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: backgroundColor,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: context.palette.brand),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: AppBarTitleWithLogo(child: Text(
          'Audience Selection',
          style: AppTextStyles.heading3.copyWith(
            color: PostgramColors.getTextPrimary(context),
            fontWeight: FontWeight.bold,
          ),
        )),
        centerTitle: true,
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop(_selectedAudience);
              if (widget.onSelectionChanged != null) {
                widget.onSelectionChanged!(_selectedAudience!);
              }
            },
            child: Text(
              'Done',
              style: AppTextStyles.labelLarge.copyWith(
                color: context.palette.brand,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Title
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Text(
              'Who Can See This Post?',
              style: AppTextStyles.heading1.copyWith(
                color: PostgramColors.getTextPrimary(context),
                fontSize: 28,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),

          // Audience options
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
            itemCount: AudienceOption.options.length,
            itemBuilder: (context, index) {
              final option = AudienceOption.options[index];
              final isSelected = _selectedAudience == option.type;
              return _buildAudienceOptionCard(context, option, isSelected);
            },
          ),

          // Info text
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Text(
              'Your audience selection will be saved for future posts, but you can change it anytime.',
              style: AppTextStyles.bodySmall.copyWith(
                color: context.palette.textMuted,
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
          ),

          // Done button (fixed at bottom)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop(_selectedAudience);
                if (widget.onSelectionChanged != null) {
                  widget.onSelectionChanged!(_selectedAudience!);
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: context.palette.brand,
                foregroundColor: context.palette.onBrand,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                'Done',
                style: AppTextStyles.labelLarge.copyWith(
                  color: context.palette.onBrand,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _buildAudienceOptionCard(
    BuildContext context,
    AudienceOption option,
    bool isSelected,
  ) {
    final palette = context.palette;
    final borderColor = isSelected ? palette.brand : palette.border;
    final backgroundColor = palette.card;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () => setState(() => _selectedAudience = option.type),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor, width: isSelected ? 2 : 1),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: palette.brand.withValues(alpha: 0.1),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              // Icon
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: isSelected
                      ? palette.brand.withValues(alpha: 0.1)
                      : backgroundColor,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Center(
                  child: Icon(
                    option.icon,
                    size: 22,
                    color: isSelected
                        ? context.palette.brand
                        : context.palette.textMuted,
                  ),
                ),
              ),
              const SizedBox(width: 16),

              // Title and description
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      option.title,
                      style: AppTextStyles.heading4.copyWith(
                        color: PostgramColors.getTextPrimary(context),
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      option.description,
                      style: AppTextStyles.bodySmall.copyWith(
                        color: context.palette.textMuted,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),

              // Radio button / checkmark
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isSelected
                        ? context.palette.brand
                        : context.palette.textMuted,
                    width: 2,
                  ),
                ),
                child: isSelected
                    ? Center(
                        child: Icon(
                          Icons.check,
                          size: 16,
                          color: context.palette.brand,
                        ),
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
