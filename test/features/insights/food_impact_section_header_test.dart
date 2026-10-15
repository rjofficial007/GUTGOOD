import 'dart:ui' show SemanticsAction;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/app/theme/app_theme.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/core/widgets/view_all_button.dart';

void main() {
  testWidgets(
    'view-all action keeps a 44pt target and exposes its label on iOS',
    (tester) async {
      final semantics = tester.ensureSemantics();

      final previousPlatform = debugDefaultTargetPlatformOverride;
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;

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
                    child: ViewAllButton(onPressed: () {}),
                  ),
                );
              },
            ),
          ),
        ),
      );

      final actionSize = tester.getSize(find.byType(ViewAllButton));
      expect(actionSize.width, greaterThanOrEqualTo(44));
      expect(actionSize.height, greaterThanOrEqualTo(44));

      final actionSemantics = tester.getSemantics(
        find.bySemanticsLabel(AppStrings.viewAll),
      );
      expect(actionSemantics.flagsCollection.isButton, isTrue);
      expect(actionSemantics.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      semantics.dispose();
      debugDefaultTargetPlatformOverride = previousPlatform;
    },
  );
}
