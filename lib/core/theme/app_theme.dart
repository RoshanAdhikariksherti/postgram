import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:postgram/core/design_system/colors.dart';
import 'package:postgram/core/motion/motion.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// AppTheme is the single factory for every theme Postgram renders:
/// light, dark and true-black (OLED), optionally re-tinted with the accent
/// colour stored on the user's account.
///
/// Brand colors are the OFFICIAL Postgram values (never changed):
/// - Primary Violet: #6425ED
/// - Secondary Violet: #713BEE
/// - Accent Purple: #8E54FF
/// - Deep Dark: #151426
/// - Light Background: #F5F3FC
/// - White Surface: #FFFFFF
///
/// Widgets should never hardcode a brightness (see
/// `test/theme_hardcoding_test.dart`); they read [Palette] / `context.palette`
/// or inherit one of the component themes below, which makes a theme switch
/// instant and app-wide.
///
/// Legacy static constants are kept at the bottom of this class so older
/// widgets keep compiling; new code should use [AppTheme.build].
class AppTheme {
  AppTheme._();

  /// Accent used when the account has not chosen one. OFFICIAL: #6425ES
  static const Color defaultAccent = PostgramColors.primaryViolet;

  static ThemeData get lightTheme => build(DesignMode.light);
  static ThemeData get darkTheme => build(DesignMode.dark);
  static ThemeData get oledTheme => build(DesignMode.oled);

  /// Resolve the palette for the theme that is currently rendered.
  static Palette paletteOf(BuildContext context) => Palette.of(context);

  /// True when the rendered theme is dark (dark or OLED).
  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  /// Builds a complete [ThemeData] for [mode], re-tinted with [accent].
  static ThemeData build(DesignMode mode, {Color? accent}) {
    var palette = switch (mode) {
      DesignMode.light => Palette.light,
      DesignMode.dark => Palette.dark,
      DesignMode.oled => Palette.oled,
    };
    if (accent != null) palette = retint(palette, accent);
    final p = palette;
    final isDark = mode != DesignMode.light;
    final hairline = BorderSide(color: p.border, width: DesignTokens.hairline);

    final scheme = ColorScheme(
      brightness: isDark ? Brightness.dark : Brightness.light,
      primary: p.brand,
      onPrimary: p.onBrand,
      primaryContainer: isDark ? p.brandContainer : PostgramColors.primaryLight,
      onPrimaryContainer: isDark ? p.link : p.brand,
      secondary: isDark ? p.link : PostgramColors.secondaryViolet,
      onSecondary: p.onBrand,
      secondaryContainer: isDark ? p.elevated : PostgramColors.lightSurface,
      onSecondaryContainer: p.textPrimary,
      tertiary: p.positive,
      onTertiary: p.onBrand,
      tertiaryContainer: p.positiveSoft,
      onTertiaryContainer: p.textPrimary,
      error: p.negative,
      onError: p.onBrand,
      errorContainer: p.negativeSoft,
      onErrorContainer: p.textPrimary,
      surface: p.surface,
      onSurface: p.textPrimary,
      onSurfaceVariant: p.textSecondary,
      surfaceContainerHighest: p.elevated,
      surfaceContainerHigh: p.card,
      surfaceContainer: p.card,
      surfaceContainerLow: p.surface,
      surfaceContainerLowest: p.background,
      surfaceDim: isDark ? p.background : p.surface,
      surfaceBright: isDark ? p.elevated : p.card,
      surfaceTint: p.brand,
      outline: p.border,
      outlineVariant: p.border,
      shadow: isDark ? const Color(0xFF000000) : const Color(0x33000000),
      scrim: p.scrim,
      inverseSurface: isDark ? DesignTokens.lightCard : DesignTokens.darkCard,
      onInverseSurface: isDark
          ? DesignTokens.lightTextPrimary
          : DesignTokens.darkTextPrimary,
      inversePrimary: isDark ? DesignTokens.lightCard : p.brand,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: isDark ? Brightness.dark : Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: p.background,
      canvasColor: p.background,
      splashFactory: InkSparkle.splashFactory,
      visualDensity: VisualDensity.adaptivePlatformDensity,
      pageTransitionsTheme: postgramPageTransitionsTheme,
    );

    final textTheme = base.textTheme.copyWith(
      displaySmall: TextStyle(
        fontSize: DesignTokens.fontDisplay,
        fontWeight: FontWeight.w800,
        color: p.textPrimary,
        letterSpacing: -0.5,
      ),
      headlineMedium: TextStyle(
        fontSize: DesignTokens.fontTitle,
        fontWeight: FontWeight.w800,
        color: p.textPrimary,
        letterSpacing: -0.4,
      ),
      titleLarge: TextStyle(
        fontSize: DesignTokens.fontHeading,
        fontWeight: FontWeight.w700,
        color: p.textPrimary,
        letterSpacing: -0.2,
      ),
      titleMedium: TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w600,
        color: p.textPrimary,
      ),
      titleSmall: TextStyle(
        fontSize: DesignTokens.fontBody,
        fontWeight: FontWeight.w600,
        color: p.textPrimary,
      ),
      bodyLarge: TextStyle(
        fontSize: DesignTokens.fontBody,
        height: 1.35,
        color: p.textPrimary,
      ),
      bodyMedium: TextStyle(
        fontSize: DesignTokens.fontBodySm,
        height: 1.35,
        color: p.textPrimary,
      ),
      bodySmall: TextStyle(
        fontSize: DesignTokens.fontCaption,
        height: 1.3,
        color: p.textSecondary,
      ),
      labelLarge: TextStyle(
        fontSize: DesignTokens.fontBodySm,
        fontWeight: FontWeight.w600,
        color: p.textPrimary,
      ),
      labelMedium: TextStyle(
        fontSize: DesignTokens.fontCaption,
        fontWeight: FontWeight.w500,
        color: p.textSecondary,
      ),
      labelSmall: TextStyle(
        fontSize: DesignTokens.fontMicro,
        fontWeight: FontWeight.w500,
        color: p.textMuted,
      ),
    );

    OutlineInputBorder outline(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
          borderSide: BorderSide(color: color, width: width),
        );

    return base.copyWith(
      extensions: <ThemeExtension<dynamic>>[p],
      textTheme: textTheme,
      primaryTextTheme: textTheme,
      iconTheme: IconThemeData(color: p.textSecondary, size: 22),
      primaryIconTheme: IconThemeData(color: p.textPrimary, size: 22),
      // Caret + selection must follow the theme or input fields look broken.
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: p.brand,
        selectionColor: p.brand.withValues(alpha: isDark ? 0.32 : 0.22),
        selectionHandleColor: p.brand,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: p.bar.withValues(alpha: 0.85),
        foregroundColor: p.textPrimary,
        surfaceTintColor: Colors.transparent,
        iconTheme: IconThemeData(color: p.textPrimary),
        actionsIconTheme: IconThemeData(color: p.textPrimary),
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: DesignTokens.fontHeading,
          fontWeight: FontWeight.w700,
          color: p.textPrimary,
          letterSpacing: -0.2,
        ),
        shape: Border(
          bottom: BorderSide(color: p.border, width: DesignTokens.hairline),
        ),
      ),
      bottomAppBarTheme: BottomAppBarThemeData(
        color: p.bar,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 64,
      ),
      cardTheme: CardThemeData(
        color: p.card,
        shadowColor: p.shadow,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
          side: hairline,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: p.border,
        thickness: DesignTokens.hairline,
        space: 1,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.overlay,
        surfaceTintColor: Colors.transparent,
        shadowColor: p.shadow,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusXl),
          side: BorderSide(color: p.border),
        ),
        titleTextStyle: TextStyle(
          fontSize: DesignTokens.fontHeading,
          fontWeight: FontWeight.w700,
          color: p.textPrimary,
        ),
        contentTextStyle: TextStyle(
          fontSize: DesignTokens.fontBody,
          color: p.textSecondary,
          height: 1.4,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.overlay,
        modalBackgroundColor: p.overlay,
        modalBarrierColor: p.scrim,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        showDragHandle: true,
        dragHandleColor: p.textMuted,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(DesignTokens.radiusXl),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.surface,
        hintStyle: TextStyle(
          color: p.textMuted,
          fontSize: DesignTokens.fontBody,
        ),
        labelStyle: TextStyle(color: p.textSecondary),
        floatingLabelStyle: TextStyle(color: p.brand),
        helperStyle: TextStyle(color: p.textMuted),
        counterStyle: TextStyle(color: p.textMuted),
        prefixIconColor: p.textMuted,
        suffixIconColor: p.textMuted,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: DesignTokens.space4,
          vertical: DesignTokens.space3,
        ),
        border: outline(p.border),
        enabledBorder: outline(p.border),
        focusedBorder: outline(p.brand, 2),
        errorBorder: outline(p.negative),
        focusedErrorBorder: outline(p.negative, 2),
        disabledBorder: outline(p.border.withValues(alpha: 0.6)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.brand,
          foregroundColor: p.onBrand,
          disabledBackgroundColor: p.subtle,
          disabledForegroundColor: p.textDisabled,
          textStyle: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: DesignTokens.fontBody,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: DesignTokens.space5,
            vertical: DesignTokens.space3 + 2,
          ),
          shape: const StadiumBorder(),
          minimumSize: const Size(0, 44),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: p.card,
          foregroundColor: p.textPrimary,
          disabledForegroundColor: p.textDisabled,
          shadowColor: p.shadow,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          textStyle: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: DesignTokens.fontBody,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: DesignTokens.space5,
            vertical: DesignTokens.space3 + 2,
          ),
          shape: const StadiumBorder(),
          minimumSize: const Size(0, 44),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.textPrimary,
          disabledForegroundColor: p.textDisabled,
          side: BorderSide(color: p.border),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: DesignTokens.fontBody,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: DesignTokens.space5,
            vertical: DesignTokens.space3 + 2,
          ),
          shape: const StadiumBorder(),
          minimumSize: const Size(0, 44),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.brand,
          disabledForegroundColor: p.textDisabled,
          textStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: DesignTokens.fontBodySm,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: DesignTokens.space2,
            vertical: DesignTokens.space1,
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: p.textSecondary,
          disabledForegroundColor: p.textDisabled,
          hoverColor: p.hover,
          focusColor: p.hover,
          highlightColor: p.brand.withValues(alpha: 0.12),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStatePropertyAll<Color>(p.textSecondary),
          side: WidgetStatePropertyAll<BorderSide?>(
            BorderSide(color: p.border),
          ),
          backgroundColor: WidgetStateProperty.resolveWith<Color>(
            (states) => states.contains(WidgetState.selected)
                ? p.brandSoft
                : Colors.transparent,
          ),
          shape: WidgetStatePropertyAll<OutlinedBorder>(const StadiumBorder()),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: p.surface,
        selectedColor: p.brandSoft,
        disabledColor: p.subtle,
        checkmarkColor: p.brand,
        deleteIconColor: p.textMuted,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        side: BorderSide(color: p.border),
        labelStyle: TextStyle(
          fontSize: DesignTokens.fontCaption,
          fontWeight: FontWeight.w600,
          color: p.textSecondary,
        ),
        secondaryLabelStyle: TextStyle(
          fontSize: DesignTokens.fontCaption,
          fontWeight: FontWeight.w600,
          color: p.textPrimary,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: DesignTokens.space2,
          vertical: 2,
        ),
        shape: const StadiumBorder(),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: p.bar,
        indicatorColor: p.brand.withValues(alpha: 0.15),
        surfaceTintColor: Colors.transparent,
        shadowColor: p.shadow,
        height: 64,
        elevation: 0,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: DesignTokens.fontMicro,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? p.brand
                : p.textMuted,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 24,
            color: states.contains(WidgetState.selected)
                ? p.brand
                : p.textMuted,
          ),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: p.bar,
        indicatorColor: p.brand.withValues(alpha: 0.15),
        selectedIconTheme: IconThemeData(color: p.brand),
        unselectedIconTheme: IconThemeData(color: p.textMuted),
        selectedLabelTextStyle: TextStyle(
          color: p.brand,
          fontSize: DesignTokens.fontMicro,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelTextStyle: TextStyle(
          color: p.textMuted,
          fontSize: DesignTokens.fontMicro,
        ),
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: p.overlay,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusXl),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: p.overlay,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shadowColor: p.shadow,
        labelTextStyle: WidgetStatePropertyAll<TextStyle?>(
          TextStyle(fontSize: DesignTokens.fontBody, color: p.textPrimary),
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
          side: BorderSide(color: p.border),
        ),
      ),
      menuTheme: MenuThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll<Color?>(p.overlay),
          surfaceTintColor: const WidgetStatePropertyAll<Color?>(
            Colors.transparent,
          ),
          side: WidgetStatePropertyAll<BorderSide?>(
            BorderSide(color: p.border),
          ),
          shape: WidgetStatePropertyAll<OutlinedBorder?>(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
            ),
          ),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: p.elevated,
          borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
          border: Border.all(color: p.border),
        ),
        textStyle: TextStyle(
          fontSize: DesignTokens.fontCaption,
          color: p.textPrimary,
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: p.brand,
        inactiveTrackColor: p.border,
        thumbColor: p.brand,
        overlayColor: p.brand.withValues(alpha: 0.14),
        valueIndicatorColor: p.elevated,
        valueIndicatorTextStyle: TextStyle(color: p.textPrimary),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith<Color>(
          (states) =>
              states.contains(WidgetState.selected) ? p.brand : p.border,
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith<Color>(
          (states) => states.contains(WidgetState.selected)
              ? p.brand
              : Colors.transparent,
        ),
        checkColor: WidgetStatePropertyAll<Color>(p.onBrand),
        side: BorderSide(color: p.textMuted, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith<Color>(
          (states) =>
              states.contains(WidgetState.selected) ? p.onBrand : p.textMuted,
        ),
        trackColor: WidgetStateProperty.resolveWith<Color>(
          (states) =>
              states.contains(WidgetState.selected) ? p.brand : p.border,
        ),
        trackOutlineColor: const WidgetStatePropertyAll<Color>(
          Colors.transparent,
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: p.brand,
        linearTrackColor: p.border,
        circularTrackColor: p.border,
        refreshBackgroundColor: p.surface,
      ),
      badgeTheme: const BadgeThemeData(
        backgroundColor: PostgramColors.error,
        textColor: Colors.white,
        textStyle: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: p.elevated,
        contentTextStyle: TextStyle(
          color: p.textPrimary,
          fontSize: DesignTokens.fontBodySm,
        ),
        actionTextColor: p.brand,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: p.textPrimary,
        unselectedLabelColor: p.textMuted,
        labelStyle: const TextStyle(
          fontSize: DesignTokens.fontBody,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelStyle: const TextStyle(
          fontSize: DesignTokens.fontBody,
          fontWeight: FontWeight.w500,
        ),
        dividerColor: p.border,
        indicatorColor: p.brand,
        indicatorSize: TabBarIndicatorSize.tab,
        overlayColor: WidgetStatePropertyAll<Color?>(
          p.brand.withValues(alpha: 0.10),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: p.textSecondary,
        textColor: p.textPrimary,
        selectedColor: p.brand,
        tileColor: Colors.transparent,
        selectedTileColor: p.brandSoft,
        titleTextStyle: TextStyle(
          fontSize: DesignTokens.fontBody,
          fontWeight: FontWeight.w500,
          color: p.textPrimary,
        ),
        subtitleTextStyle: TextStyle(
          fontSize: DesignTokens.fontCaption,
          color: p.textSecondary,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: DesignTokens.space4,
        ),
      ),
      dataTableTheme: DataTableThemeData(
        headingRowColor: WidgetStatePropertyAll<Color>(p.subtle),
        dataRowColor: WidgetStatePropertyAll<Color>(p.card),
        headingTextStyle: TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: DesignTokens.fontCaption,
          color: p.textSecondary,
        ),
        dataTextStyle: TextStyle(
          fontSize: DesignTokens.fontBodySm,
          color: p.textPrimary,
        ),
        dividerThickness: 1,
      ),
      expansionTileTheme: ExpansionTileThemeData(
        iconColor: p.textSecondary,
        collapsedIconColor: p.textMuted,
        textColor: p.textPrimary,
        collapsedTextColor: p.textPrimary,
        backgroundColor: p.card,
        collapsedBackgroundColor: p.card,
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStatePropertyAll<Color>(
          p.textMuted.withValues(alpha: 0.45),
        ),
        trackColor: WidgetStatePropertyAll<Color?>(Colors.transparent),
        radius: const Radius.circular(DesignTokens.radiusFull),
        thickness: const WidgetStatePropertyAll<double>(6),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: p.brand,
        foregroundColor: p.onBrand,
        elevation: 3,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusMd + 4),
        ),
      ),
      searchBarTheme: SearchBarThemeData(
        backgroundColor: WidgetStatePropertyAll<Color>(p.surface),
        shadowColor: WidgetStatePropertyAll<Color?>(Colors.transparent),

        elevation: const WidgetStatePropertyAll<double?>(0),
        textStyle: WidgetStatePropertyAll<TextStyle?>(
          TextStyle(color: p.textPrimary, fontSize: DesignTokens.fontBody),
        ),
        hintStyle: WidgetStatePropertyAll<TextStyle?>(
          TextStyle(color: p.textMuted, fontSize: DesignTokens.fontBody),
        ),
        shape: const WidgetStatePropertyAll<OutlinedBorder?>(StadiumBorder()),
      ),
      searchViewTheme: SearchViewThemeData(
        backgroundColor: p.overlay,
        surfaceTintColor: Colors.transparent,
        dividerColor: p.border,
        headerTextStyle: TextStyle(color: p.textPrimary),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: p.overlay,
        dialBackgroundColor: p.subtle,
        dialHandColor: p.brand,
        dialTextColor: p.textPrimary,
        hourMinuteTextColor: p.textPrimary,
        dayPeriodTextColor: p.textSecondary,
        dayPeriodBorderSide: BorderSide(color: p.border),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusXl),
        ),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: p.overlay,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: p.brand,
        headerForegroundColor: p.onBrand,
        dayForegroundColor: WidgetStatePropertyAll<Color?>(p.textPrimary),
        todayForegroundColor: WidgetStatePropertyAll<Color?>(p.brand),
        todayBackgroundColor: WidgetStatePropertyAll<Color?>(p.brandSoft),
        todayBorder: BorderSide(color: p.brand),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusXl),
        ),
      ),
    );
  }

  /// Re-points every brand-derived role at [accent] while leaving surfaces and
  /// text of the mode untouched, so one accent works across light/dark/OLED.
  static Palette retint(Palette base, Color accent) {
    final isDark = base.isDark;
    final hsl = HSLColor.fromColor(accent);
    return base.copyWith(
      brand: accent,
      link: isDark
          ? hsl.withLightness((hsl.lightness + 0.18).clamp(0.0, 0.92)).toColor()
          : accent,
      brandSoft: isDark
          ? Color.alphaBlend(accent.withValues(alpha: 0.22), base.surface)
          : Color.alphaBlend(accent.withValues(alpha: 0.12), base.card),
      brandContainer: isDark
          ? Color.alphaBlend(accent.withValues(alpha: 0.30), base.background)
          : Color.alphaBlend(accent.withValues(alpha: 0.16), base.card),
    );
  }

  // ── Legacy aliases (brightness-free; prefer [Palette]) ────────────────
  static const Color primaryBlue = PostgramColors.primaryViolet;
  static const Color primaryAccent = PostgramColors.secondaryViolet;
  static const Color secondaryCyan = PostgramColors.info;
  static const Color darkBackground = PostgramColors.deepDark;
  static const Color darkSurface = PostgramColors.darkSurface;
  static const Color darkCard = Color(0xFF181C25);
  static const Color darkDivider = PostgramColors.borderDark;
  static const Color lightBackground = PostgramColors.lightBackground;
  static const Color lightSurface = PostgramColors.lightSurface;
  static const Color lightCard = PostgramColors.whiteSurface;
  static const Color lightDivider = PostgramColors.borderLight;

  /// Status-bar / navigation-bar icons that match the rendered brightness.
  static SystemUiOverlayStyle overlayStyleFor(Brightness brightness) =>
      (brightness == Brightness.dark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark)
          .copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarDividerColor: Colors.transparent,
          );
}

enum DesignMode { light, dark, oled }
