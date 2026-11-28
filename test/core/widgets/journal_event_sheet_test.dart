import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/models/journal/meal_log.dart';
import 'package:gutgood/core/widgets/journal_event_sheet.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('journal event confirmation is explicit on $platform', (tester) async {
      final initialTime = DateTime.now().subtract(const Duration(days: 2));
      ({DateTime occurredAt, String? mealId})? saved;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: platform),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async => saved = await showJournalEventSheet(context, title: 'When did you eat this?', initialTime: initialTime),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(saved, isNull);
      await tester.tap(find.text('Confirm time'));
      await tester.pumpAndSettle();
      expect(saved?.occurredAt, initialTime);

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      Navigator.of(tester.element(find.text('Confirm time'))).pop();
      await tester.pumpAndSettle();
      expect(saved, isNull, reason: 'Dismissing the time sheet must not confirm a guessed time.');
    });

    testWidgets('related meal selector shares the row styling on $platform', (tester) async {
      final initialTime = DateTime.now().subtract(const Duration(days: 2));
      final meal = MealLog(journalEntryId: 'meal-1', items: const ['Oats'], createdAt: initialTime);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: platform),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showJournalEventSheet(context, title: 'When did you eat this?', initialTime: initialTime, meals: [meal]),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.text('Related meal'), findsOneWidget);
      final dropdown = find.byWidgetPredicate((widget) => widget is DropdownButtonFormField<String>);
      if (platform == TargetPlatform.android) {
        expect(dropdown, findsOneWidget);
        expect(find.byIcon(AppIcons.chevronRight), findsAtLeastNWidgets(3));
      } else {
        expect(dropdown, findsNothing);
      }
    });
  }
}
