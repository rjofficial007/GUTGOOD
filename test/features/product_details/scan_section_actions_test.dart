import 'dart:ui' show SemanticsAction;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/app/theme/app_theme.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/features/product_details/presentation/pages/scan_list_detail_screen.dart';
import 'package:gutgood/features/product_details/presentation/widgets/scan_result_widgets.dart';

void main() {
  testWidgets(
    'iOS scan section actions have accessible 44pt targets',
    (tester) async {
      final semantics = tester.ensureSemantics();
      addTearDown(semantics.dispose);

      final previousPlatform = debugDefaultTargetPlatformOverride;
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = previousPlatform);

      final scan = ScanResult(
        productName: 'Sample food',
        brand: 'Sample brand',
        score: 60,
        impactType: ImpactType.neutral,
        impact: '',
        additiveItems: const ['E621'],
        ingredients: const [
          Ingredient(name: 'Wheat', impact: 'Contains gluten', colorName: 'low'),
        ],
        allergens: 'Milk, Soy',
        createdAt: DateTime(2026, 10, 11),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: MediaQuery(
            data: const MediaQueryData(size: Size(320, 568)),
            child: Builder(
              builder: (context) {
                Responsive.init(context);
                return Scaffold(
                  body: Center(
                    child: SizedBox(
                      width: 320,
                      child: SingleChildScrollView(
                        child: Column(
                          children: [
                            ScanAdditivesSection(scanData: scan),
                            ScanIngredientsSection(scanData: scan),
                            ScanAllergensSection(scanData: scan),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final seeAll = find.text(AppStrings.seeAll);
      expect(seeAll, findsNWidgets(3));

      final seeAllButtons = find.bySemanticsLabel(AppStrings.seeAll);
      expect(seeAllButtons, findsNWidgets(3));

      for (var i = 0; i < 3; i++) {
        final action = find
            .ancestor(of: seeAll.at(i), matching: find.byType(InkWell))
            .first;
        expect(tester.getSize(action).height, 44);
        expect(tester.getSize(action).width, greaterThanOrEqualTo(44));

        final semanticsNode = tester.getSemantics(seeAllButtons.at(i));
        expect(semanticsNode.flagsCollection.isButton, isTrue);
        expect(semanticsNode.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      }

      final scanTapTargets = find.byType(InkWell);
      for (var i = 0; i < scanTapTargets.evaluate().length; i++) {
        expect(
          tester.getSize(scanTapTargets.at(i)).height,
          greaterThanOrEqualTo(44),
        );
      }

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: MediaQuery(
            data: const MediaQueryData(size: Size(320, 568)),
            child: Builder(
              builder: (context) {
                Responsive.init(context);
                return Center(
                  child: SizedBox(
                    width: 320,
                    height: 568,
                    child: ScanListDetailScreen(
                      args: ScanListDetailArgs(
                        kind: ScanListKind.additives,
                        scan: scan,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final detailRows = find.byType(InkWell);
      expect(detailRows, findsOneWidget);
      expect(tester.getSize(detailRows).height, greaterThanOrEqualTo(44));
    },
  );
}
