import 'package:flutter/material.dart';
import 'package:postgram/core/design_system/colors.dart';
// Official Postgram brand colors (never changed):
/// - Primary Violet: #6425ED
/// - Secondary Violet: #713BEE
/// - Accent Purple: #8E54FF
/// - Deep Dark: #151426
/// - Light Background: #F5F3FC
/// - White Surface: #FFFFFF
///
/// Every *role* (background, surface, card, text, border, state) exists once
/// per supported mode (light / dark / OLED) inside [Palette]. Widgets must read
/// a role through [Palette.of] / `context.palette` (or the legacy aliases on
/// [Pal]) so that a theme switch propagates at runtime instead of freezing a
/// single-brightness color into the widget tree.
///
/// Derived from a study of fwitter (social feed density, night-mode dims),
/// fedi (timeline readability), flutter_shadcn_ui (neutral surfaces, subtle
/// borders, pill components) and real-world product UX patterns
/// (X, Instagram, Threads, Telegram, WhatsApp).
///
/// The `shadcn_ui` pub package requires Flutter >= 3.47 while this project
/// targets Flutter 3.41, so its visual language is ported manually through
/// these tokens instead of adding the dependency.
abstract final class DesignTokens {
  // ── Brand ─────────────────────────────────────────────────────────────
  /// Postgram brand violet - OFFICIAL: #6425ED
  static const Color brand = PostgramColors.primaryViolet;

  /// Brand dim variant - Derived from official palette
  static const Color brandDim = PostgramColors.secondaryViolet;

  /// Brand soft variant - For lighter accents
  static const Color brandSoft = PostgramColors.accentPurple;

  /// Brand container - Dark violet for containers
  static const Color brandContainer = Color(0xFF241F44);

  /// Legacy alias kept so existing screens pick up the new brand color.
  static const Color primaryBlue = brand;

  // Semantic accents
  static const Color success = PostgramColors.success;
  static const Color warning = PostgramColors.warning;
  static const Color danger = PostgramColors.error;
  static const Color info = PostgramColors.info;

  // ── Dark palette (dim mode, fwitter-night inspired) ────────────────────
  /// Updated to use official Deep Dark: #151426
  static const Color darkBackground = PostgramColors.deepDark;

  /// Dark surface - Slightly lighter than background
  static const Color darkSurface = PostgramColors.darkSurface;

  /// Dark card - For elevated surfaces in dark mode
  static const Color darkCard = Color(0xFF181C25);

  /// Dark elevated - More elevated surfaces
  static const Color darkElevated = PostgramColors.darkElevated;

  /// Dark border - Subtle border color
  static const Color darkBorder = PostgramColors.borderDark;

  /// Dark text colors
  static const Color darkTextPrimary = PostgramColors.textPrimaryDark;
  static const Color darkTextSecondary = PostgramColors.textSecondaryDark;
  static const Color darkTextMuted = PostgramColors.textMutedDark;
  static const Color darkTextDisabled = PostgramColors.textDisabledDark;

  /// Dark role extras
  static const Color darkBorderStrong = Color(0xFF3A4150);
  static const Color darkSubtle = Color(0xFF22222E);
  static const Color darkHover = Color(0xFF262B36);
  static const Color darkSkeleton = Color(0xFF232733);
  static const Color darkOverlay = Color(0xFF20242F);
  static const Color darkBar = PostgramColors.deepDark;
  static const Color darkPositiveSoft = Color(0xFF17342A);
  static const Color darkNegativeSoft = Color(0xFF3A1A1D);
  static const Color darkCautionSoft = Color(0xFF3A2F18);
  static const Color darkInfoSoft = Color(0xFF14283C);

  // ── True-black (OLED) palette ─────────────────────────────────────────
  static const Color oledBackground = Color(0xFF000000);
  static const Color oledSurface = Color(0xFF0A0A0A);
  static const Color oledCard = Color(0xFF111111);
  static const Color oledElevated = Color(0xFF1A1A1A);
  static const Color oledOverlay = Color(0xFF141414);
  static const Color oledSubtle = Color(0xFF161616);
  static const Color oledHover = Color(0xFF1F1F1F);
  static const Color oledSkeleton = Color(0xFF191919);
  static const Color oledBorderStrong = Color(0xFF2E3440);

  // ── Light palette ──────────────────────────────────────────────────────
  /// Updated to use official Light Background: #F5F3FC
  static const Color lightBackground = PostgramColors.lightBackground;

  /// Light surface - Slightly darker than background
  static const Color lightSurface = PostgramColors.lightSurface;

  /// Light card - White surface
  static const Color lightCard = PostgramColors.whiteSurface;

  /// Light border - Subtle border color
  static const Color lightBorder = PostgramColors.borderLight;

  /// Light text colors
  static const Color lightTextPrimary = PostgramColors.textPrimaryLight;
  static const Color lightTextSecondary = PostgramColors.textSecondaryLight;
  static const Color lightTextMuted = PostgramColors.textMutedLight;
  static const Color lightTextDisabled = PostgramColors.textDisabledLight;

  /// Elevation tints
  static const Color shadowLightColor = PostgramColors.shadowLight;
  static const Color shadowDarkColor = PostgramColors.shadowDark;

  /// Light role extras
  static const Color lightBorderStrong = Color(0xFFD6D3E6);
  static const Color lightSubtle = Color(0xFFEFEDF8);
  static const Color lightHover = Color(0xFFE9E6F5);
  static const Color lightSkeleton = Color(0xFFEAE8F4);
  static const Color lightOverlay = Color(0xFFFFFFFF);
  static const Color lightBar = PostgramColors.whiteSurface;
  static const Color lightPositiveSoft = Color(0xFFDDF8EA);
  static const Color lightNegativeSoft = Color(0xFFFDE7E8);
  static const Color lightCautionSoft = Color(0xFFFDF3DF);
  static const Color lightInfoSoft = Color(0xFFE3F1FF);

  /// Content painted on top of brand-filled controls. The brand violet is the
  /// same in every mode, so its foreground stays white everywhere too.
  static const Color onBrand = Colors.white;

  /// Content painted on top of photos, videos, stories and camera previews.
  /// Media is authored dark, so this foreground is deliberately constant —
  /// use it (never [Palette.textPrimary]) for chrome sitting on media.
  static const Color onMedia = Colors.white;

  // ── Spacing scale (4pt grid) ───────────────────────────────────────────
  static const double space1 = 4;
  static const double space2 = 8;
  static const double space3 = 12;
  static const double space4 = 16;
  static const double space5 = 20;
  static const double space6 = 24;
  static const double space8 = 32;
  static const double space10 = 40;

  // ── Radius scale ───────────────────────────────────────────────────────
  static const double radiusSm = 8;
  static const double radiusMd = 12;
  static const double radiusLg = 16;
  static const double radiusXl = 20;
  static const double radiusFull = 999;

  // ── Elevation & borders ────────────────────────────────────────────────
  static const double hairline = 1.0;

  // ── Layout metrics ─────────────────────────────────────────────────────
  static const double railWidth = 72; // icon-only left rail (tablet)
  static const double sidebarWidth = 244; // labelled sidebar (desktop)
  static const double rightPanelWidth = 330; // discovery panel (wide)
  static const double contentMaxWidth = 640; // timeline column

  // ── Typography scale ───────────────────────────────────────────────────
  static const double fontDisplay = 32;
  static const double fontTitle = 24;
  static const double fontHeading = 20;
  static const double fontBody = 15.5;
  static const double fontBodySm = 13.5;
  static const double fontCaption = 12;
  static const double fontMicro = 11;
}

/// Semantic palette resolved per-brightness so widgets can adapt without
/// referencing AppTheme statics.
///
/// Read it with `context.palette` (see [PaletteOnBuildContext]) or
/// [Palette.of]. Every field has a light, dark and OLED value, so a widget
/// that resolves a token here repaints correctly whenever the app's
/// [ThemeMode] or the platform brightness changes.
class Palette extends ThemeExtension<Palette> {
  // ── Core surfaces ──────────────────────────────────────────────────────
  final Color background;
  final Color surface;
  final Color card;
  final Color elevated;

  /// Raised chrome: menus, popovers, bottom sheets, command palettes.
  final Color overlay;

  /// Translucent app bars / navigation bars.
  final Color bar;

  // ── Lines & fills ──────────────────────────────────────────────────────
  final Color border;
  final Color borderStrong;

  /// Low-emphasis fill for chips, table rows, secondary buttons.
  final Color subtle;

  /// Pointer/press fill.
  final Color hover;

  /// Base color of a shimmer/skeleton placeholder.
  final Color skeleton;

  final Color shadow;

  /// Modal barrier behind dialogs, sheets and route transitions.
  final Color scrim;

  // ── Text ───────────────────────────────────────────────────────────────
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color textDisabled;

  /// Always light: text/icons painted over media (photos, videos, camera).
  final Color onMedia;

  // ── Brand ──────────────────────────────────────────────────────────────
  final Color brand;

  /// Foreground for brand-filled controls (white in every mode).
  final Color onBrand;

  /// Faint brand wash used behind icons, unread states, soft buttons.
  final Color brandSoft;
  final Color brandContainer;
  final Color link;

  // ── State ──────────────────────────────────────────────────────────────
  final Color positive;
  final Color positiveSoft;
  final Color negative;
  final Color negativeSoft;
  final Color caution;
  final Color cautionSoft;
  final Color info;
  final Color infoSoft;

  /// Which mode this palette was built for; used by widgets that need to
  /// change alpha instead of hue (borders, dividers, scrims).
  final Brightness brightness;

  const Palette({
    required this.background,
    required this.surface,
    required this.card,
    required this.elevated,
    this.overlay = DesignTokens.lightOverlay,
    this.bar = DesignTokens.lightBar,
    required this.border,
    this.borderStrong = DesignTokens.lightBorderStrong,
    this.subtle = DesignTokens.lightSubtle,
    this.hover = DesignTokens.lightHover,
    this.skeleton = DesignTokens.lightSkeleton,
    this.shadow = DesignTokens.shadowLightColor,
    this.scrim = const Color(0x66000000),
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    this.textDisabled = DesignTokens.lightTextDisabled,
    this.onMedia = DesignTokens.onMedia,
    required this.brand,
    this.onBrand = DesignTokens.onBrand,
    this.brandSoft = PostgramColors.primary50,
    this.brandContainer = DesignTokens.brandContainer,
    this.link = DesignTokens.brand,
    this.positive = DesignTokens.success,
    this.positiveSoft = DesignTokens.lightPositiveSoft,
    this.negative = DesignTokens.danger,
    this.negativeSoft = DesignTokens.lightNegativeSoft,
    this.caution = DesignTokens.warning,
    this.cautionSoft = DesignTokens.lightCautionSoft,
    this.info = DesignTokens.info,
    this.infoSoft = DesignTokens.lightInfoSoft,
    this.brightness = Brightness.light,
  });

  bool get isDark => brightness == Brightness.dark;

  /// Border with the mode's usual stroke alpha applied — for hairlines that
  /// should stay subtle over any surface.
  Color get divider => border;

  /// Brand gradient (brand -> link).
  LinearGradient get brandGradient => LinearGradient(
        colors: [brand, link],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );

  /// Media ink gradient for text/control scrim overlays on top of photos/videos.
  LinearGradient get mediaInk => const LinearGradient(
        colors: [Color(0x00000000), Color(0xCC000000)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      );

  /// Fixed white text/icon color for media (video/stories overlay).
  Color get videoText => onMedia;

  /// Pick a readable foreground for an arbitrary fill (used by chips and
  /// avatars whose color comes from data, e.g. a user-chosen accent).
  Color foregroundFor(Color background) =>
      ThemeData.estimateBrightnessForColor(background) == Brightness.dark
          ? onMedia
          : DesignTokens.lightTextPrimary;

  /// Blend [color] into the current surface, so data-driven tints (tag
  /// colors, category hues) keep working in both modes.
  Color tint(Color color, [double amount = 0.12]) =>
      Color.alphaBlend(color.withValues(alpha: amount.clamp(0.0, 1.0)), surface);

  @override
  Palette copyWith({
    Color? background,
    Color? surface,
    Color? card,
    Color? elevated,
    Color? overlay,
    Color? bar,
    Color? border,
    Color? borderStrong,
    Color? subtle,
    Color? hover,
    Color? skeleton,
    Color? shadow,
    Color? scrim,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? textDisabled,
    Color? onMedia,
    Color? brand,
    Color? onBrand,
    Color? brandSoft,
    Color? brandContainer,
    Color? link,
    Color? positive,
    Color? positiveSoft,
    Color? negative,
    Color? negativeSoft,
    Color? caution,
    Color? cautionSoft,
    Color? info,
    Color? infoSoft,
    Brightness? brightness,
  }) =>
      Palette(
        background: background ?? this.background,
        surface: surface ?? this.surface,
        card: card ?? this.card,
        elevated: elevated ?? this.elevated,
        overlay: overlay ?? this.overlay,
        bar: bar ?? this.bar,
        border: border ?? this.border,
        borderStrong: borderStrong ?? this.borderStrong,
        subtle: subtle ?? this.subtle,
        hover: hover ?? this.hover,
        skeleton: skeleton ?? this.skeleton,
        shadow: shadow ?? this.shadow,
        scrim: scrim ?? this.scrim,
        textPrimary: textPrimary ?? this.textPrimary,
        textSecondary: textSecondary ?? this.textSecondary,
        textMuted: textMuted ?? this.textMuted,
        textDisabled: textDisabled ?? this.textDisabled,
        onMedia: onMedia ?? this.onMedia,
        brand: brand ?? this.brand,
        onBrand: onBrand ?? this.onBrand,
        brandSoft: brandSoft ?? this.brandSoft,
        brandContainer: brandContainer ?? this.brandContainer,
        link: link ?? this.link,
        positive: positive ?? this.positive,
        positiveSoft: positiveSoft ?? this.positiveSoft,
        negative: negative ?? this.negative,
        negativeSoft: negativeSoft ?? this.negativeSoft,
        caution: caution ?? this.caution,
        cautionSoft: cautionSoft ?? this.cautionSoft,
        info: info ?? this.info,
        infoSoft: infoSoft ?? this.infoSoft,
        brightness: brightness ?? this.brightness,
      );

  @override
  Palette lerp(covariant Palette? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return Palette(
      background: mix(background, other.background),
      surface: mix(surface, other.surface),
      card: mix(card, other.card),
      elevated: mix(elevated, other.elevated),
      overlay: mix(overlay, other.overlay),
      bar: mix(bar, other.bar),
      border: mix(border, other.border),
      borderStrong: mix(borderStrong, other.borderStrong),
      subtle: mix(subtle, other.subtle),
      hover: mix(hover, other.hover),
      skeleton: mix(skeleton, other.skeleton),
      shadow: mix(shadow, other.shadow),
      scrim: mix(scrim, other.scrim),
      textPrimary: mix(textPrimary, other.textPrimary),
      textSecondary: mix(textSecondary, other.textSecondary),
      textMuted: mix(textMuted, other.textMuted),
      textDisabled: mix(textDisabled, other.textDisabled),
      onMedia: mix(onMedia, other.onMedia),
      brand: mix(brand, other.brand),
      onBrand: mix(onBrand, other.onBrand),
      brandSoft: mix(brandSoft, other.brandSoft),
      brandContainer: mix(brandContainer, other.brandContainer),
      link: mix(link, other.link),
      positive: mix(positive, other.positive),
      positiveSoft: mix(positiveSoft, other.positiveSoft),
      negative: mix(negative, other.negative),
      negativeSoft: mix(negativeSoft, other.negativeSoft),
      caution: mix(caution, other.caution),
      cautionSoft: mix(cautionSoft, other.cautionSoft),
      info: mix(info, other.info),
      infoSoft: mix(infoSoft, other.infoSoft),
      brightness: t < 0.5 ? brightness : other.brightness,
    );
  }

  static const Palette dark = Palette(
    background: DesignTokens.darkBackground,
    surface: DesignTokens.darkSurface,
    card: DesignTokens.darkCard,
    elevated: DesignTokens.darkElevated,
    overlay: DesignTokens.darkOverlay,
    bar: DesignTokens.darkBar,
    border: DesignTokens.darkBorder,
    borderStrong: DesignTokens.darkBorderStrong,
    subtle: DesignTokens.darkSubtle,
    hover: DesignTokens.darkHover,
    skeleton: DesignTokens.darkSkeleton,
    shadow: DesignTokens.shadowDarkColor,
    scrim: Color(0x99000000),
    textPrimary: DesignTokens.darkTextPrimary,
    textSecondary: DesignTokens.darkTextSecondary,
    textMuted: DesignTokens.darkTextMuted,
    textDisabled: DesignTokens.darkTextDisabled,
    brand: DesignTokens.brand,
    brandSoft: DesignTokens.brandContainer,
    brandContainer: DesignTokens.brandContainer,
    link: DesignTokens.brandSoft,
    positiveSoft: DesignTokens.darkPositiveSoft,
    negativeSoft: DesignTokens.darkNegativeSoft,
    cautionSoft: DesignTokens.darkCautionSoft,
    infoSoft: DesignTokens.darkInfoSoft,
    brightness: Brightness.dark,
  );

  static const Palette oled = Palette(
    background: DesignTokens.oledBackground,
    surface: DesignTokens.oledSurface,
    card: DesignTokens.oledCard,
    elevated: DesignTokens.oledElevated,
    overlay: DesignTokens.oledOverlay,
    bar: DesignTokens.oledBackground,
    border: DesignTokens.darkBorder,
    borderStrong: DesignTokens.oledBorderStrong,
    subtle: DesignTokens.oledSubtle,
    hover: DesignTokens.oledHover,
    skeleton: DesignTokens.oledSkeleton,
    shadow: DesignTokens.shadowDarkColor,
    scrim: Color(0xB3000000),
    textPrimary: DesignTokens.darkTextPrimary,
    textSecondary: DesignTokens.darkTextSecondary,
    textMuted: DesignTokens.darkTextMuted,
    textDisabled: DesignTokens.darkTextDisabled,
    brand: DesignTokens.brand,
    link: PostgramColors.accentPurple, // Softer for OLED
    brandSoft: DesignTokens.brandContainer,
    brandContainer: DesignTokens.brandContainer,
    positiveSoft: DesignTokens.darkPositiveSoft,
    negativeSoft: DesignTokens.darkNegativeSoft,
    cautionSoft: DesignTokens.darkCautionSoft,
    infoSoft: DesignTokens.darkInfoSoft,
    brightness: Brightness.dark,
  );

  static const Palette light = Palette(
    background: DesignTokens.lightBackground,
    surface: DesignTokens.lightSurface,
    card: DesignTokens.lightCard,
    elevated: DesignTokens.lightCard,
    overlay: DesignTokens.lightOverlay,
    bar: DesignTokens.lightBar,
    border: DesignTokens.lightBorder,
    borderStrong: DesignTokens.lightBorderStrong,
    subtle: DesignTokens.lightSubtle,
    hover: DesignTokens.lightHover,
    skeleton: DesignTokens.lightSkeleton,
    shadow: DesignTokens.shadowLightColor,
    scrim: Color(0x66000000),
    textPrimary: DesignTokens.lightTextPrimary,
    textSecondary: DesignTokens.lightTextSecondary,
    textMuted: DesignTokens.lightTextMuted,
    textDisabled: DesignTokens.lightTextDisabled,
    brand: DesignTokens.brand,
    brandSoft: PostgramColors.primary50,
    brandContainer: PostgramColors.primaryLight,
    positiveSoft: DesignTokens.lightPositiveSoft,
    negativeSoft: DesignTokens.lightNegativeSoft,
    cautionSoft: DesignTokens.lightCautionSoft,
    infoSoft: DesignTokens.lightInfoSoft,
    brightness: Brightness.light,
  );

  static Palette of(BuildContext context) =>
      Theme.of(context).extension<Palette>() ??
      (Theme.of(context).brightness == Brightness.dark ? dark : light);
}

/// Convenience accessor so widgets can read the resolved palette with
/// `context.palette` instead of repeating [Palette.of].
extension PaletteOnBuildContext on BuildContext {
  Palette get palette => Palette.of(this);

  /// True when the *rendered* theme is dark (handles light/dark/OLED and
  /// "follow system" in one call).
  bool get isDarkMode => Theme.of(this).brightness == Brightness.dark;
}

/// Brightness-aware mirror of the legacy single-brightness statics.
///
/// The app was authored dark-first, so thousands of widgets reference tokens
/// such as `PostgramColors.deepDark`, `PostgramColors.whiteSurface` or
/// `AppColors.textMutedLight`. Those names bake one brightness into the tree:
/// they never repaint, and half of them are the wrong brightness half the
/// time. [Pal] keeps the *same member names* but resolves each one against the
/// active [Palette], so a call site converts mechanically:
///
/// ```dart
/// // before  (wrong in one of the two modes, never repaints)
/// color: PostgramColors.whiteSurface,
/// // after   (correct in light, dark and OLED; repaints on theme change)
/// color: pal(context).whiteSurface,
/// ```
///
/// Prefer the semantic names ([palette]) in new code; use [Pal] when porting
/// an existing call site so the diff stays reviewable.
final class Pal {
  const Pal(this.palette, this.brightness, this.scheme);

  final Palette palette;
  final Brightness brightness;
  final ColorScheme scheme;

  bool get isDark => brightness == Brightness.dark;

  // ── Semantic shortcuts ─────────────────────────────────────────────────
  Color get background => palette.background;
  Color get surface => palette.surface;
  Color get card => palette.card;
  Color get elevated => palette.elevated;
  Color get overlay => palette.overlay;
  Color get bar => palette.bar;
  Color get border => palette.border;
  Color get textPrimary => palette.textPrimary;
  Color get textSecondary => palette.textSecondary;
  Color get textMuted => palette.textMuted;
  Color get brand => palette.brand;

  // ── Legacy PostgramColors / AppColors aliases ──────────────────────────
  Color get deepDark => palette.background;
  Color get darkBackground => palette.background;
  Color get lightBackground => palette.background;
  Color get backgroundPrimaryLight => palette.background;
  Color get backgroundPrimaryDark => palette.background;

  Color get darkSurface => palette.surface;
  Color get surfaceDark => palette.surface;
  Color get lightSurface => palette.surface;
  Color get surfaceVariantLight => palette.surface;
  Color get surfaceVariantDark => palette.surface;
  Color get surfaceLight => palette.card;
  Color get whiteSurface => palette.card;

  Color get darkElevated => palette.elevated;
  Color get surfaceContainerHighestLight => palette.elevated;
  Color get surfaceContainerHighestDark => palette.elevated;
  Color get darkCard => palette.card;

  Color get borderDark => palette.border;
  Color get borderLight => palette.border;
  Color get borderVariantLight => palette.border;
  Color get borderVariantDark => palette.border;
  Color get divider => palette.divider;

  Color get textPrimaryDark => palette.textPrimary;
  Color get textPrimaryLight => palette.textPrimary;
  Color get primaryText => palette.textPrimary;
  Color get text => palette.textPrimary;
  Color get darkText => palette.textPrimary;
  Color get textSecondaryDark => palette.textSecondary;
  Color get textSecondaryLight => palette.textSecondary;
  Color get secondaryText => palette.textSecondary;
  Color get textMutedDark => palette.textMuted;
  Color get textMutedLight => palette.textMuted;
  Color get textDisabledDark => palette.textDisabled;
  Color get textDisabledLight => palette.textDisabled;
  Color get textTertiaryDark => palette.textMuted;
  Color get textTertiaryLight => palette.textMuted;

  Color get gray => palette.textMuted;
  Color get grayDark => palette.textSecondary;
  Color get grayLight => palette.borderStrong;
  Color get grayExtraLight => palette.subtle;

  Color get shadow => palette.shadow;
  Color get shadowLight => palette.shadow;
  Color get shadowDark => palette.shadow;
  Color get scrim => palette.scrim;
  Color get subtle => palette.subtle;
  Color get hover => palette.hover;
  Color get skeleton => palette.skeleton;

  Color get onPrimary => palette.onBrand;
  Color get onError => palette.onBrand;
  Color get onBrand => palette.onBrand;
  Color get onMedia => palette.onMedia;

  Color get success => palette.positive;
  Color get positive => palette.positive;
  Color get positiveSoft => palette.positiveSoft;
  Color get success100 => palette.positiveSoft;
  Color get error => palette.negative;
  Color get danger => palette.negative;
  Color get negative => palette.negative;
  Color get negativeSoft => palette.negativeSoft;
  Color get error100 => palette.negativeSoft;
  Color get warning => palette.caution;
  Color get caution => palette.caution;
  Color get cautionSoft => palette.cautionSoft;
  Color get info => palette.info;
  Color get infoSoft => palette.infoSoft;

  Color get primary => palette.brand;
  Color get primaryViolet => palette.brand;
  Color get primary500 => palette.brand;
  Color get primary50 => palette.brandSoft;
  Color get primary100 => palette.brandSoft;
  Color get primaryLight => palette.brandSoft;
  Color get accentPurple => palette.link;
  Color get secondaryViolet => palette.brand;
  Color get brandContainer => palette.brandContainer;

  /// Brand gradient, rebuilt from the accent the user picked when the theme
  /// was built (see `AppTheme.build`), so it follows Appearance settings.
  LinearGradient get brandGradient => palette.brandGradient;
  LinearGradient get mediaInk => palette.mediaInk;
  Color get videoText => palette.videoText;

  static Pal of(BuildContext context) => Pal(
        Palette.of(context),
        Theme.of(context).brightness,
        Theme.of(context).colorScheme,
      );
}

/// Resolve the brightness-aware token mirror for [context].
Pal pal(BuildContext context) => Pal.of(context);

/// Same mirror available as `context.tk.deepDark` for call sites that already
/// use a `context.` chain.
extension PalOnBuildContext on BuildContext {
  Pal get tk => Pal.of(this);
}
