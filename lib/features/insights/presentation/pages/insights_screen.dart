import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/router/app_routes.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/widgets/gut_app_bar.dart';
import 'package:gutgood/features/insights/presentation/providers/insights_notifier.dart';
import 'package:gutgood/features/insights/presentation/widgets/insights_home_feed.dart';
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
            final isLoading = (latestInsight == null || latestInsight.status == AIInsight.statusInsufficientData) && (notifier.isLoading || notifier.isGenerating);
            final feedData = latestInsight ??
                AIInsight(
                  gutScore: 0,
                  hasGutScore: false,
                  updatedAt: DateTime.now(),
                  status: AIInsight.statusInsufficientData,
                  origin: AIInsight.originRuleBased,
                  type: 'Rule-based',
                  confidenceLevel: 'Building baseline',
                );

            if (latestInsight != null &&
                latestInsight.foodSwaps.isEmpty &&
                !notifier.isLoading &&
                notifier.shouldGetBetterFoodSwaps) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted && notifier.shouldGetBetterFoodSwaps) {
                  notifier.getBetterFoodSwaps();
                }
              });
            }

            return CustomScrollView(
              slivers: [
                GutSliverAppBar(
                  titleWidget: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        AppStrings.insightsTab.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.headingMd.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        'Your food. Your patterns. A healthier you.',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.resolve(
                          AppTextRole.footnote,
                          weight: AppTextWeight.regular,
                        ).copyWith(color: context.appColorScheme.textSecondary),
                      ),
                    ],
                  ),
                  actions: [
                    IconButton(
                      tooltip: 'Insight History',
                      icon: Icon(
                        AppIcons.history,
                        color: context.appColorScheme.textPrimary,
                        size: AppSizes.icon20,
                      ),
                      onPressed: () => context.push(AppRoutes.insightHistory),
                    ),
                  ],
                ),
                InsightsHomeFeed(
                  data: feedData,
                  patterns: prioritizedPatterns,
                  series: scoreSeries,
                  isLoading: isLoading,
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
