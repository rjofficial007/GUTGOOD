import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/app/theme/app_theme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('light and dark themes share the Poppins semantic scale', () {
    final previousPlatform = debugDefaultTargetPlatformOverride;
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = previousPlatform);

    for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
      expect(theme.textTheme.displayLarge?.fontSize, 33);
      expect(theme.textTheme.headlineMedium?.fontSize, 15);
      expect(theme.textTheme.bodyLarge?.fontSize, 15);
      expect(theme.textTheme.bodySmall?.fontSize, 13);
      expect(theme.textTheme.labelSmall?.fontSize, 11);
      expect(theme.textTheme.displayLarge?.fontFamily, AppTextStyles.fontFamily);
      expect(theme.textTheme.bodyLarge?.fontFamily, AppTextStyles.fontFamily);
      expect(theme.snackBarTheme.behavior, SnackBarBehavior.floating);
      expect(theme.snackBarTheme.contentTextStyle?.fontFamily, AppTextStyles.fontFamily);
      expect(theme.snackBarTheme.shape, isA<RoundedRectangleBorder>());
    }
  });

  test('button and input styles use semantic app typography', () {
    final light = AppTheme.lightTheme;
    final dark = AppTheme.darkTheme;

    for (final theme in [light, dark]) {
      expect(theme.elevatedButtonTheme.style?.textStyle?.resolve({})?.fontSize, 15);
      expect(theme.textButtonTheme.style?.textStyle?.resolve({})?.fontSize, 13);
      expect(theme.inputDecorationTheme.hintStyle?.fontSize, 15);
      expect(theme.inputDecorationTheme.hintStyle?.fontFamily, AppTextStyles.fontFamily);
    }
  });

  test('shared styling leaves iOS as the active platform', () {
    final previousPlatform = debugDefaultTargetPlatformOverride;
    addTearDown(() => debugDefaultTargetPlatformOverride = previousPlatform);

    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(AppTheme.lightTheme.platform, TargetPlatform.iOS);
    expect(AppTheme.darkTheme.platform, TargetPlatform.iOS);
  });
}
