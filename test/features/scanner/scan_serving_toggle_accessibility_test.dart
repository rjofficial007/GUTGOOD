import 'dart:ui' show SemanticsAction;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/app/theme/app_theme.dart';
import 'package:gutgood/core/models/scans/off_product.dart';
import 'package:gutgood/core/models/scans/scan_result_details.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/features/scanner/presentation/widgets/scan_detail_sections.dart';

void main() {
  testWidgets('iOS serving options expose 44pt targets and semantics', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    addTearDown(semantics.dispose);

    final previousPlatform = debugDefaultTargetPlatformOverride;
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = previousPlatform);

    const product = OffProduct(
      productName: 'Oat drink',
      servingSize: '30 g',
      nutrients: NutrientData(calories: 100),
      servingNutrients: NutrientData(calories: 30),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: MediaQuery(
          data: const MediaQueryData(size: Size(375, 667)),
          child: Builder(
            builder: (context) {
              Responsive.init(context);
              return const Scaffold(
                body: SingleChildScrollView(
                  child: ScanProductDetails(product: product),
                ),
              );
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text('Nutrition facts'));
    await tester.pumpAndSettle();

    final servingLabel = find.text('Per serving (30 g)');
    final servingTarget = find
        .ancestor(of: servingLabel, matching: find.byType(GestureDetector))
        .first;
    expect(tester.getSize(servingTarget).width, greaterThanOrEqualTo(44));
    expect(tester.getSize(servingTarget).height, 44);

    final servingSemantics = tester.getSemantics(
      find.bySemanticsLabel('Per serving (30 g)'),
    );
    expect(servingSemantics.flagsCollection.isButton, isTrue);
    expect(servingSemantics.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
  });
}
