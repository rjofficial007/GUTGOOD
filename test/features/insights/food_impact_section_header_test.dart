import 'dart:ui' show SemanticsAction;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/app/theme/app_theme.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/features/insights/presentation/widgets/food_impact_section_header.dart';

void main() {
  testWidgets(
    'iOS section actions keep a 44pt minimum target on a narrow viewport',
    (tester) async {
      final semantics = tester.ensureSemantics();
      addTearDown(semantics.dispose);

      final previousPlatform = debugDefaultTargetPlatformOverride;
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = previousPlatform);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: MediaQuery(
            data: const MediaQueryData(size: Size(375, 667)),
            child: Builder(
              builder: (context) {
                Responsive.init(context);
                return Scaffold(
                  body: Center(
                    child: FoodImpactSectionAction(
                      label: 'A',
                      onPressed: () {},
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );

      final actionSize = tester.getSize(find.byType(FoodImpactSectionAction));
      expect(actionSize.width, greaterThanOrEqualTo(44));
      expect(actionSize.height, greaterThanOrEqualTo(44));

      final actionSemantics = tester.getSemantics(find.bySemanticsLabel('A'));
      expect(actionSemantics.flagsCollection.isButton, isTrue);
      expect(actionSemantics.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    },
  );
}
