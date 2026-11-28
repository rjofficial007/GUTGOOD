import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/app/theme/app_theme.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/features/product_details/presentation/widgets/scan_result_widgets.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('CycleInsight model parsing', () {
    test('parses v2 rich fields correctly from JSON', () {
      final json = {
        'phase': 'Luteal',
        'statusBadge': 'Supportive food choice',
        'headline': 'Your oatmeal and berries are a fiber-rich combination for your luteal phase.',
        'description': 'Oats provide soluble fiber, while berries contribute additional fiber and antioxidants.',
        'pairings': [
          {'food': 'Pumpkin seeds', 'nutrient': 'Magnesium', 'reason': 'Add magnesium and healthy fats.'},
          {'food': 'Almonds', 'nutrient': 'Magnesium and fiber', 'reason': 'Provide magnesium and staying power.'},
        ],
      };

      final insight = CycleInsight.fromMap(json);

      expect(insight.phase, 'Luteal');
      expect(insight.statusBadge, 'Supportive food choice');
      expect(insight.headline, contains('fiber-rich combination'));
      expect(insight.description, contains('soluble fiber'));
      expect(insight.pairings?.length, 2);
      expect(insight.pairings?.first.food, 'Pumpkin seeds');
      expect(insight.pairings?.first.nutrient, 'Magnesium');
      expect(insight.isRichInsight, isTrue);
    });

    test('preserves backwards compatibility for legacy v1 scans', () {
      final json = {
        'phase': 'Menstrual',
        'description': 'Iron-rich foods support replenishment.',
        'tags': [
          {'text': 'Iron boost', 'icon': 'sparkle', 'color': 'pink'},
        ],
      };

      final insight = CycleInsight.fromMap(json);

      expect(insight.phase, 'Menstrual');
      expect(insight.description, 'Iron-rich foods support replenishment.');
      expect(insight.statusBadge, isNull);
      expect(insight.headline, isNull);
      expect(insight.pairings, isNull);
      expect(insight.isRichInsight, isFalse);
      expect(insight.hasUsableContent, isTrue);
    });
  });

  group('CycleInsightSection widget rendering', () {
    Widget buildTestHarness(Widget child) => MaterialApp(
      theme: AppTheme.lightTheme,
      home: Builder(
        builder: (context) {
          Responsive.init(context);
          return Scaffold(body: SingleChildScrollView(child: child));
        },
      ),
    );

    testWidgets('renders rich layout with status badge, headline, and pairings', (tester) async {
      const richInsight = CycleInsight(
        phase: 'Ovulatory',
        statusBadge: 'Supportive food choice',
        headline: 'Your salmon burgers make a nutrient-rich choice!',
        description: 'Salmon provides omega-3 fatty acids that contribute to cellular health.',
        pairings: [
          CyclePairing(food: 'Spinach', nutrient: 'Folate and magnesium', reason: 'Improves variety.'),
          CyclePairing(food: 'Berries', nutrient: 'Fiber and antioxidants', reason: 'Adds color and polyphenols.'),
        ],
      );

      await tester.pumpWidget(buildTestHarness(const CycleInsightSection(insight: richInsight)));
      await tester.pumpAndSettle();

      expect(find.text('Ovulatory'), findsOneWidget);
      expect(find.text('Supportive food choice'), findsOneWidget);
      expect(find.text('Your salmon burgers make a nutrient-rich choice!'), findsOneWidget);
      expect(find.text('Try pairing with'), findsOneWidget);
      expect(find.textContaining('Spinach', findRichText: true), findsOneWidget);
      expect(find.textContaining('Folate and magnesium', findRichText: true), findsOneWidget);
    });

    testWidgets('falls back to compact layout for legacy scans', (tester) async {
      const legacyInsight = CycleInsight(phase: 'Follicular', description: 'Protein helps support steady energy this week.');

      await tester.pumpWidget(buildTestHarness(const CycleInsightSection(insight: legacyInsight)));
      await tester.pumpAndSettle();

      expect(find.text('Follicular'), findsOneWidget);
      expect(find.text('Protein helps support steady energy this week.'), findsOneWidget);
      expect(find.text('Try pairing with'), findsNothing);
      expect(find.text('Supportive food choice'), findsNothing);
    });
  });
}
