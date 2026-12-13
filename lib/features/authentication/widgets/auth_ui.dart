import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:postgram/core/design_system/colors.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Shared visual language for the Postgram authentication and onboarding
/// flows. Every screen in this flow composes these primitives so spacing,
/// radii, colours and type match the product mockups one-to-one.
class AuthColors {
  static const Color violet = PostgramColors.primaryViolet;
}

/// Page background with the soft lavender wash used across the mockups.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    required this.child,
    this.appBar,
    this.bottomBar,
    this.padded = true,
    this.scrollable = true,
  });

  final Widget child;
  final PreferredSizeWidget? appBar;
  final Widget? bottomBar;
  final bool padded;
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final content = padded
        ? Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), child: child)
        : child;
    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: appBar,
      bottomNavigationBar: bottomBar,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: scrollable
            ? SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: content,
              )
            : content,
      ),
    );
  }
}

/// The rounded white surface used for forms.
class AuthCard extends StatelessWidget {
  const AuthCard({super.key, required this.child, this.padding});
  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.fromLTRB(20, 24, 20, 20),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.palette.border),
        boxShadow: [
          BoxShadow(
            color: context.palette.shadow,
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Centred Postgram lockup used at the top of the auth screens.
class AuthLogoLockup extends StatelessWidget {
  const AuthLogoLockup({super.key, this.showTagline = true, this.size = 22});
  final bool showTagline;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const PostgramMark(size: 30),
            const SizedBox(width: 10),
            Text(
              'Postgram',
              style: TextStyle(
                fontSize: size,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
                color: context.palette.textPrimary,
              ),
            ),
          ],
        ),
        if (showTagline) ...[
          const SizedBox(height: 8),
          Text(
            'Connect  •  Share  •  Belong',
            style: TextStyle(fontSize: 11.5, color: context.palette.textSecondary),
          ),
        ],
      ],
    );
  }
}

/// Rounded violet tile with the Postgram bird mark.
class PostgramMark extends StatelessWidget {
  const PostgramMark({super.key, this.size = 32});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: context.palette.brand,
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Icon(Icons.send_rounded,
          color: context.palette.onBrand, size: size * 0.58),
    );
  }
}

class AuthTitle extends StatelessWidget {
  const AuthTitle(this.text, {super.key, this.fontSize = 24});
  final String text;
  final double fontSize;

  @override
  Widget build(BuildContext context) => Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
          height: 1.2,
          letterSpacing: -0.4,
          color: context.palette.textPrimary,
        ),
      );
}

class AuthSubtitle extends StatelessWidget {
  const AuthSubtitle(this.text, {super.key, this.fontSize = 14});
  final String text;
  final double fontSize;

  @override
  Widget build(BuildContext context) => Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: fontSize,
          height: 1.5,
          color: context.palette.textSecondary,
        ),
      );
}

/// Labelled text field matching the outlined forms in the mockups.
class AuthField extends StatelessWidget {
  const AuthField({
    super.key,
    required this.label,
    this.controller,
    this.hintText,
    this.keyboardType,
    this.obscureText = false,
    this.onChanged,
    this.validator,
    this.suffixIcon,
    this.textInputAction,
    this.onFieldSubmitted,
    this.autofillHints,
    this.enabled = true,
    this.maxLines = 1,
    this.errorText,
    this.prefix,
  });

  final String label;
  final TextEditingController? controller;
  final String? hintText;
  final TextInputType? keyboardType;
  final bool obscureText;
  final ValueChanged<String>? onChanged;
  final String? Function(String?)? validator;
  final Widget? suffixIcon;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onFieldSubmitted;
  final Iterable<String>? autofillHints;
  final bool enabled;
  final int maxLines;
  final String? errorText;
  final Widget? prefix;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: context.palette.textPrimary,
          ),
        ),
        const SizedBox(height: 7),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          obscureText: obscureText,
          onChanged: onChanged,
          validator: validator,
          enabled: enabled,
          maxLines: maxLines,
          textInputAction: textInputAction,
          onFieldSubmitted: onFieldSubmitted,
          autofillHints: autofillHints,
          style: TextStyle(fontSize: 14.5, color: context.palette.textPrimary),
          cursorColor: context.palette.brand,
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle:
                TextStyle(fontSize: 14.5, color: context.palette.textMuted),
            prefixIcon: prefix,
            suffixIcon: suffixIcon,
            filled: true,
            fillColor: context.palette.surface,
            errorText: errorText,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
            isDense: true,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: context.palette.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: context.palette.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide:
                  BorderSide(color: context.palette.brand, width: 1.6),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: context.palette.negative),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide:
                  BorderSide(color: context.palette.negative, width: 1.6),
            ),
          ),
        ),
      ],
    );
  }
}

class AuthPrimaryButton extends StatelessWidget {
  const AuthPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.enabled = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      width: double.infinity,
      child: ElevatedButton(
        onPressed: (loading || !enabled) ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: context.palette.brand,
          foregroundColor: context.palette.onBrand,
          disabledBackgroundColor:
              context.palette.brand.withValues(alpha: 0.4),
          disabledForegroundColor: context.palette.onBrand,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: loading
            ? SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  valueColor: AlwaysStoppedAnimation<Color>(
                      context.palette.onBrand),
                ),
              )
            : Text(
                label,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.1,
                ),
              ),
      ),
    );
  }
}

class AuthSecondaryButton extends StatelessWidget {
  const AuthSecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      width: double.infinity,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: context.palette.surface,
          foregroundColor: context.palette.textPrimary,
          side: BorderSide(color: context.palette.border, width: 1.2),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Text(
          label,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

class AuthTextLink extends StatelessWidget {
  const AuthTextLink(
      {super.key, required this.label, required this.onTap, this.color});
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor: color ?? context.palette.brand,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Text(
        label,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class AuthOrDivider extends StatelessWidget {
  const AuthOrDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Divider(color: context.palette.border, height: 1)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text('OR',
              style: TextStyle(fontSize: 12, color: context.palette.textMuted)),
        ),
        Expanded(child: Divider(color: context.palette.border, height: 1)),
      ],
    );
  }
}

class AuthSocialButton extends StatelessWidget {
  const AuthSocialButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final Widget icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 50,
      width: double.infinity,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: context.palette.surface,
          side: BorderSide(color: context.palette.border),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            icon,
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: context.palette.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Back chevron used instead of a full app bar on auth screens.
class AuthBackButton extends StatelessWidget {
  const AuthBackButton({super.key, this.onTap});
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onTap ?? () => Navigator.of(context).maybePop(),
      icon: Icon(Icons.arrow_back, color: context.palette.textPrimary, size: 22),
      splashRadius: 22,
    );
  }
}

/// Page indicator dots used by the onboarding carousel.
class OnboardingDots extends StatelessWidget {
  const OnboardingDots({super.key, required this.count, required this.index});
  final int count;
  final int index;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(count, (i) {
        final active = i == index;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          margin: const EdgeInsets.symmetric(horizontal: 4),
          width: active ? 20 : 8,
          height: 8,
          decoration: BoxDecoration(
            color: active ? context.palette.brand : context.palette.borderStrong,
            borderRadius: BorderRadius.circular(4),
          ),
        );
      }),
    );
  }
}

/// Small helper to dismiss the keyboard.
void unfocusKeyboard() => FocusManager.instance.primaryFocus?.unfocus();

const List<BoxShadow> authCardShadow = [
  BoxShadow(color: Color(0x0F1B1440), blurRadius: 24, offset: Offset(0, 10)),
];

const SystemUiOverlayStyle authOverlay = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.dark,
);
