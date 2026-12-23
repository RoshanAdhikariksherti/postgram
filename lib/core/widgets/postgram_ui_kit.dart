import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// ============================================================================
/// POSTGRAM UI KIT
/// ============================================================================
///
/// Shared building blocks that reproduce the reference UIUX design language:
/// violet brand (#7C3AED), lavender background (#F7F5FD), white rounded cards,
/// small-caps section labels, violet icon chips and the "Postgram · Connect ·
/// Share · Belong" identity.
///
/// Used by the settings, support and channel screen suites so every screen in
/// the app looks like it belongs to the same product.
/// ============================================================================

abstract final class Pk {
  // Brand palette (matches UIUX reference images).
  static const Color violet = Color(0xFF7C3AED);
  static const Color violetDark = Color(0xFF5B21B6);
  // Background, card, border and text colours are theme-dependent: read them
  // from `context.palette` (see design_tokens.dart) instead of hard-coding
  // light-only values here.
  static const Color green = Color(0xFF22C55E);
  static const Color amber = Color(0xFFF59E0B);
  static const Color red = Color(0xFFEF4444);
  static const Color blue = Color(0xFF3B82F6);

  static const LinearGradient brandGradient = LinearGradient(
    colors: [Color(0xFF7C3AED), Color(0xFF5B21B6)],
  );

  /// "Postgram" wordmark used in top bars.
  static Widget wordmark({double fontSize = 22}) => Text(
        'Postgram',
        style: TextStyle(
          color: violet,
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.4,
        ),
      );

  static const String tagline = 'Connect • Share • Belong';

  /// Standard page scaffold used across the reference screens.
  static Scaffold page({
    required BuildContext context,
    required String title,
    required List<Widget> children,
    List<Widget>? actions,
    Widget? floatingActionButton,
    bool showWordmark = false,
    PreferredSizeWidget? bottom,
    String fallbackRoute = '/home',
  }) {
    final palette = Palette.of(context);
    final navigator = Navigator.of(context);
    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.surface,
        elevation: 0,
        surfaceTintColor: palette.surface,
        leading: IconButton(
          // Always useful: pop when there is history, otherwise fall back to a
          // top-level route so the back arrow never dead-ends (e.g. when a
          // sub-screen was opened with go() and has nothing to pop).
          onPressed: () => navigator.canPop()
              ? navigator.pop()
              : context.go(fallbackRoute),
          icon: Icon(Icons.arrow_back_rounded, color: palette.textPrimary),
        ),
        centerTitle: true,
        title: showWordmark
            ? wordmark(fontSize: 20)
            : Text(
                title,
                style: TextStyle(
                  color: palette.textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 17,
                ),
              ),
        actions: actions,
        bottom: bottom,
      ),
      body: bodyFrame(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: children,
        ),
      ),
      floatingActionButton: floatingActionButton,
    );
  }

  /// Responsive content frame: on phones the content fills the screen; on
  /// wider web/tablet viewports it is centered in a phone-like column so the
  /// UI looks like a mobile app instead of a stretched desktop page.
  static Widget bodyFrame({required Widget child}) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: child,
      ),
    );
  }

  /// [bodyFrame] + scroll view in one widget (drop-in replacement for a
  /// plain `SingleChildScrollView` on phone-style screens).
  static Widget scrollFrame({
    EdgeInsetsGeometry? padding,
    required Widget child,
  }) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: padding,
          child: child,
        ),
      ),
    );
  }
}

/// Small-caps section label like ACCOUNT / PRIVACY / SECURITY.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text.toUpperCase(),
              style: TextStyle(
                color: palette.textMuted,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.1,
              ),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// White rounded card container.
class PkCard extends StatelessWidget {
  const PkCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.color,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final card = Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? palette.card,
        borderRadius: BorderRadius.circular(16),
      ),
      child: child,
    );
    if (onTap == null) return card;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: card,
      ),
    );
  }
}

/// Navigation row with a violet icon chip: title + subtitle + chevron.
class NavRow extends StatelessWidget {
  const NavRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
    this.trailing,
    this.iconColor,
    this.showChevron = true,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;
  final Color? iconColor;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return PkCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: (iconColor ?? palette.brand).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 20, color: iconColor ?? palette.brand),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style:
                        TextStyle(color: palette.textSecondary, fontSize: 11.5),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) trailing!,
          if (showChevron && trailing == null)
            Icon(Icons.chevron_right_rounded, color: palette.textMuted),
        ],
      ),
    );
  }
}

/// Row with a switch on the right.
class ToggleRow extends StatelessWidget {
  const ToggleRow({
    super.key,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
    this.icon,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return PkCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          if (icon != null) ...[
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: palette.elevated,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 19, color: palette.brand),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style:
                        TextStyle(color: palette.textSecondary, fontSize: 11.5),
                  ),
                ],
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: palette.onBrand,
            activeTrackColor: palette.brand,
          ),
        ],
      ),
    );
  }
}

/// Segmented choice chips (single select).
class ChoiceChips extends StatelessWidget {
  const ChoiceChips({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final List<String> options;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.map((o) {
        final isSel = o == selected;
        return GestureDetector(
          onTap: () => onSelected(o),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(
              color: isSel ? palette.brand : palette.elevated,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              o,
              style: TextStyle(
                color: isSel ? palette.onBrand : palette.brand,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

/// Multi-select chips.
class MultiChips extends StatelessWidget {
  const MultiChips({
    super.key,
    required this.options,
    required this.selected,
    required this.onToggle,
  });

  final List<String> options;
  final Set<String> selected;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.map((o) {
        final isSel = selected.contains(o);
        return GestureDetector(
          onTap: () => onToggle(o),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(
              color: isSel ? palette.brand : palette.elevated,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              o,
              style: TextStyle(
                color: isSel ? palette.onBrand : palette.brand,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

/// Row showing a label and a value (optionally tappable).
class ValueRow extends StatelessWidget {
  const ValueRow({
    super.key,
    required this.label,
    required this.value,
    this.onTap,
    this.icon,
  });

  final String label;
  final String value;
  final VoidCallback? onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return PkCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      onTap: onTap,
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 19, color: palette.brand),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: palette.textSecondary, fontSize: 12.5),
            ),
          ),
          if (onTap != null)
            Icon(Icons.chevron_right_rounded,
                color: palette.textMuted, size: 20),
        ],
      ),
    );
  }
}

/// Gradient hero banner card.
class HeroBanner extends StatelessWidget {
  const HeroBanner({
    super.key,
    required this.title,
    required this.body,
    this.icon,
  });

  final String title;
  final String body;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: palette.brandGradient,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          if (icon != null) ...[
            Icon(icon, color: palette.onBrand, size: 40),
            const SizedBox(height: 12),
          ],
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: palette.onBrand,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            body,
            textAlign: TextAlign.center,
            style: TextStyle(color: palette.onBrand.withValues(alpha: 0.7), fontSize: 12.5),
          ),
        ],
      ),
    );
  }
}

/// Primary gradient button.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.danger = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: danger
              ? LinearGradient(colors: [palette.negative, palette.negativeSoft])
              : palette.brandGradient,
          borderRadius: BorderRadius.circular(14),
        ),
        child: ElevatedButton.icon(
          onPressed: onPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          icon: icon != null
              ? Icon(icon, color: palette.onBrand, size: 19)
              : const SizedBox.shrink(),
          label: Text(
            label,
            style: TextStyle(
              color: palette.onBrand,
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
        ),
      ),
    );
  }
}

/// Info note with soft violet background.
class InfoNote extends StatelessWidget {
  const InfoNote(
      {super.key, required this.text, this.icon = Icons.info_outline_rounded});

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.elevated,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: palette.brand, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                  color: palette.textSecondary, fontSize: 11.5, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}

/// Stat tile (big number + label + optional delta).
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.value,
    required this.label,
    this.delta,
    this.deltaUp = true,
  });

  final String value;
  final String label;
  final String? delta;
  final bool deltaUp;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return PkCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(color: palette.textSecondary, fontSize: 11),
          ),
          if (delta != null) ...[
            const SizedBox(height: 4),
            Text(
              delta!,
              style: TextStyle(
                color: deltaUp ? Pk.green : Pk.red,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Verified seal used next to names.
class VerifiedSeal extends StatelessWidget {
  const VerifiedSeal({super.key, this.size = 15});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Icon(
      Icons.verified_rounded,
      color: Palette.of(context).brand,
      size: size,
    );
  }
}

/// Chip with icon + label (status pill).
class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    this.color = Pk.green,
    this.icon,
  });

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
