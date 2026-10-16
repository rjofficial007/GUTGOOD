import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';

void main() {
  test('semantic styles follow the shared role scale', () {
    expect(AppTextStyles.largeTitle.fontSize, 34);
    expect(AppTextStyles.title1.fontSize, 28);
    expect(AppTextStyles.title2.fontSize, 22);
    expect(AppTextStyles.title3.fontSize, 18);
    expect(AppTextStyles.headline.fontSize, 18);
    expect(AppTextStyles.bodyText.fontSize, 16);
    expect(AppTextStyles.callout.fontSize, 14);
    expect(AppTextStyles.subheadline.fontSize, 14);
    expect(AppTextStyles.footnote.fontSize, 13);
    expect(AppTextStyles.caption1.fontSize, 12);
    expect(AppTextStyles.caption2.fontSize, 12);
    expect(AppTextStyles.resolve(AppTextRole.caption).fontSize, 12);
    expect(AppTextStyles.resolve(AppTextRole.caption).height, 1.4);
  });

  test('reading and navigation roles use the registered font family', () {
    expect(AppTextStyles.bodyText.fontFamily, AppTextStyles.fontFamily);
    expect(AppTextStyles.headline.fontFamily, AppTextStyles.fontFamily);
    expect(AppTextStyles.title.fontFamily, AppTextStyles.fontFamily);
    expect(AppTextStyles.largeTitle.fontFamily, AppTextStyles.fontFamily);
    expect(AppTextStyles.displaySm.fontFamily, AppTextStyles.fontFamily);
  });

  test('semantic role resolver centralizes size, family, and weight variants', () {
    final title = AppTextStyles.resolve(
      AppTextRole.titleMedium,
      weight: AppTextWeight.semibold,
    );
    final score = AppTextStyles.resolve(
      AppTextRole.metricDisplay,
      weight: AppTextWeight.bold,
    );
    final emphasizedBody = AppTextStyles.resolve(AppTextRole.bodyEmphasis);
    final regularBody = AppTextStyles.resolve(AppTextRole.body);

    expect(title.fontSize, 22);
    expect(title.fontFamily, AppTextStyles.fontFamily);
    expect(title.fontWeight, FontWeight.w600);
    expect(title.height, 1.25);
    expect(AppTextStyles.resolve(AppTextRole.body).height, 1.5);
    expect(score.fontSize, 64);
    expect(score.fontFamily, AppTextStyles.fontFamily);
    expect(score.fontWeight, FontWeight.w700);
    expect(score.fontFeatures, const [FontFeature.tabularFigures()]);
    expect(emphasizedBody.fontSize, 16);
    expect(emphasizedBody.fontWeight, FontWeight.w600);
    expect(regularBody.fontWeight, FontWeight.w400);
    expect(
      title.copyWith(color: const Color(0xFF123456)).color,
      const Color(0xFF123456),
    );
  });

  test('Material roles map to the shared semantic scale and colors', () {
    const primary = Color(0xFF101010);
    const secondary = Color(0xFF505050);
    const tertiary = Color(0xFF808080);
    final theme = AppTextStyles.materialTextTheme(
      primary: primary,
      secondary: secondary,
      tertiary: tertiary,
    );

    expect(theme.displayLarge?.fontSize, 34);
    expect(theme.displayLarge?.color, primary);
    expect(theme.bodyLarge?.fontSize, 16);
    expect(theme.bodyLarge?.color, primary);
    expect(theme.bodySmall?.fontSize, 13);
    expect(theme.bodySmall?.color, secondary);
    expect(theme.labelSmall?.fontSize, 12);
    expect(theme.labelSmall?.color, tertiary);
  });

  test('all app TextStyle and TextTheme definitions are centralized', () {
    final inlineDefinitions = <String>[];
    final constructorPattern = RegExp(r'\b(?:TextStyle|TextTheme)\s*\(');
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final path = entity.path.replaceAll(r'\', '/');
      if (path == 'lib/core/theme/app_text_styles.dart') continue;
      if (constructorPattern.hasMatch(entity.readAsStringSync())) {
        inlineDefinitions.add(path);
      }
    }

    expect(
      inlineDefinitions,
      isEmpty,
      reason:
          'Keep app TextStyle/TextTheme constructors in '
          'lib/core/theme/app_text_styles.dart. Found: '
          '${inlineDefinitions.join(', ')}',
    );
  });
}
