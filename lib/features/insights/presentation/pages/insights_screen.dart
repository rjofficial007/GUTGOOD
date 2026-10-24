import 'package:flutter/material.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/widgets/gut_app_bar.dart';
import 'package:gutgood/features/insights/presentation/providers/insights_notifier.dart';
import 'package:gutgood/features/insights/presentation/widgets/insights_genz_empty_state.dart';
import 'package:gutgood/features/insights/presentation/widgets/insights_home_feed.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

/// The Insights tab — presenting the GutGood Insights feed.
class InsightsScreen extends StatefulWidget {
  const InsightsScreen({super.key});

  /// 7-day chart series for score cards.
  ///
  /// Prefers the current deterministic gut_scores `dailyScores` (0 = no data
  /// that day), then falls back to the current score as a one-day baseline.
  static List<double> scoreWindowFor(InsightsNotifier notifier, AIInsight? insight) {
    try {
      final record = notifier.latestScoreRecord;
      if (record != null && record.dailyScores.isNotEmpty) {
        return [for (final s in record.dailyScores) s.toDouble()];
      }

      if (insight != null && insight.hasGutScore) {
        return [insight.gutScore.toDouble()];
      }
      return const <double>[];
    } catch (_) {
      return const <double>[];
    }
  }

  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<InsightsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<InsightsNotifier>().generateNewInsight();
      }
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.appColorScheme.cardBackground,
    body: SafeArea(
      child: Consumer<InsightsNotifier>(
        builder: (context, notifier, _) {
          final latestInsight = notifier.latestInsight;
          final prioritizedPatterns = notifier.prioritizedPatterns.isNotEmpty ? notifier.prioritizedPatterns : (latestInsight?.detectedPatterns ?? []);

          final scoreSeries = InsightsScreen.scoreWindowFor(notifier, latestInsight);
          final hasUsableInsight = latestInsight != null && latestInsight.status != AIInsight.statusInsufficientData;
          final shouldShowEmptyState =
              !notifier.isSufficient && (latestInsight == null || latestInsight.status == AIInsight.statusInsufficientData || (!latestInsight.hasGutScore && latestInsight.detectedPatterns.isEmpty));
          // Keep the empty-state panel for users who need to build a baseline,
          // but use a feed-shaped skeleton while the first usable insight is
          // still loading or being generated.
          final isInitialLoading = (shouldShowEmptyState || !hasUsableInsight) && (notifier.isLoading || notifier.isGenerating);
          final feedData =
              latestInsight ??
              AIInsight(
                gutScore: 0,
                hasGutScore: false,
                updatedAt: DateTime.now(),
                status: AIInsight.statusInsufficientData,
                origin: AIInsight.originRuleBased,
                type: 'Rule-based',
                confidenceLevel: 'Building baseline',
              );

          if (latestInsight != null && latestInsight.foodSwaps.isEmpty && !notifier.isLoading && notifier.shouldGetBetterFoodSwaps) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && notifier.shouldGetBetterFoodSwaps) {
                notifier.getBetterFoodSwaps();
              }
            });
          }

          final showEmptyState = shouldShowEmptyState && !isInitialLoading;

          return CustomScrollView(
            slivers: [
              GutSliverAppBar(
                title: AppStrings.insightsTab,
                actions: const [_InsightsTodayAction()],
              ),
              if (isInitialLoading)
                const InsightsHomeFeedSkeleton()
              else if (showEmptyState)
                SliverToBoxAdapter(
                  child: InsightsGenzEmptyState(recentMeals: notifier.recentMeals),
                )
              else
                InsightsHomeFeed(
                  data: feedData,
                  patterns: prioritizedPatterns,
                  series: scoreSeries,
                  swapRecommendations: notifier.betterFoodSwaps,
                  isLoadingSwaps: notifier.isLoadingBetterFoodSwaps,
                ),
            ],
          );
        },
      ),
    ),
  );
}

class _InsightsTodayAction extends StatelessWidget {
  const _InsightsTodayAction();

  @override
  Widget build(BuildContext context) {
    final colors = context.appColorScheme;
    final dateLabel = DateFormat('EEE, MMM d').format(DateTime.now());

    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 12),
      child: Center(
        child: Semantics(
          label: 'Today, $dateLabel',
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: colors.lavender,
              borderRadius: BorderRadius.circular(13),
            ),
            child: ExcludeSemantics(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    LucideIcons.calendarDays,
                    size: 14,
                    color: colors.textPrimary,
                  ),
                  const SizedBox(width: 7),
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Today',
                        style: AppTextStyles.resolve(
                          AppTextRole.caption,
                          weight: AppTextWeight.bold,
                        ).copyWith(
                          fontSize: 10,
                          height: 1.05,
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        dateLabel,
                        style: AppTextStyles.resolve(AppTextRole.caption).copyWith(
                          fontSize: 9,
                          height: 1.05,
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
