import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';

void main() {
  test('semantic styles follow the iOS point-size hierarchy', () {
    expect(AppTextStyles.largeTitle.fontSize, 34);
    expect(AppTextStyles.title1.fontSize, 28);
    expect(AppTextStyles.title2.fontSize, 22);
    expect(AppTextStyles.title3.fontSize, 20);
    expect(AppTextStyles.headline.fontSize, 17);
    expect(AppTextStyles.bodyText.fontSize, 17);
    expect(AppTextStyles.callout.fontSize, 16);
    expect(AppTextStyles.subheadline.fontSize, 15);
    expect(AppTextStyles.footnote.fontSize, 13);
    expect(AppTextStyles.caption1.fontSize, 12);
    expect(AppTextStyles.caption2.fontSize, 11);
    expect(AppTextStyles.resolve(AppTextRole.captionComfortable).fontSize, 12);
    expect(AppTextStyles.resolve(AppTextRole.captionComfortable).height, 1.35);
  });

  test('reading and navigation roles use iOS system font aliases', () {
    expect(AppTextStyles.bodyText.fontFamily, AppTextStyles.systemTextFont);
    expect(AppTextStyles.headline.fontFamily, AppTextStyles.systemTextFont);
    expect(AppTextStyles.title.fontFamily, AppTextStyles.systemTextFont);
    expect(AppTextStyles.largeTitle.fontFamily, AppTextStyles.systemDisplayFont);
    expect(AppTextStyles.displaySm.fontFamily, AppTextStyles.systemDisplayFont);
  });

  test('semantic role resolver centralizes size, family, and weight variants', () {
    final title = AppTextStyles.resolve(
      AppTextRole.title2,
      weight: AppTextWeight.semibold,
    );
    final score = AppTextStyles.resolve(
      AppTextRole.metric72,
      weight: AppTextWeight.bold,
    );
    final emphasizedBody = AppTextStyles.resolve(AppTextRole.bodyEmphasis);
    final regularBody = AppTextStyles.resolve(AppTextRole.body18);

    expect(title.fontSize, 22);
    expect(title.fontFamily, AppTextStyles.systemDisplayFont);
    expect(title.fontWeight, FontWeight.w600);
    expect(title.height, 1.25);
    expect(AppTextStyles.resolve(AppTextRole.body).height, 1.45);
    expect(score.fontSize, 72);
    expect(score.fontFamily, AppTextStyles.systemDisplayFont);
    expect(score.fontWeight, FontWeight.w700);
    expect(emphasizedBody.fontSize, 18);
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
    expect(theme.bodyLarge?.fontSize, 17);
    expect(theme.bodyLarge?.color, primary);
    expect(theme.bodySmall?.fontSize, 15);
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
