import 'package:flutter/material.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_palette.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/core/widgets/gut_app_bar.dart';
import 'package:gutgood/features/insights/presentation/providers/insights_notifier.dart';
import 'package:gutgood/features/insights/presentation/widgets/insights_genz_empty_state.dart';
import 'package:gutgood/features/insights/presentation/widgets/insights_home_feed.dart';
import 'package:provider/provider.dart';
import 'package:shimmer/shimmer.dart';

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
          final hasNoUsableInsight = latestInsight == null || latestInsight.status == AIInsight.statusInsufficientData;
          final shouldShowEmptyState =
              !notifier.isSufficient && (latestInsight == null || latestInsight.status == AIInsight.statusInsufficientData || (!latestInsight.hasGutScore && latestInsight.detectedPatterns.isEmpty));
          final isInitialLoading = shouldShowEmptyState && (notifier.isLoading || notifier.isGenerating);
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
              const GutSliverAppBar(title: AppStrings.insightsTab),
              if (isInitialLoading)
                SliverToBoxAdapter(child: _InsightsLoadingSkeleton(textColor: context.appColorScheme.textMuted))
              else if (showEmptyState)
                SliverToBoxAdapter(
                  child: InsightsGenzEmptyState(recentMeals: notifier.recentMeals, isLoading: notifier.isLoading),
                )
              else
                InsightsHomeFeed(
                  data: feedData,
                  patterns: prioritizedPatterns,
                  series: scoreSeries,
                  isLoading: hasNoUsableInsight && (notifier.isLoading || notifier.isGenerating),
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

class _InsightsLoadingSkeleton extends StatelessWidget {
  const _InsightsLoadingSkeleton({required this.textColor});

  final Color textColor;

  @override
  Widget build(BuildContext context) {
    final cardColor = Theme.of(context).brightness == Brightness.dark ? const Color(0xFF171717) : Colors.white;

    return Semantics(
      label: 'Loading your insights',
      liveRegion: true,
      child: ExcludeSemantics(
        child: Padding(
          padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 28.h),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'loading your insights',
                style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold).copyWith(color: textColor),
              ),
              SizedBox(height: 14.h),
              _shimmer(
                context,
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _block(width: 112.w, height: 11.h, radius: 6.w),
                    SizedBox(height: 10.h),
                    _block(width: 286.w, height: 32.h, radius: 10.w),
                  ],
                ),
              ),
              SizedBox(height: 16.h),
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(20.w),
                decoration: BoxDecoration(color: cardColor, borderRadius: BorderRadius.circular(30.w)),
                child: _shimmer(
                  context,
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _block(width: 128.w, height: 11.h, radius: 6.w),
                      SizedBox(height: 16.h),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          _block(width: 148.w, height: 74.h, radius: 12.w),
                          SizedBox(width: 10.w),
                          Padding(
                            padding: EdgeInsets.only(bottom: 8.h),
                            child: _block(width: 58.w, height: 23.h, radius: 6.w),
                          ),
                        ],
                      ),
                      SizedBox(height: 14.h),
                      _block(width: 150.w, height: 26.h, radius: 10.w),
                      SizedBox(height: 18.h),
                      SizedBox(
                        height: 76.h,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            for (final barHeight in [30.0, 48.0, 40.0, 64.0, 52.0, 34.0, 58.0])
                              Expanded(
                                child: Center(
                                  child: _block(width: 13.w, height: barHeight.h, radius: 8.w),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: 20.h),
              _shimmer(context, _block(width: 98.w, height: 19.h, radius: 7.w)),
              SizedBox(height: 10.h),
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(16.w),
                decoration: BoxDecoration(color: cardColor, borderRadius: BorderRadius.circular(28.w)),
                child: _shimmer(
                  context,
                  Row(
                    children: [
                      _block(width: 48.w, height: 48.w, radius: 13.w),
                      SizedBox(width: 14.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _block(width: 154.w, height: 16.h, radius: 6.w),
                            SizedBox(height: 9.h),
                            _block(width: double.infinity, height: 11.h, radius: 5.w),
                            SizedBox(height: 7.h),
                            _block(width: 116.w, height: 11.h, radius: 5.w),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: 20.h),
              _shimmer(context, _block(width: 110.w, height: 19.h, radius: 7.w)),
              SizedBox(height: 10.h),
              for (var index = 0; index < 2; index++) ...[
                Container(
                  width: double.infinity,
                  margin: EdgeInsets.only(bottom: 10.h),
                  padding: EdgeInsets.all(12.w),
                  decoration: BoxDecoration(color: cardColor, borderRadius: BorderRadius.circular(22.w)),
                  child: _shimmer(
                    context,
                    Row(
                      children: [
                        _block(width: 54.w, height: 54.w, radius: 14.w),
                        SizedBox(width: 12.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _block(width: 162.w, height: 14.h, radius: 6.w),
                              SizedBox(height: 8.h),
                              _block(width: double.infinity, height: 10.h, radius: 5.w),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _shimmer(BuildContext context, Widget child) => Shimmer.fromColors(baseColor: AppPalette.shimmerBase(context), highlightColor: AppPalette.shimmerHighlight(context), child: child);

  Widget _block({required double width, required double height, double radius = 8}) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(radius)),
  );
}
