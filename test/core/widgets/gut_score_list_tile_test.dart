import 'dart:ui' show SemanticsAction;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/app/theme/app_theme.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/core/widgets/gut_score_list_tile.dart';

void main() {
  testWidgets('score tile exposes a descriptive button and a single tap action', (tester) async {
    final semantics = tester.ensureSemantics();
    var activationCount = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: MediaQuery(
          data: const MediaQueryData(size: Size(375, 667)),
          child: Builder(
            builder: (context) {
              Responsive.init(context);
              return Scaffold(
                body: GutScoreListTile(
                  leading: const Icon(Icons.local_dining),
                  title: 'Oatmeal',
                  subtitle: 'Breakfast today',
                  score: 84,
                  onTap: () => activationCount++,
                ),
              );
            },
          ),
        ),
      ),
    );

    final buttonFinder = find.bySemanticsLabel(
      'Oatmeal, Breakfast today, Gut score 84 out of 100',
    );
    expect(buttonFinder, findsOneWidget);

    final button = tester.getSemantics(buttonFinder);
    expect(button.flagsCollection.isButton, isTrue);
    expect(button.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);

    await tester.tap(find.byType(GutScoreListTile));
    await tester.pump();
    expect(activationCount, 1);
    semantics.dispose();
  });

  testWidgets('unavailable scores do not render as zero', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: MediaQuery(
          data: const MediaQueryData(size: Size(375, 667)),
          child: Builder(
            builder: (context) {
              Responsive.init(context);
              return Scaffold(
                body: GutScoreListTile(
                  leading: const Icon(Icons.local_dining),
                  title: 'Unclear plate',
                  subtitle: 'Scan today',
                  score: 0,
                  scoreAvailable: false,
                  onTap: () {},
                ),
              );
            },
          ),
        ),
      ),
    );

    expect(find.text('—'), findsOneWidget);
    expect(find.text('0'), findsNothing);
    expect(
      find.bySemanticsLabel(
        'Unclear plate, Scan today, Gut score unavailable',
      ),
      findsOneWidget,
    );
  });
}
