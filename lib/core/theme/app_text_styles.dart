import 'package:flutter/material.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';

/// Semantic roles used by the main app's screens. Role sizes, line heights, and system
/// font selection are defined centrally in [AppTextStyles].
enum AppTextRole {
  caption2,
  caption,
  captionComfortable,
  footnote,
  compactFootnote,
  footnoteComfortable,
  compactLabel,
  compactSubheadline,
  subheadline,
  callout,
  body,
  bodyComfortable,
  body18,
  bodyEmphasis,
  title3Compact,
  title3,
  title2Compact,
  title2,
  title1,
  largeTitle,
  display42,
  display44,
  display56,
  metric23,
  metric24,
  metric26,
  metric27,
  metric30,
  metric31,
  metric32,
  metric36,
  metric38,
  metric40,
  metric50,
  metric58,
  metric72,
  metric92,
  metric96,
  metric104,
  metric150,
}

enum AppTextWeight {
  thin,
  extraLight,
  light,
  regular,
  medium,
  semibold,
  bold,
  heavy,
  black,
}

extension AppTextWeightValue on AppTextWeight {
  FontWeight get fontWeight => switch (this) {
    AppTextWeight.thin => FontWeight.w100,
    AppTextWeight.extraLight => FontWeight.w200,
    AppTextWeight.light => FontWeight.w300,
    AppTextWeight.regular => FontWeight.w400,
    AppTextWeight.medium => FontWeight.w500,
    AppTextWeight.semibold => FontWeight.w600,
    AppTextWeight.bold => FontWeight.w700,
    AppTextWeight.heavy => FontWeight.w800,
    AppTextWeight.black => FontWeight.w900,
  };
}

extension AppTextRoleValue on AppTextRole {
  double get fontSize => switch (this) {
    AppTextRole.caption2 => 11,
    AppTextRole.caption => 12,
    AppTextRole.captionComfortable => 12,
    AppTextRole.footnote => 13,
    AppTextRole.compactFootnote => 12.5,
    AppTextRole.footnoteComfortable => 13.5,
    AppTextRole.compactLabel => 14,
    AppTextRole.compactSubheadline => 14.5,
    AppTextRole.subheadline => 15,
    AppTextRole.callout => 16,
    AppTextRole.body => 17,
    AppTextRole.bodyComfortable => 17.5,
    AppTextRole.body18 => 18,
    AppTextRole.bodyEmphasis => 18,
    AppTextRole.title3Compact => 19,
    AppTextRole.title3 => 20,
    AppTextRole.title2Compact => 21,
    AppTextRole.title2 => 22,
    AppTextRole.title1 => 28,
    AppTextRole.largeTitle => 34,
    AppTextRole.display42 => 42,
    AppTextRole.display44 => 44,
    AppTextRole.display56 => 56,
    AppTextRole.metric23 => 23,
    AppTextRole.metric24 => 24,
    AppTextRole.metric26 => 26,
    AppTextRole.metric27 => 27,
    AppTextRole.metric30 => 30,
    AppTextRole.metric31 => 31,
    AppTextRole.metric32 => 32,
    AppTextRole.metric36 => 36,
    AppTextRole.metric38 => 38,
    AppTextRole.metric40 => 40,
    AppTextRole.metric50 => 50,
    AppTextRole.metric58 => 58,
    AppTextRole.metric72 => 72,
    AppTextRole.metric92 => 92,
    AppTextRole.metric96 => 96,
    AppTextRole.metric104 => 104,
    AppTextRole.metric150 => 150,
  };

  /// Neutral by default so role migration never silently increases weight.
  /// The explicit emphasis role is the only role with a heavier default.
  AppTextWeight get defaultWeight => switch (this) {
    AppTextRole.bodyEmphasis => AppTextWeight.semibold,
    _ => AppTextWeight.regular,
  };

  double get lineHeight => switch (this) {
    AppTextRole.caption2 => 1.25,
    AppTextRole.caption => 1.3,
    AppTextRole.captionComfortable => 1.35,
    AppTextRole.footnote => 1.35,
    AppTextRole.compactFootnote => 1.35,
    AppTextRole.footnoteComfortable => 1.4,
    AppTextRole.compactLabel => 1.3,
    AppTextRole.compactSubheadline => 1.4,
    AppTextRole.subheadline => 1.4,
    AppTextRole.callout => 1.4,
    AppTextRole.body => 1.45,
    AppTextRole.bodyComfortable => 1.45,
    AppTextRole.body18 => 1.45,
    AppTextRole.bodyEmphasis => 1.45,
    AppTextRole.title3Compact => 1.25,
    AppTextRole.title3 => 1.3,
    AppTextRole.title2Compact => 1.25,
    AppTextRole.title2 => 1.25,
    AppTextRole.title1 => 1.22,
    AppTextRole.largeTitle => 1.18,
    AppTextRole.display42 => 1.12,
    AppTextRole.display44 => 1.12,
    AppTextRole.display56 => 1.1,
    AppTextRole.metric23 ||
    AppTextRole.metric24 ||
    AppTextRole.metric26 ||
    AppTextRole.metric27 ||
    AppTextRole.metric30 ||
    AppTextRole.metric31 ||
    AppTextRole.metric32 ||
    AppTextRole.metric36 ||
    AppTextRole.metric38 ||
    AppTextRole.metric40 => 1.15,
    AppTextRole.metric50 => 1.1,
    AppTextRole.metric58 || AppTextRole.metric72 => 1.05,
    AppTextRole.metric92 ||
    AppTextRole.metric96 ||
    AppTextRole.metric104 ||
    AppTextRole.metric150 => 1.0,
  };
}

/// iOS-oriented semantic typography tokens for GutGood.
///
/// Sizes are logical points, not viewport units. [Text] and Material/Cupertino
/// controls inherit Flutter's ambient [TextScaler], so iOS Dynamic Type remains
/// active without custom caps or shrink-to-fit behavior. The Cupertino system
/// aliases resolve to SF system text/display faces on Apple platforms; no SF
/// font files are bundled.
class AppTextStyles {
  const AppTextStyles._();

  static const String systemTextFont = 'CupertinoSystemText';
  static const String systemDisplayFont = 'CupertinoSystemDisplay';
  static const TextStyle inheritedStyle = TextStyle();
  static const TextStyle textFamily = TextStyle(fontFamily: systemTextFont);
  static const TextStyle displayFamily = TextStyle(fontFamily: systemDisplayFont);

  /// Builds a style from the central role registry. Screen code should select a
  /// role and only apply state-specific color or emphasis; base size, family,
  /// and line height stay here.
  static TextStyle resolve(
    AppTextRole role, {
    bool? display,
    AppTextWeight? weight,
    double? height,
    double? letterSpacing,
  }) =>
      fromSize(
        role.fontSize,
        display: display ?? (role.fontSize >= 20),
        weight: weight ?? role.defaultWeight,
        height: height ?? role.lineHeight,
        letterSpacing: letterSpacing,
      );

  /// Used only when a component's actual content determines its display size
  /// (for example, a score rendered inside a gauge).
  static TextStyle fromSize(
    double fontSize, {
    bool? display,
    AppTextWeight weight = AppTextWeight.regular,
    double? height,
    double? letterSpacing,
  }) =>
      TextStyle(
        fontFamily: (display ?? (fontSize >= 20))
            ? systemDisplayFont
            : systemTextFont,
        fontSize: fontSize,
        fontWeight: weight.fontWeight,
        height: height ?? _defaultLineHeight(fontSize),
        letterSpacing: letterSpacing,
      );

  static double _defaultLineHeight(double size) => switch (size) {
    >= 120 => 1.0,
    >= 56 => 1.05,
    >= 42 => 1.1,
    >= 34 => 1.18,
    >= 28 => 1.22,
    >= 20 => 1.3,
    >= 17 => 1.45,
    >= 16 => 1.4,
    >= 13 => 1.35,
    _ => 1.3,
  };

  // iOS text-style equivalents. Display and title roles use the system display
  // alias; reading, control, and metadata roles use system text.
  static const TextStyle largeTitle = TextStyle(
    fontFamily: systemDisplayFont,
    fontSize: 34,
    fontWeight: FontWeight.w400,
    height: 1.18,
  );
  static const TextStyle title1 = TextStyle(
    fontFamily: systemDisplayFont,
    fontSize: 28,
    fontWeight: FontWeight.w400,
    height: 1.22,
  );
  static const TextStyle title2 = TextStyle(
    fontFamily: systemDisplayFont,
    fontSize: 22,
    fontWeight: FontWeight.w400,
    height: 1.25,
  );
  static const TextStyle title3 = TextStyle(
    fontFamily: systemDisplayFont,
    fontSize: 20,
    fontWeight: FontWeight.w400,
    height: 1.3,
  );
  static const TextStyle headline = TextStyle(
    fontFamily: systemTextFont,
    fontSize: 17,
    fontWeight: FontWeight.w600,
    height: 1.3,
  );
  static const TextStyle bodyText = TextStyle(
    fontFamily: systemTextFont,
    fontSize: 17,
    fontWeight: FontWeight.w400,
    height: 1.45,
  );
  static const TextStyle callout = TextStyle(
    fontFamily: systemTextFont,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    height: 1.4,
  );
  static const TextStyle subheadline = TextStyle(
    fontFamily: systemTextFont,
    fontSize: 15,
    fontWeight: FontWeight.w400,
    height: 1.4,
  );
  static const TextStyle footnote = TextStyle(
    fontFamily: systemTextFont,
    fontSize: 13,
    fontWeight: FontWeight.w400,
    height: 1.35,
  );
  static const TextStyle caption1 = TextStyle(
    fontFamily: systemTextFont,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 1.3,
  );
  static const TextStyle caption2 = TextStyle(
    fontFamily: systemTextFont,
    fontSize: 11,
    fontWeight: FontWeight.w400,
    height: 1.25,
  );

  // Display art/numerals are intentionally larger than the semantic heading
  // scale. They still use fixed logical points and remain subject to TextScaler.
  static const TextStyle displayHero = TextStyle(
    fontFamily: systemDisplayFont,
    fontSize: 72,
    fontWeight: FontWeight.w700,
    height: 1.05,
  );
  static const TextStyle displayLg = TextStyle(
    fontFamily: systemDisplayFont,
    fontSize: 56,
    fontWeight: FontWeight.w700,
    height: 1.1,
  );
  static const TextStyle displayMd = TextStyle(
    fontFamily: systemDisplayFont,
    fontSize: 44,
    fontWeight: FontWeight.w700,
    height: 1.12,
  );
  static const TextStyle displaySm = largeTitle;

  // Backwards-compatible names map to the semantic scale so existing screens
  // migrate without losing their shared style or Dynamic Type behavior.
  static const TextStyle headingLg = TextStyle(
    fontFamily: systemDisplayFont,
    fontSize: 28,
    fontWeight: FontWeight.w600,
    height: 1.22,
  );
  static const TextStyle headingMd = TextStyle(
    fontFamily: systemDisplayFont,
    fontSize: 22,
    fontWeight: FontWeight.w600,
    height: 1.25,
  );
  static const TextStyle headingSm = TextStyle(
    fontFamily: systemDisplayFont,
    fontSize: 20,
    fontWeight: FontWeight.w600,
    height: 1.3,
  );
  static const TextStyle title = headline;

  static const TextStyle bodyLg = bodyText;
  static const TextStyle body = callout;
  static const TextStyle bodySm = subheadline;

  static const TextStyle label = footnote;
  static const TextStyle labelBold = TextStyle(
    fontFamily: systemTextFont,
    fontSize: 13,
    fontWeight: FontWeight.w600,
    height: 1.35,
  );
  static const TextStyle caption = caption1;
  static const TextStyle captionBold = TextStyle(
    fontFamily: systemTextFont,
    fontSize: 12,
    fontWeight: FontWeight.w600,
    height: 1.3,
  );
  static const TextStyle captionTiny = caption2;
  static const TextStyle captionMicro = caption2;
  static const TextStyle overline = TextStyle(
    fontFamily: systemTextFont,
    fontSize: 11,
    fontWeight: FontWeight.w600,
    height: 1.25,
  );
  static const TextStyle eyebrow = overline;

  static const TextStyle bodyBold = TextStyle(
    fontFamily: systemTextFont,
    fontSize: 17,
    fontWeight: FontWeight.w600,
    height: 1.4,
  );
  static const TextStyle button = TextStyle(
    fontFamily: systemTextFont,
    fontSize: 17,
    fontWeight: FontWeight.w600,
    height: 1.25,
  );
  static const TextStyle buttonSmall = TextStyle(
    fontFamily: systemTextFont,
    fontSize: 15,
    fontWeight: FontWeight.w600,
    height: 1.3,
  );
  static const TextStyle tabLabel = TextStyle(
    fontFamily: systemTextFont,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 1.25,
  );
  static const TextStyle tabLabelSelected = TextStyle(
    fontFamily: systemTextFont,
    fontSize: 12,
    fontWeight: FontWeight.w600,
    height: 1.25,
  );
  static const TextStyle underline = TextStyle(
    fontFamily: systemTextFont,
    decoration: TextDecoration.underline,
  );

  /// Material role mapping backed by the same SF-system semantic scale.
  static TextTheme materialTextTheme({
    required Color primary,
    required Color secondary,
    required Color tertiary,
  }) => TextTheme(
    displayLarge: largeTitle.copyWith(color: primary),
    displayMedium: title1.copyWith(color: primary),
    displaySmall: title2.copyWith(color: primary),
    headlineLarge: headingSm.copyWith(color: primary),
    headlineMedium: headline.copyWith(color: primary),
    headlineSmall: subheadline.copyWith(
      color: primary,
      fontWeight: FontWeight.w600,
    ),
    titleLarge: headingMd.copyWith(color: primary),
    titleMedium: headingSm.copyWith(color: primary),
    titleSmall: headline.copyWith(color: primary),
    bodyLarge: bodyText.copyWith(color: primary),
    bodyMedium: callout.copyWith(color: primary),
    bodySmall: subheadline.copyWith(color: secondary),
    labelLarge: button.copyWith(color: primary),
    labelMedium: footnote.copyWith(color: secondary),
    labelSmall: caption1.copyWith(color: tertiary),
  );

  // Legacy aliases retained for existing call sites.
  static const TextStyle h1 = displaySm;
  static const TextStyle h2 = headingMd;
  static const TextStyle h3 = title;
}

/// Color-aware app accessors for the centralized semantic typography roles.
extension AppTextStylesX on BuildContext {
  TextStyle get displayHero => AppTextStyles.displayHero.copyWith(color: appColorScheme.textPrimary);
  TextStyle get displayLg => AppTextStyles.displayLg.copyWith(color: appColorScheme.textPrimary);
  TextStyle get displayMd => AppTextStyles.displayMd.copyWith(color: appColorScheme.textPrimary);
  TextStyle get displaySm => AppTextStyles.displaySm.copyWith(color: appColorScheme.textPrimary);

  TextStyle get headingLg => AppTextStyles.headingLg.copyWith(color: appColorScheme.textPrimary);
  TextStyle get headingMd => AppTextStyles.headingMd.copyWith(color: appColorScheme.textPrimary);
  TextStyle get headingSm => AppTextStyles.headingSm.copyWith(color: appColorScheme.textPrimary);

  TextStyle get title => AppTextStyles.title.copyWith(color: appColorScheme.textPrimary);

  TextStyle get bodyLg => AppTextStyles.bodyLg.copyWith(color: appColorScheme.textPrimary);
  TextStyle get body => AppTextStyles.body.copyWith(color: appColorScheme.textPrimary);
  TextStyle get bodySm => AppTextStyles.bodySm.copyWith(color: appColorScheme.textPrimary);

  TextStyle get h1 => AppTextStyles.h1.copyWith(color: appColorScheme.textPrimary);
  TextStyle get h2 => AppTextStyles.h2.copyWith(color: appColorScheme.textPrimary);
  TextStyle get h3 => AppTextStyles.h3.copyWith(color: appColorScheme.textPrimary);

  TextStyle get label => AppTextStyles.label.copyWith(color: appColorScheme.textPrimary);
  TextStyle get labelBold => AppTextStyles.labelBold.copyWith(color: appColorScheme.textPrimary);
  TextStyle get caption => AppTextStyles.caption.copyWith(color: appColorScheme.textSecondary);
  TextStyle get captionBold => AppTextStyles.captionBold.copyWith(color: appColorScheme.textSecondary);
  TextStyle get captionTiny => AppTextStyles.captionTiny.copyWith(color: appColorScheme.textSecondary);
  TextStyle get captionMicro => AppTextStyles.captionMicro.copyWith(color: appColorScheme.textMuted);
  TextStyle get overline => AppTextStyles.overline.copyWith(color: appColorScheme.textMuted);
  TextStyle get eyebrow => AppTextStyles.eyebrow.copyWith(color: appColorScheme.textMuted);

  TextStyle get bodyBold => AppTextStyles.bodyBold.copyWith(color: appColorScheme.textPrimary);
  TextStyle get underline => AppTextStyles.underline.copyWith(color: appColorScheme.textPrimary);
}
