import 'package:flutter/material.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';

/// Semantic type roles used throughout the app.
enum AppTextRole {
  caption,
  footnote,
  label,
  bodySmall,
  body,
  bodyEmphasis,
  titleSmall,
  titleMedium,
  titleLarge,
  display,
  displayLarge,
  displayXL,
  metricSmall,
  metricMedium,
  metricLarge,
  metricXL,
  metricXXL,
  metricDisplay,
  metricHero,
  metricMax,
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
  /// Resolve only to faces registered by the app. The font family ships 400,
  /// 500, 600, 700, and 800; the old light weights now use regular text.
  FontWeight get fontWeight => switch (this) {
    AppTextWeight.thin || AppTextWeight.extraLight || AppTextWeight.light || AppTextWeight.regular => FontWeight.w400,
    AppTextWeight.medium => FontWeight.w500,
    AppTextWeight.semibold => FontWeight.w600,
    AppTextWeight.bold => FontWeight.w700,
    AppTextWeight.heavy || AppTextWeight.black => FontWeight.w800,
  };
}

extension AppTextRoleValue on AppTextRole {
  /// Metric roles share a small set of display steps so dashboards keep
  /// hierarchy without one-off sizes.
  double get fontSize => switch (this) {
    AppTextRole.caption => 11,
    AppTextRole.footnote || AppTextRole.label => 12,
    AppTextRole.bodySmall => 13,
    AppTextRole.body || AppTextRole.bodyEmphasis => 15,
    AppTextRole.titleSmall => 17,
    AppTextRole.titleMedium => 21,
    AppTextRole.titleLarge => 27,
    AppTextRole.display => 33,
    AppTextRole.displayLarge => 39,
    AppTextRole.displayXL => 47,
    AppTextRole.metricSmall => 23,
    AppTextRole.metricMedium => 27,
    AppTextRole.metricLarge => 31,
    AppTextRole.metricXL => 39,
    AppTextRole.metricXXL => 47,
    AppTextRole.metricDisplay => 63,
    AppTextRole.metricHero => 79,
    AppTextRole.metricMax => 95,
  };

  AppTextWeight get defaultWeight => switch (this) {
    AppTextRole.bodyEmphasis ||
    AppTextRole.titleSmall ||
    AppTextRole.titleMedium ||
    AppTextRole.titleLarge ||
    AppTextRole.display ||
    AppTextRole.displayLarge ||
    AppTextRole.displayXL ||
    AppTextRole.metricSmall ||
    AppTextRole.metricMedium ||
    AppTextRole.metricLarge ||
    AppTextRole.metricXL ||
    AppTextRole.metricXXL ||
    AppTextRole.metricDisplay ||
    AppTextRole.metricHero ||
    AppTextRole.metricMax => AppTextWeight.semibold,
    _ => AppTextWeight.regular,
  };

  double get lineHeight => switch (this) {
    AppTextRole.caption || AppTextRole.footnote || AppTextRole.label => 1.4,
    AppTextRole.bodySmall || AppTextRole.body || AppTextRole.bodyEmphasis => 1.5,
    AppTextRole.titleSmall => 1.2,
    AppTextRole.titleMedium => 1.2,
    AppTextRole.titleLarge => 1.2,
    AppTextRole.display ||
    AppTextRole.displayLarge ||
    AppTextRole.displayXL ||
    AppTextRole.metricSmall ||
    AppTextRole.metricMedium ||
    AppTextRole.metricLarge ||
    AppTextRole.metricXL ||
    AppTextRole.metricXXL ||
    AppTextRole.metricDisplay ||
    AppTextRole.metricHero ||
    AppTextRole.metricMax => 1.1,
  };

  bool get usesTabularFigures => switch (this) {
    AppTextRole.metricSmall ||
    AppTextRole.metricMedium ||
    AppTextRole.metricLarge ||
    AppTextRole.metricXL ||
    AppTextRole.metricXXL ||
    AppTextRole.metricDisplay ||
    AppTextRole.metricHero ||
    AppTextRole.metricMax => true,
    _ => false,
  };
}

/// GutGood's shared typography. Plus Jakarta Sans is bundled with regular through
/// extra-bold faces; semantic roles centralize size, weight, and leading while
/// Flutter's ambient text scaler remains active.
class AppTextStyles {
  const AppTextStyles._();

  static const String fontFamily = 'Plus Jakarta Sans';
  static const TextStyle inheritedStyle = TextStyle();
  static const TextStyle textFamily = TextStyle(fontFamily: fontFamily);

  static TextStyle resolve(
    AppTextRole role, {
    AppTextWeight? weight,
    double? height,
    double? letterSpacing,
  }) => fromSize(
    role.fontSize,
    weight: weight ?? role.defaultWeight,
    height: height ?? role.lineHeight,
    letterSpacing: letterSpacing,
    tabularFigures: role.usesTabularFigures,
  );

  /// For content-driven numerals such as scores and chart annotations.
  static TextStyle fromSize(
    double fontSize, {
    AppTextWeight weight = AppTextWeight.regular,
    double? height,
    double? letterSpacing,
    bool tabularFigures = false,
  }) => TextStyle(
    fontFamily: fontFamily,
    fontSize: fontSize,
    fontWeight: weight.fontWeight,
    height: height ?? _defaultLineHeight(fontSize),
    letterSpacing: letterSpacing ?? (fontSize >= 24 ? -fontSize * 0.015 : null),
    fontFeatures: tabularFigures ? const [FontFeature.tabularFigures()] : null,
  );

  static double _defaultLineHeight(double size) => switch (size) {
    >= 34 => 1.1,
    >= 28 => 1.2,
    >= 22 => 1.25,
    >= 18 => 1.3,
    >= 16 => 1.5,
    >= 13 => 1.4,
    _ => 1.4,
  };

  static const TextStyle largeTitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 33,
    fontWeight: FontWeight.w700,
    height: 1.1,
    letterSpacing: -0.51,
  );
  static const TextStyle title1 = TextStyle(
    fontFamily: fontFamily,
    fontSize: 27,
    fontWeight: FontWeight.w700,
    height: 1.2,
    letterSpacing: -0.42,
  );
  static const TextStyle title2 = TextStyle(
    fontFamily: fontFamily,
    fontSize: 21,
    fontWeight: FontWeight.w600,
    height: 1.25,
  );
  static const TextStyle title3 = TextStyle(
    fontFamily: fontFamily,
    fontSize: 17,
    fontWeight: FontWeight.w600,
    height: 1.3,
  );
  static const TextStyle headline = title3;
  static const TextStyle bodyText = TextStyle(
    fontFamily: fontFamily,
    fontSize: 15,
    fontWeight: FontWeight.w400,
    height: 1.55,
  );
  static const TextStyle callout = TextStyle(
    fontFamily: fontFamily,
    fontSize: 13,
    fontWeight: FontWeight.w400,
    height: 1.5,
  );
  static const TextStyle subheadline = callout;
  static const TextStyle footnote = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 1.4,
  );
  static const TextStyle caption1 = TextStyle(
    fontFamily: fontFamily,
    fontSize: 11,
    fontWeight: FontWeight.w400,
    height: 1.4,
  );
  static const TextStyle caption2 = caption1;

  static const TextStyle displayHero = TextStyle(
    fontFamily: fontFamily,
    fontSize: 79,
    fontWeight: FontWeight.w800,
    height: 1.1,
    letterSpacing: -1.2,
  );
  static const TextStyle displayLg = TextStyle(
    fontFamily: fontFamily,
    fontSize: 47,
    fontWeight: FontWeight.w700,
    height: 1.1,
    letterSpacing: -0.72,
  );
  static const TextStyle displayMd = TextStyle(
    fontFamily: fontFamily,
    fontSize: 39,
    fontWeight: FontWeight.w700,
    height: 1.1,
    letterSpacing: -0.6,
  );
  static const TextStyle displaySm = largeTitle;
  static const TextStyle headingLg = title1;
  static const TextStyle headingMd = title2;
  static const TextStyle headingSm = title3;
  static const TextStyle title = headline;
  static const TextStyle bodyLg = bodyText;
  static const TextStyle body = bodyText;
  static const TextStyle bodySm = callout;
  static const TextStyle label = footnote;
  static const TextStyle labelBold = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12,
    fontWeight: FontWeight.w600,
    height: 1.4,
  );
  static const TextStyle caption = caption1;
  static const TextStyle captionBold = TextStyle(
    fontFamily: fontFamily,
    fontSize: 11,
    fontWeight: FontWeight.w600,
    height: 1.4,
  );
  static const TextStyle captionTiny = caption1;
  static const TextStyle captionMicro = caption1;
  static const TextStyle overline = TextStyle(
    fontFamily: fontFamily,
    fontSize: 11,
    fontWeight: FontWeight.w600,
    height: 1.4,
    letterSpacing: 0.6,
  );
  static const TextStyle eyebrow = overline;
  static const TextStyle bodyBold = TextStyle(
    fontFamily: fontFamily,
    fontSize: 15,
    fontWeight: FontWeight.w600,
    height: 1.5,
  );
  static const TextStyle button = TextStyle(
    fontFamily: fontFamily,
    fontSize: 15,
    fontWeight: FontWeight.w600,
    height: 1.25,
  );
  static const TextStyle buttonSmall = TextStyle(
    fontFamily: fontFamily,
    fontSize: 13,
    fontWeight: FontWeight.w600,
    height: 1.3,
  );
  static const TextStyle tabLabel = TextStyle(
    fontFamily: fontFamily,
    fontSize: 11,
    fontWeight: FontWeight.w500,
    height: 1.3,
  );
  static const TextStyle tabLabelSelected = TextStyle(
    fontFamily: fontFamily,
    fontSize: 11,
    fontWeight: FontWeight.w600,
    height: 1.3,
  );
  static const TextStyle underline = TextStyle(
    fontFamily: fontFamily,
    decoration: TextDecoration.underline,
  );

  // GenZ & Insight Specialized Styles
  static const TextStyle genzHeroTitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 31,
    fontWeight: FontWeight.w900,
    letterSpacing: -1.4,
    height: 1.05,
  );

  static const TextStyle genzCardTitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 25,
    fontWeight: FontWeight.w900,
    letterSpacing: -1.2,
    height: 1.05,
  );

  static const TextStyle genzSectionTitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 22,
    fontWeight: FontWeight.w900,
    letterSpacing: -0.8,
  );

  static const TextStyle appBarTitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 26,
    fontWeight: FontWeight.w900,
    letterSpacing: -1,
  );

  static const TextStyle genzSubheading = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    fontWeight: FontWeight.w900,
    letterSpacing: -0.4,
  );

  static const TextStyle genzCardDescription = TextStyle(
    fontFamily: fontFamily,
    fontSize: 13,
    fontWeight: FontWeight.w600,
    height: 1.35,
  );

  static const TextStyle genzSticker = TextStyle(
    fontFamily: fontFamily,
    fontSize: 11.5,
    fontWeight: FontWeight.w900,
    letterSpacing: -0.1,
  );

  static const TextStyle genzMetricScore = TextStyle(
    fontFamily: fontFamily,
    fontSize: 103,
    fontWeight: FontWeight.w900,
    letterSpacing: -6,
    height: 0.82,
  );

  static const TextStyle genzMetricScoreSecondary = TextStyle(
    fontFamily: fontFamily,
    fontSize: 97,
    fontWeight: FontWeight.w900,
    letterSpacing: -5,
    height: 0.85,
  );

  static const TextStyle genzMetricDenominator = TextStyle(
    fontFamily: fontFamily,
    fontSize: 23,
    fontWeight: FontWeight.w900,
  );

  static const TextStyle genzButtonLabel = TextStyle(
    fontFamily: fontFamily,
    fontSize: 15,
    fontWeight: FontWeight.w900,
    letterSpacing: -0.3,
  );

  static const TextStyle genzButtonLabelSmall = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12,
    fontWeight: FontWeight.w800,
  );

  static TextTheme materialTextTheme({
    required Color primary,
    required Color secondary,
    required Color tertiary,
  }) => TextTheme(
    displayLarge: largeTitle.copyWith(color: primary),
    displayMedium: title1.copyWith(color: primary),
    displaySmall: title2.copyWith(color: primary),
    headlineLarge: title3.copyWith(color: primary),
    headlineMedium: bodyBold.copyWith(color: primary),
    headlineSmall: callout.copyWith(color: primary, fontWeight: FontWeight.w600),
    titleLarge: title2.copyWith(color: primary),
    titleMedium: title3.copyWith(color: primary),
    titleSmall: bodyBold.copyWith(color: primary),
    bodyLarge: bodyText.copyWith(color: primary),
    bodyMedium: callout.copyWith(color: primary),
    bodySmall: callout.copyWith(color: secondary),
    labelLarge: button.copyWith(color: primary),
    labelMedium: footnote.copyWith(color: secondary),
    labelSmall: caption1.copyWith(color: tertiary),
  );

  static const TextStyle h1 = displaySm;
  static const TextStyle h2 = headingMd;
  static const TextStyle h3 = title;
}

/// Color-aware accessors for app text roles.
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
