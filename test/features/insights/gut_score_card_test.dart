import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/features/insights/presentation/widgets/gut_score_card.dart';
import 'package:gutgood/features/insights/presentation/widgets/score_data_resolver.dart';
import 'package:material_ui/material_ui.dart';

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

  group('GutScoreCard Widget Tests', () {
    testWidgets('gaps compare the previous scored day and a real zero is included', (tester) async {
      await tester.pumpWidget(createTestWidget(const GutScoreCard(score: 35, series: [0, 70, 0, 0, 0, 0, 0], scoredDayIndices: [1, 4])));
      expect(find.text('↓ 70 vs previous scored day'), findsOneWidget);
      expect(find.textContaining('yesterday'), findsNothing);
    });
    testWidgets('renders hero score card with default title, score and band', (tester) async {
      await tester.pumpWidget(createTestWidget(const GutScoreCard(score: 85, delta: 5)));

      expect(find.text('85'), findsOneWidget);
      expect(find.text('/100'), findsOneWidget);
      expect(find.text('GutGood Score'), findsOneWidget);
      expect(find.textContaining('5 pts'), findsOneWidget);
    });

    testWidgets('renders compact style variant correctly', (tester) async {
      await tester.pumpWidget(createTestWidget(const GutScoreCard.compact(score: 92, delta: 3)));

      expect(find.text('92'), findsOneWidget);
      expect(find.text('/100'), findsOneWidget);
      expect(find.text('Excellent'), findsOneWidget);
      expect(find.text('↑3'), findsOneWidget);
    });

    testWidgets('renders gauge style variant correctly', (tester) async {
      await tester.pumpWidget(createTestWidget(const GutScoreCard.gauge(score: 65)));

      expect(find.text('65'), findsOneWidget);
      expect(find.text('Score'), findsOneWidget);
      expect(find.text('Good'), findsOneWidget);
    });

    testWidgets('triggers onTap callback when tapped', (tester) async {
      var tapped = false;

      await tester.pumpWidget(
        createTestWidget(
          GutScoreCard(
            score: 78,
            onTap: () {
              tapped = true;
            },
          ),
        ),
      );

      await tester.tap(find.byType(GutScoreCard));
      await tester.pumpAndSettle();

      expect(tapped, isTrue);
    });
  });

  group('ScoreDataResolver.resolveTag Unit Tests', () {
    test('returns starting baseline when hasScore is false', () {
      final res = ScoreDataResolver.resolveTag(hasScore: false);
      expect(res.text, 'starting baseline');
      expect(res.tone, GenzTone.lime);
    });

    test('returns starting baseline when only 1 day scored and no delta', () {
      final res = ScoreDataResolver.resolveTag(hasScore: true, series: [0, 0, 0, 0, 0, 0, 72]);
      expect(res.text, 'starting baseline');
    });

    test('returns +4 vs yesterday when score increases on consecutive days', () {
      final res = ScoreDataResolver.resolveTag(hasScore: true, series: [0, 0, 0, 0, 0, 68, 72]);
      expect(res.text, '+4 vs yesterday');
      expect(res.tone, GenzTone.lime);
    });

    test('returns -3 vs yesterday when score decreases on consecutive days', () {
      final res = ScoreDataResolver.resolveTag(hasScore: true, series: [0, 0, 0, 0, 0, 75, 72]);
      expect(res.text, '-3 vs yesterday');
      expect(res.tone, GenzTone.pink);
    });

    test('returns same vs yesterday when score is unchanged on consecutive days', () {
      final res = ScoreDataResolver.resolveTag(hasScore: true, series: [0, 0, 0, 0, 0, 70, 70]);
      expect(res.text, 'same vs yesterday');
      expect(res.tone, GenzTone.blue);
    });

    test('returns +5 vs prev scored day when scored days have gap >1 day', () {
      final res = ScoreDataResolver.resolveTag(hasScore: true, series: [0, 0, 65, 0, 0, 0, 70]);
      expect(res.text, '+5 vs prev scored day');
      expect(res.tone, GenzTone.lime);
    });
  });
}
