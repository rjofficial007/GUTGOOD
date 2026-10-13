import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_palette.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/theme/app_visual_style.dart';
import 'package:gutgood/core/theme/insight_bento_theme.dart';
import 'package:gutgood/core/theme/insight_theme.dart';
import 'package:gutgood/core/utils/accessibility_motion.dart';

const _iosSystemFontFamily = AppTextStyles.systemTextFont;

class AppTheme {
  const AppTheme._();

  // Use the iOS system type aliases without changing platform widget behavior.
  static final bool _usesUnifiedSystemTypography =
      AppVisualStyle.useCupertinoLook;

  static final PageTransitionsTheme _pageTransitionsTheme =
      PageTransitionsTheme(
        builders: {
          for (final platform in TargetPlatform.values)
            platform: _AccessibilityPageTransitionsBuilder(
              const PageTransitionsTheme().builders[platform] ??
                  const ZoomPageTransitionsBuilder(),
            ),
        },
      );

  static ThemeData get lightTheme => ThemeData(
    pageTransitionsTheme: _pageTransitionsTheme,
    useMaterial3: true,
    fontFamily: _usesUnifiedSystemTypography ? _iosSystemFontFamily : null,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    brightness: Brightness.light,
    scaffoldBackgroundColor: AppPalette.gray25,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppPalette.black,
      brightness: Brightness.light,
      surface: AppPalette.white,
      onSurface: AppPalette.black,
      primary: AppPalette.black,
      onPrimary: AppPalette.white,
      secondary: AppPalette.gray600,
      onSecondary: AppPalette.white,
      error: AppPalette.red,
      onError: AppPalette.white,
      outline: AppPalette.gray200,
    ),
    textTheme: AppTextStyles.materialTextTheme(
      primary: AppPalette.black,
      secondary: AppPalette.gray600,
      tertiary: AppPalette.gray500,
    ),
    dividerTheme: const DividerThemeData(
      color: AppPalette.gray100,
      thickness: 1,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: AppPalette.white,
      surfaceTintColor: AppPalette.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      shape: const RoundedRectangleBorder(side: BorderSide.none),
      centerTitle: false,
      titleTextStyle: AppTextStyles.title.copyWith(
        fontFamily: _usesUnifiedSystemTypography ? _iosSystemFontFamily : null,
        color: AppPalette.black,
        fontWeight: FontWeight.w700,
      ),
      toolbarTextStyle: AppTextStyles.bodyLg.copyWith(
        fontFamily: _usesUnifiedSystemTypography ? _iosSystemFontFamily : null,
        color: AppPalette.black,
      ),
      iconTheme: const IconThemeData(color: AppPalette.black),
      systemOverlayStyle: SystemUiOverlayStyle.dark,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      backgroundColor: AppPalette.gray800,
      contentTextStyle: AppTextStyles.footnote.copyWith(
        color: AppPalette.white,
        fontWeight: AppTextWeight.semibold.fontWeight,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppPalette.black,
        foregroundColor: AppPalette.white,
        elevation: 0,
        minimumSize: const Size(double.infinity, 56),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: AppTextStyles.button,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppPalette.black,
        minimumSize: const Size(48, 44),
        textStyle: AppTextStyles.buttonSmall,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(minimumSize: const Size(48, 48), tapTargetSize: MaterialTapTargetSize.padded),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppPalette.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppPalette.gray200),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppPalette.gray200),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppPalette.black, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppPalette.red),
      ),
      hintStyle: AppTextStyles.bodySm.copyWith(color: AppPalette.gray400),
    ),
    extensions: const [
      AppColorScheme.light,
      InsightBentoTheme.light,
      InsightTheme.light,
    ],
  );

  static ThemeData get darkTheme => ThemeData(
    pageTransitionsTheme: _pageTransitionsTheme,
    useMaterial3: true,
    fontFamily: _usesUnifiedSystemTypography ? _iosSystemFontFamily : null,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: AppPalette.darkPrimary,
    colorScheme: const ColorScheme.dark(
      surface: AppPalette.darkSecondary,
      onSurface: AppPalette.darkTextPrimary,
      primary: AppPalette.white,
      onPrimary: AppPalette.black,
      secondary: AppPalette.darkTextSecondary,
      onSecondary: AppPalette.black,
      error: AppPalette.red,
      onError: AppPalette.white,
      outline: AppPalette.darkBorder,
    ),
    textTheme: AppTextStyles.materialTextTheme(
      primary: AppPalette.darkTextPrimary,
      secondary: AppPalette.darkTextSecondary,
      tertiary: AppPalette.darkTextMuted,
    ),
    dividerTheme: const DividerThemeData(
      color: AppPalette.darkBorder,
      thickness: 1,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: AppPalette.darkPrimary,
      surfaceTintColor: AppPalette.darkPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      shape: const RoundedRectangleBorder(side: BorderSide.none),
      centerTitle: false,
      titleTextStyle: AppTextStyles.title.copyWith(
        fontFamily: _usesUnifiedSystemTypography ? _iosSystemFontFamily : null,
        color: AppPalette.darkTextPrimary,
        fontWeight: FontWeight.w700,
      ),
      toolbarTextStyle: AppTextStyles.bodyLg.copyWith(
        fontFamily: _usesUnifiedSystemTypography ? _iosSystemFontFamily : null,
        color: AppPalette.darkTextPrimary,
      ),
      iconTheme: const IconThemeData(color: AppPalette.darkTextPrimary),
      systemOverlayStyle: SystemUiOverlayStyle.light,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      backgroundColor: AppPalette.darkElevated,
      contentTextStyle: AppTextStyles.footnote.copyWith(
        color: AppPalette.darkTextPrimary,
        fontWeight: AppTextWeight.semibold.fontWeight,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppPalette.white,
        foregroundColor: AppPalette.black,
        elevation: 0,
        minimumSize: const Size(double.infinity, 56),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: AppTextStyles.button,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppPalette.darkTextPrimary,
        minimumSize: const Size(48, 44),
        textStyle: AppTextStyles.buttonSmall,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(minimumSize: const Size(48, 48), tapTargetSize: MaterialTapTargetSize.padded),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppPalette.darkSecondary,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppPalette.darkBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppPalette.darkBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppPalette.white, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppPalette.red),
      ),
      hintStyle: AppTextStyles.bodySm.copyWith(
        color: AppPalette.darkTextSecondary,
      ),
    ),
    extensions: const [
      AppColorScheme.dark,
      InsightBentoTheme.dark,
      InsightTheme.dark,
    ],
  );
}

/// Preserves the platform's default route animation unless Reduce Motion is on.
class _AccessibilityPageTransitionsBuilder extends PageTransitionsBuilder {
  const _AccessibilityPageTransitionsBuilder(this._delegate);

  final PageTransitionsBuilder _delegate;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (AccessibilityMotion.shouldReduceMotion(context)) return child;
    return _delegate.buildTransitions<T>(
      route,
      context,
      animation,
      secondaryAnimation,
      child,
    );
  }
}
