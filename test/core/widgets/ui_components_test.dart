import 'dart:ui' show SemanticsAction;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/core/widgets/empty_state_widget.dart';
import 'package:gutgood/core/widgets/gut_button.dart';

void main() {
  Widget createTestWidget(Widget child) => MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) {
            Responsive.init(context);
            return child;
          },
        ),
      ),
    );

  testWidgets('long CTA text wraps at accessibility text sizes without clipping', (
    tester,
  ) async {
    const label = 'Continue with the selected plan and review details';

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 640),
            textScaler: TextScaler.linear(2.0),
          ),
          child: Scaffold(
            body: Builder(
              builder: (context) {
                Responsive.init(context);
                return GutButton(label: label, onTap: () {});
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text(label), findsOneWidget);
    expect(
      tester
          .getSize(
            find.descendant(
              of: find.byType(GutButton),
              matching: find.byType(AnimatedContainer),
            ),
          )
          .height,
      greaterThan(56),
    );
  });

  group('GutButton keyboard behavior', () {
    testWidgets('button without a callback is not semantically actionable', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      addTearDown(semantics.dispose);

      await tester.pumpWidget(
        createTestWidget(const GutButton(label: 'Unavailable')),
      );

      final button = tester.getSemantics(find.bySemanticsLabel('Unavailable'));
      expect(button.flagsCollection.isButton, isTrue);
      expect(button.flagsCollection.isEnabled.toBoolOrNull(), isFalse);
      expect(button.getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
    });

    testWidgets('enabled button exposes one labeled semantic tap action', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      addTearDown(semantics.dispose);
      var activationCount = 0;

      await tester.pumpWidget(
        createTestWidget(
          GutButton(label: 'Save', onTap: () => activationCount++),
        ),
      );

      final button = tester.getSemantics(find.bySemanticsLabel('Save'));
      expect(button.flagsCollection.isButton, isTrue);
      expect(button.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);

      await tester.tap(find.byType(GutButton));
      await tester.pump();
      expect(activationCount, 1);
    });

    testWidgets('idle button responds to keyboard activation', (tester) async {
      var activationCount = 0;

      await tester.pumpWidget(
        createTestWidget(
          GutButton(label: 'Save', onTap: () => activationCount++),
        ),
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);

      expect(activationCount, 1);
    });

    testWidgets('loading button ignores keyboard activation', (tester) async {
      var activationCount = 0;

      await tester.pumpWidget(
        createTestWidget(
          GutButton(
            label: 'Save',
            isLoading: true,
            onTap: () => activationCount++,
          ),
        ),
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);

      expect(activationCount, 0);
    });
  });

  group('EmptyStateWidget Tests', () {
    testWidgets('renders title, description, and icon correctly', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          const EmptyStateWidget(
            icon: Icons.inbox,
            title: 'No Data Found',
            description: 'There are no items to display.',
          ),
        ),
      );

      expect(find.text('No Data Found'), findsOneWidget);
      expect(find.text('There are no items to display.'), findsOneWidget);
      expect(find.byIcon(Icons.inbox), findsOneWidget);
    });

    testWidgets('renders action button and triggers callback on press', (tester) async {
      var actionClicked = false;

      await tester.pumpWidget(
        createTestWidget(
          EmptyStateWidget(
            icon: Icons.refresh,
            title: 'Error Occurred',
            description: 'Something went wrong.',
            actionLabel: 'Retry Action',
            onActionPressed: () {
              actionClicked = true;
            },
          ),
        ),
      );

      expect(find.text('Retry Action'), findsOneWidget);

      await tester.tap(find.byType(GutButton));
      await tester.pumpAndSettle();

      expect(actionClicked, isTrue);
    });
  });
}
