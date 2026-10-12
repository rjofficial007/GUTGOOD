import 'package:flutter/cupertino.dart' as cupertino;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/core/widgets/gut_text_field.dart';

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('GutTextField uses the native text entry on $platform', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: platform),
          home: Builder(
            builder: (context) {
              Responsive.init(context);
              return const Scaffold(
                body: GutTextField(hintText: 'Email address'),
              );
            },
          ),
        ),
      );

      if (platform == TargetPlatform.iOS) {
        expect(find.byType(cupertino.CupertinoTextField), findsOneWidget);
        expect(find.byType(TextField), findsNothing);
      } else {
        expect(find.byType(TextField), findsOneWidget);
        expect(find.byType(cupertino.CupertinoTextField), findsNothing);
      }
    });
  }

  testWidgets('Android fields expose the same clear affordance as iOS', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    final changedValues = <String>[];

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.android),
        home: Builder(
          builder: (context) {
            Responsive.init(context);
            return Scaffold(
              body: GutTextField(
                controller: controller,
                hintText: 'Email address',
                onChanged: changedValues.add,
              ),
            );
          },
        ),
      ),
    );

    expect(find.byTooltip('Clear text'), findsNothing);
    await tester.enterText(find.byType(TextField), 'hello');
    await tester.pump();
    expect(find.byTooltip('Clear text'), findsOneWidget);

    final clearButton = find.byTooltip('Clear text');
    expect(tester.getSize(clearButton).width, greaterThanOrEqualTo(44));
    expect(tester.getSize(clearButton).height, greaterThanOrEqualTo(44));
    await tester.tap(clearButton);
    await tester.pump();

    expect(controller.text, isEmpty);
    expect(changedValues.last, isEmpty);
    expect(find.byTooltip('Clear text'), findsNothing);
  });

  testWidgets('iOS clear affordance uses a visible close icon and clears text', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.iOS),
        home: Builder(
          builder: (context) {
            Responsive.init(context);
            return Scaffold(
              body: GutTextField(controller: controller, hintText: 'Your name'),
            );
          },
        ),
      ),
    );

    final textField = find.byType(cupertino.CupertinoTextField);
    await tester.enterText(textField, 'Macy');
    await tester.pump();

    expect(find.byTooltip('Clear text'), findsOneWidget);
    expect(find.byIcon(Icons.close_rounded), findsOneWidget);
    await tester.tap(find.byTooltip('Clear text'));
    await tester.pump();

    expect(controller.text, isEmpty);
  });

  testWidgets('Android clear affordance also works with an internal controller', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.android),
        home: Builder(
          builder: (context) {
            Responsive.init(context);
            return const Scaffold(
              body: GutTextField(hintText: 'Email address'),
            );
          },
        ),
      ),
    );

    final textField = find.byType(TextField);
    await tester.enterText(textField, 'hello');
    await tester.pump();
    await tester.tap(find.byTooltip('Clear text'));
    await tester.pump();

    expect(tester.widget<TextField>(textField).controller?.text, isEmpty);
  });
}
