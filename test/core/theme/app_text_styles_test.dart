import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('semantic styles follow the shared role scale', () {
    expect(AppTextStyles.largeTitle.fontSize, 33);
    expect(AppTextStyles.title1.fontSize, 27);
    expect(AppTextStyles.title2.fontSize, 21);
    expect(AppTextStyles.title3.fontSize, 17);
    expect(AppTextStyles.headline.fontSize, 17);
    expect(AppTextStyles.bodyText.fontSize, 15);
    expect(AppTextStyles.callout.fontSize, 13);
    expect(AppTextStyles.subheadline.fontSize, 13);
    expect(AppTextStyles.footnote.fontSize, 12);
    expect(AppTextStyles.caption1.fontSize, 11);
    expect(AppTextStyles.caption2.fontSize, 11);
    expect(AppTextStyles.resolve(AppTextRole.caption).fontSize, 11);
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
    final title = AppTextStyles.resolve(AppTextRole.titleMedium, weight: AppTextWeight.semibold);
    final score = AppTextStyles.resolve(AppTextRole.metricDisplay, weight: AppTextWeight.bold);
    final emphasizedBody = AppTextStyles.resolve(AppTextRole.bodyEmphasis);
    final regularBody = AppTextStyles.resolve(AppTextRole.body);

    expect(title.fontSize, 21);
    expect(title.fontFamily, AppTextStyles.fontFamily);
    expect(title.fontWeight, FontWeight.w600);
    expect(title.height, 1.2);
    expect(AppTextStyles.resolve(AppTextRole.body).height, 1.5);
    expect(score.fontSize, 63);
    expect(score.fontFamily, AppTextStyles.fontFamily);
    expect(score.fontWeight, FontWeight.w700);
    expect(score.fontFeatures, const [FontFeature.tabularFigures()]);
    expect(emphasizedBody.fontSize, 15);
    expect(emphasizedBody.fontWeight, FontWeight.w600);
    expect(regularBody.fontWeight, FontWeight.w400);
    expect(title.copyWith(color: const Color(0xFF123456)).color, const Color(0xFF123456));
  });

  test('Material roles map to the shared semantic scale and colors', () {
    const primary = Color(0xFF101010);
    const secondary = Color(0xFF505050);
    const tertiary = Color(0xFF808080);
    final theme = AppTextStyles.materialTextTheme(primary: primary, secondary: secondary, tertiary: tertiary);

    expect(theme.displayLarge?.fontSize, 33);
    expect(theme.displayLarge?.color, primary);
    expect(theme.bodyLarge?.fontSize, 15);
    expect(theme.bodyLarge?.color, primary);
    expect(theme.bodySmall?.fontSize, 13);
    expect(theme.bodySmall?.color, secondary);
    expect(theme.labelSmall?.fontSize, 11);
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
