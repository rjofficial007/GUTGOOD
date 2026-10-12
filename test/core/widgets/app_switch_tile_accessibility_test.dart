import 'dart:ui' show SemanticsAction;

import 'package:flutter/cupertino.dart' as cupertino;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/app/theme/app_theme.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/core/widgets/app_switch_tile.dart';

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('$platform settings switch shares the 44pt control target', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      addTearDown(semantics.dispose);

      final previousPlatform = debugDefaultTargetPlatformOverride;
      debugDefaultTargetPlatformOverride = platform;
      addTearDown(() => debugDefaultTargetPlatformOverride = previousPlatform);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Builder(
            builder: (context) {
              Responsive.init(context);
              return const Scaffold(
                body: Center(
                  child: AppSwitchTile(
                    title: 'Meal reminders',
                    desc: 'Get gentle reminders to log meals.',
                    value: true,
                    onChanged: _ignoreChange,
                  ),
                ),
              );
            },
          ),
        ),
      );

      final switchControl = find.byType(cupertino.CupertinoSwitch);
      expect(switchControl, findsOneWidget);
      expect(tester.getSize(switchControl).height, 44);

      final toggle = find.bySemanticsLabel(RegExp('Meal reminders'));
      expect(toggle, findsOneWidget);
      final toggleSemantics = tester.getSemantics(toggle);
      expect(
        toggleSemantics.label,
        contains('Get gentle reminders to log meals.'),
      );
      expect(toggleSemantics.flagsCollection.isToggled.toBoolOrNull(), isTrue);
      expect(toggleSemantics.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    });
  }
}

void _ignoreChange(bool _) {}
