import 'package:flutter/material.dart';
import 'package:postgram/core/design_system/borders.dart';
import 'package:postgram/core/design_system/colors.dart';
import 'package:postgram/core/design_system/spacing.dart';


/// ============================================================================
/// POSTGRAM DIVIDER COMPONENTS
/// ============================================================================
///
/// Divider components for Postgram social networking app.
/// Inspired by: Telegram, WhatsApp, Instagram, Material Design 3
///
/// ============================================================================

/// Divider thickness variants
enum PostgramDividerThickness {
  hairline,
  thin,
  standard,
  thick,
}

/// Base divider widget
class PostgramDivider extends StatelessWidget {
  final double? height;
  final double? thickness;
  final double? indent;
  final double? endIndent;
  final Color? color;
  final PostgramDividerThickness thicknessVariant;
  final bool vertical;

  const PostgramDivider({
    super.key,
    this.height,
    this.thickness,
    this.indent,
    this.endIndent,
    this.color,
    this.thicknessVariant = PostgramDividerThickness.hairline,
    this.vertical = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final effectiveColor = color ??
        (isDark ? PostgramColors.borderDark : PostgramColors.borderLight);
    final effectiveThickness = thickness ?? _getThickness(thicknessVariant);
    final effectiveHeight = height ?? (vertical ? null : 1.0);

    if (vertical) {
      return VerticalDivider(
        width: effectiveThickness,
        thickness: effectiveHeight?.toDouble(),
        indent: indent,
        endIndent: endIndent,
        color: effectiveColor,
      );
    }

    return Divider(
      height: effectiveHeight,
      thickness: effectiveThickness,
      indent: indent,
      endIndent: endIndent,
      color: effectiveColor,
    );
  }

  double _getThickness(PostgramDividerThickness thickness) {
    switch (thickness) {
      case PostgramDividerThickness.hairline:
        return PostgramBorders.hairline;
      case PostgramDividerThickness.thin:
        return PostgramBorders.thin;
      case PostgramDividerThickness.standard:
        return PostgramBorders.standard;
      case PostgramDividerThickness.thick:
        return PostgramBorders.thick;
    }
  }
}

/// Horizontal divider with text in the middle
class PostgramDividerWithText extends StatelessWidget {
  final String text;
  final TextStyle? textStyle;
  final double? height;
  final double? thickness;
  final Color? color;

  const PostgramDividerWithText({
    super.key,
    required this.text,
    this.textStyle,
    this.height,
    this.thickness,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final effectiveColor = color ??
        (isDark ? PostgramColors.borderDark : PostgramColors.borderLight);
    final effectiveTextStyle = textStyle ??
        TextStyle(
          fontSize: 12,
          color: isDark
              ? PostgramColors.textMutedDark
              : PostgramColors.textMutedLight,
        );

    return Row(
      children: [
        Expanded(
          child: Divider(
            height: height,
            thickness: thickness,
            color: effectiveColor,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: PostgramSpacing.space3),
          child: Text(text, style: effectiveTextStyle),
        ),
        Expanded(
          child: Divider(
            height: height,
            thickness: thickness,
            color: effectiveColor,
          ),
        ),
      ],
    );
  }
}

/// Gradient divider
class PostgramGradientDivider extends StatelessWidget {
  final LinearGradient gradient;
  final double? height;
  final double? thickness;

  const PostgramGradientDivider({
    super.key,
    required this.gradient,
    this.height,
    this.thickness,
  });

  @override
  Widget build(BuildContext context) {
    return Divider(
      height: height,
      thickness: thickness,
      color: Colors.transparent,
    );
  }
}

/// Dotted divider
class PostgramDottedDivider extends StatelessWidget {
  final double? height;
  final double? thickness;
  final double? dashWidth;
  final double? dashSpace;
  final Color? color;

  const PostgramDottedDivider({
    super.key,
    this.height,
    this.thickness,
    this.dashWidth,
    this.dashSpace,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final effectiveColor = color ??
        (isDark ? PostgramColors.borderDark : PostgramColors.borderLight);
    final effectiveThickness = thickness ?? PostgramBorders.hairline;
    final effectiveDashWidth = dashWidth ?? 3.0;
    final effectiveDashSpace = dashSpace ?? 3.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final boxWidth = constraints.constrainWidth();
        final dashHeight = effectiveThickness;
        final dashCount =
            (boxWidth / (effectiveDashWidth + effectiveDashSpace)).ceil();

        return Flex(
          direction: Axis.horizontal,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(dashCount, (index) {
            return SizedBox(
              width: effectiveDashWidth,
              height: dashHeight,
              child: DecoratedBox(
                decoration: BoxDecoration(color: effectiveColor),
              ),
            );
          }),
        );
      },
    );
  }
}

/// Legacy compatibility
abstract final class PDivider {
  static Widget horizontal() => const PostgramDivider();
  static Widget vertical() => const PostgramDivider(vertical: true);
  static Widget withText(String text) => PostgramDividerWithText(text: text);
}
