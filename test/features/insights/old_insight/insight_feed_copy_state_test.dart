import 'dart:ui' show SemanticsAction;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/app/theme/app_theme.dart';
import 'package:gutgood/core/models/insights/ai_insight.dart';
import 'package:gutgood/core/models/insights/ai_insight_details.dart';
import 'package:gutgood/core/models/insights/insight_evidence.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/features/insights/presentation/providers/insights_notifier.dart';
import 'package:gutgood/features/insights/old_insight/presentation/widgets/insight_feed/insights_feed.dart';
import 'package:gutgood/features/insights/old_insight/presentation/widgets/why_score_sheet.dart';
import 'package:gutgood/features/profile/presentation/providers/profile_provider.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';

class MockInsightsNotifier extends Mock implements InsightsNotifier {}

class MockProfileNotifier extends Mock implements ProfileNotifier {}

void main() {
  Widget host(Widget child) => MaterialApp(
    theme: AppTheme.lightTheme,
    home: Builder(
      builder: (context) {
        Responsive.init(context);
        return child;
      },
    ),
  );

  testWidgets('iOS Insights filters retain 44pt targets on narrow screens', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme.copyWith(platform: TargetPlatform.iOS),
        home: MediaQuery(
          data: const MediaQueryData(size: Size(256, 667)),
          child: Builder(
            builder: (context) {
              Responsive.init(context);
              return Scaffold(
                body: CustomScrollView(
                  slivers: [
                    InsightsFeed(
                      data: AIInsight(gutScore: 70, updatedAt: DateTime.now()),
                      patterns: const [],
                      series: const [0, 70, 0, 0, 0, 0, 0],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final filterText = find.text('For You');
    final filterTarget = find
        .ancestor(of: filterText, matching: find.byType(InkWell))
        .first;
    expect(tester.getSize(filterTarget).width, greaterThanOrEqualTo(44));
    expect(tester.getSize(filterTarget).height, greaterThanOrEqualTo(44));

    final filterSemantics = tester.getSemantics(
      find.bySemanticsLabel('For You'),
    );
    expect(filterSemantics.flagsCollection.isButton, isTrue);
    expect(filterSemantics.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    semantics.dispose();
  });

  testWidgets('Android Insights filters use the shared Cupertino styling', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme.copyWith(platform: TargetPlatform.android),
        home: MediaQuery(
          data: const MediaQueryData(size: Size(256, 667)),
          child: Builder(
            builder: (context) {
              Responsive.init(context);
              return Scaffold(
                body: CustomScrollView(
                  slivers: [
                    InsightsFeed(
                      data: AIInsight(gutScore: 70, updatedAt: DateTime.now()),
                      patterns: const [],
                      series: const [0, 70, 0, 0, 0, 0, 0],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final filterText = find.text('For You');
    final filterTarget = find
        .ancestor(of: filterText, matching: find.byType(GestureDetector))
        .first;
    expect(tester.getSize(filterTarget).height, 44);
    final stickyHeader = tester.widget<SliverPersistentHeader>(
      find.byType(SliverPersistentHeader),
    );
    expect(
      stickyHeader.delegate.minExtent,
      closeTo(44 + 14 * 256 / 393, 0.01),
    );
    expect(
      tester.widget<Text>(filterText).style?.fontWeight,
      FontWeight.w700,
    );
  });

  testWidgets(
    'uses the centered empty state for Patterns and keeps the learning banner',
    (tester) async {
      final insight = AIInsight(gutScore: 70, updatedAt: DateTime.now());

      await tester.pumpWidget(
        host(
          Scaffold(
            body: CustomScrollView(
              slivers: [
                InsightsFeed(
                  data: insight,
                  patterns: const [],
                  series: const [0, 70, 0, 0, 0, 0, 0],
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Patterns'));
      await tester.pumpAndSettle();

      expect(
        find.text('Your meals.\nYour reactions.\nYour patterns.'),
        findsOneWidget,
      );
      expect(
        find.text(
          'Keep logging your food scans and symptoms to discover recurring body patterns and tailored triggers.',
        ),
        findsOneWidget,
      );
      expect(find.text('Patterns get smarter over time'), findsOneWidget);
      expect(find.text('Scan food'), findsNothing);
      expect(find.text('Track symptoms'), findsNothing);
    },
  );

  testWidgets('renders a weekly recap when it contains a single scored day', (
    tester,
  ) async {
    final insight = AIInsight(
      gutScore: 70,
      updatedAt: DateTime.now(),
      evidence: const InsightEvidence(sampleSizes: SampleSizes(meals: 1)),
      weeklyRecap: WeeklyRecap(
        gutScoreTrend: const [0, 70, 0, 0, 0, 0, 0],
        bestDay: 'Mon',
        dateRange: 'This Week',
        foodsLogged: 1,
        loggedSub: 'meal',
        avgScore: 70,
        scoreSub: '1 of 7 days scored',
        periodFrom: DateTime(2026, 9, 27),
        periodTo: DateTime(2026, 10, 3, 23, 59, 59),
      ),
    );

    await tester.pumpWidget(
      host(
        Scaffold(
          body: SingleChildScrollView(child: WeeklyRecapView(data: insight)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Your Weekly Recap'), findsOneWidget);
    expect(find.text('Avg Score'), findsOneWidget);
    expect(find.text('70'), findsOneWidget);
  });

  testWidgets(
    'uses the screenshot-style empty state before a completed recap exists',
    (tester) async {
      final insight = AIInsight(
        gutScore: 70,
        updatedAt: DateTime.now(),
        weeklyRecap: const WeeklyRecap(gutScoreTrend: [0, 70, 0, 0, 0, 0, 0]),
      );

      await tester.pumpWidget(
        host(
          Scaffold(
            body: SingleChildScrollView(child: WeeklyRecapView(data: insight)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Your week.\nYour score.\nYour recap.'), findsOneWidget);
      expect(
        find.text(
          'Keep logging meals and symptoms this week. Your Sunday–Saturday recap will appear here on Saturday.',
        ),
        findsOneWidget,
      );
      expect(
        find.text('Your weekly recap gets clearer over time'),
        findsOneWidget,
      );
      expect(find.text('Scan food'), findsNothing);
      expect(find.text('Track symptoms'), findsNothing);
    },
  );

  test('makes the current Sunday–Saturday recap available on Saturday', () {
    final saturday = DateTime(2026, 10, 10, 12);
    final recap = WeeklyRecap(
      foodsLogged: 2,
      periodFrom: DateTime(2026, 10, 4),
      periodTo: DateTime(2026, 10, 10, 23, 59, 59),
    );

    expect(isWeeklyRecapAvailable(recap, at: saturday), isTrue);
    expect(
      isWeeklyRecapAvailable(recap, at: DateTime(2026, 10, 9, 12)),
      isFalse,
    );
  });

  testWidgets('labels a single current score as a baseline', (tester) async {
    final insight = AIInsight(gutScore: 70, updatedAt: DateTime.now());

    await tester.pumpWidget(
      host(
        Scaffold(
          body: CustomScrollView(
            slivers: [
              InsightsFeed(
                data: insight,
                patterns: const [],
                series: const [0, 70, 0, 0, 0, 0, 0],
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Baseline score'), findsOneWidget);
    expect(find.text('Starting baseline'), findsOneWidget);
  });

  testWidgets(
    'current insight score falls back to the profile score while its record stream loads',
    (tester) async {
      final insight = AIInsight(gutScore: 70, updatedAt: DateTime.now());
      final insights = MockInsightsNotifier();
      final profile = MockProfileNotifier();
      when(() => insights.latestScoreRecord).thenReturn(null);
      when(() => profile.gutScore).thenReturn(74);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<InsightsNotifier>.value(value: insights),
            ChangeNotifierProvider<ProfileNotifier>.value(value: profile),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) =>
                  Text('${WhyScoreSheet.resolveScore(context, insight)}'),
            ),
          ),
        ),
      );

      expect(find.text('74'), findsOneWidget);
    },
  );

  testWidgets('uses neutral copy and styling when no trigger exists', (
    tester,
  ) async {
    final insight = AIInsight(gutScore: 70, updatedAt: DateTime.now());

    await tester.pumpWidget(
      host(
        Scaffold(
          body: CustomScrollView(
            slivers: [
              InsightsFeed(
                data: insight,
                patterns: const [],
                series: const [0, 70, 0, 0, 0, 0, 0],
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pattern Check'), findsOneWidget);
    expect(find.text('No confirmed trigger yet'), findsOneWidget);
    final header = tester.widget<Text>(find.text('Pattern Check'));
    expect(header.style?.color, const Color(0xFF334155));
  });

  testWidgets(
    'uses the screenshot-style empty state for Food Impact without evidence',
    (tester) async {
      final insight = AIInsight(gutScore: 70, updatedAt: DateTime.now());

      await tester.pumpWidget(
        host(
          Scaffold(
            body: CustomScrollView(
              slivers: [
                InsightsFeed(
                  data: insight,
                  patterns: const [],
                  series: const [0, 70, 0, 0, 0, 0, 0],
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Food Impact'));
      await tester.pumpAndSettle();

      expect(find.text('Your food.\nYour gut.\nYour impact.'), findsOneWidget);
      expect(
        find.text(
          'Keep scanning foods and logging meals and symptoms to understand how they affect your gut.',
        ),
        findsOneWidget,
      );
      expect(find.text('Food impacts get clearer over time'), findsOneWidget);
      expect(find.text('Scan food'), findsNothing);
      expect(find.text('Track symptoms'), findsNothing);
    },
  );

  testWidgets('shows Food Impact totals, four categories, and an explanation', (
    tester,
  ) async {
    const negativeImpact = FoodImpact(
      food: 'Pizza',
      dateLabel: 'Today',
      effect: 'Reported bloating',
      timeframeLabel: '2 hours',
      emoji: '🍕',
      impactType: 'negative',
    );
    const positiveImpact = FoodImpact(
      food: 'Oats',
      dateLabel: 'Today',
      effect: 'Reported comfortable digestion',
      timeframeLabel: '2 hours',
      emoji: '🥣',
      impactType: 'positive',
    );
    final unknownImpact = FoodImpact.fromMap(const {
      'food': 'Pasta',
      'dateLabel': 'Today',
      'effect': 'No clear response yet',
      'timeframeLabel': '2 hours',
    });
    final insight = AIInsight(
      gutScore: 70,
      updatedAt: DateTime.now(),
      foodImpacts: [
        positiveImpact,
        negativeImpact,
        negativeImpact,
        unknownImpact,
      ],
    );

    await tester.pumpWidget(
      host(
        Scaffold(
          body: CustomScrollView(
            slivers: [
              InsightsFeed(data: insight, patterns: const [], series: const []),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Food Impact'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Food Impact So Far'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('Supportive Food Patterns'), findsOneWidget);
    expect(find.text('Observed Near Symptoms'), findsOneWidget);
    expect(find.text('Negative Impact'), findsOneWidget);
    expect(find.text('Not Enough Data'), findsOneWidget);
    expect(find.text('50%'), findsOneWidget);
    expect(find.text('25%'), findsNWidgets(2));
    await tester.scrollUntilVisible(
      find.text('Your Top Foods'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Your Top Foods'), findsOneWidget);
    expect(
      find.text(
        'Based on your logs, these foods are linked to positive impact for you.',
      ),
      findsOneWidget,
    );
    expect(find.text('Oats'), findsWidgets);
    expect(find.text('Top Foods This Week'), findsNothing);
    expect(
      find.textContaining('No specific healing or trigger foods'),
      findsNothing,
    );
    await tester.scrollUntilVisible(
      find.text('Recent Food Impacts'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Recent Food Impacts'), findsOneWidget);
    expect(find.text('View all'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('labels a single top insight as an early observation', (
    tester,
  ) async {
    final insight = AIInsight(
      gutScore: 70,
      updatedAt: DateTime.now(),
      topInsight: const InsightSummary(
        title: 'Energy after oats',
        description: 'One observation so far.',
        type: 'Pattern',
        frequency: 1,
      ),
    );

    await tester.pumpWidget(
      host(
        Scaffold(
          body: CustomScrollView(
            slivers: [
              InsightsFeed(
                data: insight,
                patterns: const [],
                series: const [0, 70, 0, 0, 0, 0, 0],
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Early observation · 1 observation'), findsOneWidget);
  });
}
