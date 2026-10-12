import 'dart:ui' show SemanticsAction;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/app/theme/app_theme.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/features/history/presentation/providers/history_notifier.dart';
import 'package:gutgood/features/history/presentation/widgets/journal_timeline_widgets.dart';

void main() {
  testWidgets('iOS journal filters have 44pt targets and explicit semantics', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    addTearDown(semantics.dispose);

    final previousPlatform = debugDefaultTargetPlatformOverride;
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = previousPlatform);

    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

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
                  child: JournalFilterBar(
                    selectedFilter: HistoryFilter.all,
                    onFilterChanged: (_) {},
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final allFilter = find.bySemanticsLabel('All');
    expect(allFilter, findsOneWidget);

    final allFilterTarget = find
        .ancestor(
          of: find.text('All'),
          matching: find.byType(GestureDetector),
        )
        .first;
    expect(tester.getSize(allFilterTarget).width, greaterThanOrEqualTo(44));
    expect(tester.getSize(allFilterTarget).height, 44);

    final filterSemantics = tester.getSemantics(allFilter);
    expect(filterSemantics.flagsCollection.isButton, isTrue);
    expect(filterSemantics.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    expect(filterSemantics.flagsCollection.isSelected.toBoolOrNull(), isTrue);
  });

  testWidgets('Android journal filters use the shared 44pt visual target', (
    tester,
  ) async {
    final previousPlatform = debugDefaultTargetPlatformOverride;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = previousPlatform);

    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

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
                  child: JournalFilterBar(
                    selectedFilter: HistoryFilter.all,
                    onFilterChanged: (_) {},
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final allFilterTarget = find
        .ancestor(
          of: find.text('All'),
          matching: find.byType(GestureDetector),
        )
        .first;
    expect(tester.getSize(allFilterTarget).height, 44);
  });
}
