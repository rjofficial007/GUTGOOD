import 'dart:ui' show SemanticsAction;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/app/theme/app_theme.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/core/widgets/gut_chip.dart';

void main() {
  testWidgets(
    'iOS chips preserve a 44pt minimum hit target on a narrow viewport',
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
            data: const MediaQueryData(size: Size(256, 667)),
            child: Builder(
              builder: (context) {
                Responsive.init(context);
                return const Scaffold(
                  body: Center(
                    child: GutChip(
                      label: 'A',
                      isSelected: true,
                      onTap: _noop,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );

      final chipSize = tester.getSize(find.byType(GutChip));
      expect(chipSize.width, greaterThanOrEqualTo(44));
      expect(chipSize.height, greaterThanOrEqualTo(44));

      final chipSemantics = tester.getSemantics(
        find.bySemanticsLabel('A'),
      );
      expect(chipSemantics.flagsCollection.isButton, isTrue);
      expect(chipSemantics.flagsCollection.isSelected.toBoolOrNull(), isTrue);
      expect(chipSemantics.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    },
  );
}

void _noop() {}
