import 'dart:ui' show SemanticsAction;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/app/theme/app_theme.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/features/product_details/presentation/widgets/scan_result_widgets.dart';

void main() {
  Future<void> pumpSaveButton(
    WidgetTester tester, {
    bool isSaved = false,
    bool isLoading = false,
    VoidCallback onTap = _noop,
  }) async {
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
                  child: SaveButton(isSaved: isSaved, isLoading: isLoading, onTap: onTap),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  testWidgets('iOS save action meets 44pt and exposes a labeled semantic action', (tester) async {
    final previousPlatform = debugDefaultTargetPlatformOverride;
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = previousPlatform);
    final semantics = tester.ensureSemantics();
    addTearDown(semantics.dispose);

    var activationCount = 0;
    await pumpSaveButton(tester, onTap: () => activationCount++);

    expect(tester.getSize(find.byType(SaveButton)).height, 44);
    expect(find.bySemanticsLabel('Save food'), findsOneWidget);
    final button = tester.getSemantics(find.bySemanticsLabel('Save food'));
    expect(button.flagsCollection.isButton, isTrue);
    expect(button.flagsCollection.isEnabled.toBoolOrNull(), isTrue);
    expect(button.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);

    await tester.tap(find.byType(SaveButton));
    await tester.pump();
    expect(activationCount, 1);
  });

  testWidgets('loading save action is not semantically actionable', (tester) async {
    final semantics = tester.ensureSemantics();
    addTearDown(semantics.dispose);

    await pumpSaveButton(tester, isLoading: true);

    final button = tester.getSemantics(find.bySemanticsLabel('Save food'));
    expect(button.flagsCollection.isButton, isTrue);
    expect(button.flagsCollection.isEnabled.toBoolOrNull(), isFalse);
    expect(button.getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
  });

  testWidgets('Android save action uses the shared 44pt target', (tester) async {
    final previousPlatform = debugDefaultTargetPlatformOverride;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = previousPlatform);

    await pumpSaveButton(tester);

    expect(tester.getSize(find.byType(SaveButton)).height, 44);
  });
}

void _noop() {}
