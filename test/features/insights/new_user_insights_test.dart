import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/app/theme/app_theme.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/features/insights/domain/models/food_pattern_summary.dart';
import 'package:gutgood/features/insights/presentation/pages/highlight_detail_screen.dart';
import 'package:gutgood/features/insights/presentation/pages/insights_screen.dart';
import 'package:gutgood/features/insights/presentation/providers/insights_notifier.dart';
import 'package:gutgood/features/insights/presentation/widgets/insights_genz_empty_state.dart';
import 'package:gutgood/features/insights/presentation/widgets/insights_home_feed.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class FakeInsightsNotifier extends ChangeNotifier implements InsightsNotifier {
  FakeInsightsNotifier({
    this.fakeLatestInsight,
    this.fakeIsSufficient = false,
    this.fakeIsLoading = false,
    this.fakeIsGenerating = false,
    this.fakeTotalMeals = 0,
    this.fakeTotalSymptoms = 0,
    this.fakeTotalScans = 0,
  });

  final AIInsight? fakeLatestInsight;
  final bool fakeIsSufficient;
  final bool fakeIsLoading;
  final bool fakeIsGenerating;
  final int fakeTotalMeals;
  final int fakeTotalSymptoms;
  final int fakeTotalScans;
  final ValueNotifier<BetterFoodSwapsState> _betterFoodSwapsState = ValueNotifier(const BetterFoodSwapsState());

  @override
  String? get errorMessage => null;

  @override
  Future<void> retry() async {}

  @override
  AIInsight? get latestInsight => fakeLatestInsight;

  @override
  GutScoreRecord? get latestScoreRecord => null;

  @override
  List<FoodSwap> get betterFoodSwaps => const [];

  @override
  ValueListenable<BetterFoodSwapsState> get betterFoodSwapsListenable => _betterFoodSwapsState;

  @override
  bool get isLoadingBetterFoodSwaps => false;

  @override
  bool get shouldGetBetterFoodSwaps => false;

  @override
  bool get isSufficient => fakeIsSufficient;

  @override
  bool get isLoading => fakeIsLoading;

  @override
  bool get isGenerating => fakeIsGenerating;

  @override
  int get totalMeals => fakeTotalMeals;

  @override
  int get totalSymptoms => fakeTotalSymptoms;

  @override
  int get totalScans => fakeTotalScans;

  @override
  int get totalFoodScans => fakeTotalMeals;

  @override
  int get recentMeals => fakeTotalMeals;

  @override
  int get recentSymptoms => fakeTotalSymptoms;

  @override
  FoodPatternSummary get foodPatternSummary => const FoodPatternSummary();

  @override
  List<AIInsight> get insightHistory => fakeLatestInsight != null ? [fakeLatestInsight!] : [];

  @override
  List<BodyPattern> get prioritizedPatterns => fakeLatestInsight?.detectedPatterns ?? [];

  @override
  List<HealthAlert> get healthAlerts => [];

  @override
  Future<void> generateNewInsight({bool force = false}) async {}

  @override
  Future<void> getBetterFoodSwaps() async {}

  @override
  Future<PatternDetailExplanation?> generatePatternDetailExplanation(AIInsight insight, BodyPattern pattern) async => null;

  @override
  Future<PatternDetailExplanation?> generateFoodPatternExplanation(AIInsight insight, FoodPatternSummary foodPattern) async => null;

  @override
  Future<void> markAllAlertsAsRead() async {}
}

void main() {
  Widget buildTestableWidget(InsightsNotifier notifier) => MaterialApp(
    theme: AppTheme.lightTheme,
    home: Builder(
      builder: (context) {
        Responsive.init(context);
        return ChangeNotifierProvider<InsightsNotifier>.value(value: notifier, child: const InsightsScreen());
      },
    ),
  );

  testWidgets('New user with no insight sees the current learning empty state without mock data', (WidgetTester tester) async {
    final notifier = FakeInsightsNotifier(fakeLatestInsight: null, fakeIsSufficient: false);

    await tester.pumpWidget(buildTestableWidget(notifier));
    await tester.pumpAndSettle();

    expect(find.byType(InsightsGenzEmptyState), findsOneWidget);
    expect(find.textContaining('unlock your'), findsOneWidget);
    expect(find.textContaining('scan a meal'), findsOneWidget);

    // Should NOT show mock gut score 78 or mock trigger texts
    expect(find.text('78'), findsNothing);
    expect(find.textContaining('Fried Foods → Bloating'), findsNothing);
  });

  testWidgets('Existing user with real insight shows the current Insights feed with real score', (WidgetTester tester) async {
    final realInsight = AIInsight(gutScore: 85, scoreDiff: '+5', updatedAt: DateTime.now());

    final notifier = FakeInsightsNotifier(fakeLatestInsight: realInsight, fakeIsSufficient: true);

    await tester.pumpWidget(buildTestableWidget(notifier));
    await tester.pumpAndSettle();

    // Existing users with data use the feed, not the first-use empty state.
    expect(find.byType(InsightsGenzEmptyState), findsNothing);
    expect(find.byType(InsightsHomeFeed), findsOneWidget);

    // Should display real score 85
    expect(find.text('85'), findsAtLeastNWidgets(1));
  });

  testWidgets('Empty contributing foods shows guidance instead of example foods', (WidgetTester tester) async {
    const args = HighlightDetailArgs(tag: 'Improving', title: 'Food and symptom snapshot', accentColor: 0xFF1F7A3D, backgroundColor: 0xFFE7F6E7, chartType: 'healing');

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Builder(
          builder: (context) {
            Responsive.init(context);
            return const HighlightDetailScreen(args: args);
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No recurring pattern yet'), findsOneWidget);
    expect(find.text('Vegetable Fiber'), findsNothing);
    expect(find.text('Fermented Foods'), findsNothing);
    expect(find.text('High Impact'), findsNothing);
  });
}
