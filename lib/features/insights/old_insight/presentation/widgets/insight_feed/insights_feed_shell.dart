part of 'insights_feed.dart';

/// Insights feed shell and filter controls.

bool _hasFoodImpactEvidence(AIInsight insight) {
  final balance = insight.foodImpactBalance;
  final hasBalance = balance != null && (balance.positivePercent > 0 || balance.neutralPercent > 0 || balance.negativePercent > 0);
  return hasBalance ||
      insight.foodImpacts.isNotEmpty ||
      insight.healingFoods.isNotEmpty ||
      insight.healingSummary?.foods.isNotEmpty == true ||
      insight.triggerFoods.isNotEmpty ||
      insight.triggerSummary?.foods.isNotEmpty == true;
}

/// Legacy tabbed feed retained in source for a future re-introduction.
///
/// The active Insights route no longer mounts this widget, so the Patterns,
/// Food Impact, and Weekly Recap tabs and sections are currently dormant. Their
/// data derivation and backend pipelines are unchanged.
class InsightsFeed extends StatefulWidget {
  const InsightsFeed({
    super.key,
    required this.data,
    required this.patterns,
    this.series = const [],
    this.history = const [],
    this.isLoading = false,
    this.recentMeals = 0,
    this.recentSymptoms = 0,
    this.showForYouProgress = false,
    this.hasEnoughDataForInsight = true,
    this.hasGeneratedInsight = true,
  });

  final AIInsight data;
  final List<BodyPattern> patterns;
  final List<double> series;
  final List<AIInsight> history;
  final bool isLoading;
  final int recentMeals;
  final int recentSymptoms;
  final bool showForYouProgress;
  final bool hasEnoughDataForInsight;
  final bool hasGeneratedInsight;

  @override
  State<InsightsFeed> createState() => _InsightsFeedState();
}

class _InsightsFeedState extends State<InsightsFeed> {
  String _selectedFilter = 'For You';

  @override
  Widget build(BuildContext context) {
    final scoreRecord = WhyScoreSheet.resolveRecord(context);
    final currentData = widget.data.copyWith(gutScore: WhyScoreSheet.resolveScore(context, widget.data), hasGutScore: WhyScoreSheet.hasScore(context, widget.data));
    final scored = scoreRecord?.scoredScores ?? widget.series.where((score) => score > 0).map((score) => score.round()).toList();
    final delta = scored.length > 1 ? scored.last - scored[scored.length - 2] : null;
    final improving = InsightFeedDerivations.buildImprovingData(currentData, scored.map((score) => score.toDouble()).toList(), widget.history);
    final watch = InsightFeedDerivations.buildWatchData(widget.data, widget.patterns);

    final isPatternsTab = _selectedFilter == 'Patterns';
    final isFoodImpactTab = _selectedFilter == 'Food Impact';
    final hasFoodImpactEvidence = _hasFoodImpactEvidence(widget.data);
    final isWeeklyRecapTab = _selectedFilter == 'Weekly Recap';
    final hasWeeklyRecap = isWeeklyRecapAvailable(widget.data.weeklyRecap);
    final isForYouEmpty = _selectedFilter == 'For You' &&
        ((widget.showForYouProgress && !widget.hasGeneratedInsight && !widget.hasEnoughDataForInsight) ||
            (!currentData.hasGutScore &&
                widget.data.topInsight == null &&
                widget.patterns.isEmpty &&
                !hasFoodImpactEvidence));
    final showEmptyState =
        (isPatternsTab && widget.patterns.isEmpty) ||
        (isFoodImpactTab && !hasFoodImpactEvidence) ||
        (isWeeklyRecapTab && !hasWeeklyRecap) ||
        isForYouEmpty;

    Widget? emptyState;
    if (isPatternsTab && widget.patterns.isEmpty) {
      emptyState = const _EmptyPatternsState();
    } else if (isFoodImpactTab && !hasFoodImpactEvidence) {
      emptyState = const GuidedEmptyState(
        headline: 'Your food.\nYour gut.\nYour impact.',
        description: 'Keep scanning foods and logging meals and symptoms to understand how they affect your gut.',
        footerTitle: 'Food impacts get clearer over time',
        footerDescription: 'Keep logging to unlock more personalized food impact insights.',
        fillAvailableHeight: true,
      );
    } else if (isWeeklyRecapTab && !hasWeeklyRecap) {
      emptyState = const GuidedEmptyState(
        headline: 'Your week.\nYour score.\nYour recap.',
        description: 'Keep logging meals and symptoms this week. Your Sunday–Saturday recap will appear here on Saturday.',
        footerTitle: 'Your weekly recap gets clearer over time',
        footerDescription: 'Keep logging meals and symptoms to unlock a more meaningful weekly summary.',
        fillAvailableHeight: true,
      );
    } else if (isForYouEmpty) {
      emptyState = GuidedEmptyState(
        headline: 'Your food.\nYour symptoms.\nYour insights.',
        description: 'Scan 3 food meals and log 1 symptom to build your baseline and unlock your insights.',
        progressItems: widget.showForYouProgress
            ? [
                GuidedEmptyStateProgressItem(
                  label: 'Meal logs',
                  count: widget.recentMeals,
                  target: InsightsNotifier.initialMealLogTarget,
                ),
                GuidedEmptyStateProgressItem(
                  label: 'Symptom check-ins',
                  count: widget.recentSymptoms,
                  target: InsightsNotifier.initialSymptomLogTarget,
                ),
              ]
            : const [],
        progressIsLoading: widget.isLoading,
        footerTitle: 'Understanding Your Body',
        footerDescription: 'Your food logs are analyzed alongside symptoms to calculate your Gut Score and uncover tailored health patterns.',
        fillAvailableHeight: !currentData.hasGutScore || !widget.hasGeneratedInsight,
      );
    }

    return SliverMainAxisGroup(
      slivers: [
        SliverPersistentHeader(
          pinned: true,
          delegate: _StickyTabBarDelegate(
            isCupertino: AppVisualStyle.useCupertinoLook,
            child: Container(
              color: context.appColorScheme.cardBackground,
              padding: EdgeInsets.only(top: 0.w, bottom: 8.w, left: 16.w, right: 16.w),
              alignment: Alignment.centerLeft,
              child: _InsightsHeaderWidget(selectedFilter: _selectedFilter, onFilterSelected: (filter) => setState(() => _selectedFilter = filter)),
            ),
          ),
        ),
        if (isForYouEmpty && widget.hasGeneratedInsight && widget.showForYouProgress && currentData.hasGutScore)
          SliverPadding(
            padding: EdgeInsets.fromLTRB(16.w, 10.w, 16.w, 28.w),
            sliver: SliverToBoxAdapter(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _ForYouGutScoreCard(data: widget.data, series: widget.series, delta: delta),
                  Gap.h12,
                  emptyState!,
                ],
              ),
            ),
          )
        else if (widget.isLoading && isForYouEmpty && widget.showForYouProgress)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(16.w, 10.w, 16.w, 28.w),
              child: emptyState!,
            ),
          )
        else if (widget.isLoading)
          SliverPadding(
            padding: const EdgeInsets.all(20),
            sliver: SliverToBoxAdapter(
              child: InsightLoadingState(
                variant: switch (_selectedFilter) {
                  'Patterns' => InsightLoadingVariant.patterns,
                  'Food Impact' => InsightLoadingVariant.foodImpact,
                  'Weekly Recap' => InsightLoadingVariant.weeklyRecap,
                  _ => InsightLoadingVariant.forYou,
                },
              ),
            ),
          )
        else if (showEmptyState)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(16.w, 10.w, 16.w, 28.w),
              child: emptyState!,
            ),
          )
        else
        SliverPadding(
          padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 28.w),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              // -------------------------------------------------------------------
              // TAB: PATTERNS
              // -------------------------------------------------------------------
              if (isPatternsTab) ...[
                Gap.h10,
                // Detected Pattern Cards
                if (widget.patterns.isNotEmpty) ...[
                  for (final pattern in widget.patterns) ...[
                    PatternCard(pattern: pattern, onTap: () => context.push(AppRoutes.patternDetail, extra: pattern)),
                    Gap.h10,
                  ],
                ],
                const _PatternGenerationLogButton(),
              ] else if (isFoodImpactTab) ...[
                // -------------------------------------------------------------------
                // TAB: FOOD IMPACT
                // -------------------------------------------------------------------
                Gap.h10,
                if (hasFoodImpactEvidence) ...[
                  // 1. Food Impact Balance Hero Card
                  _FoodImpactBalanceHeroCard(balance: widget.data.foodImpactBalance, foodImpacts: widget.data.foodImpacts),
                  Gap.h10,

                  // 2. Side-by-Side: Top Healing Foods & Top Trigger Food
                  _SideBySideHealingAndTriggerCards(insight: widget.data),
                  Gap.h10,

                  // 4. Top Foods This Week
                  _TopFoodsSection(insight: widget.data),
                  Gap.h10,

                  // 5. Recent Food Impacts List
                  _RecentFoodImpactsSection(
                    impacts: widget.data.foodImpacts,
                    onSeeAll: () => context.push(AppRoutes.foodIntelligence, extra: widget.data),
                  ),
                ],
              ] else if (isWeeklyRecapTab) ...[
                // -------------------------------------------------------------------
                // TAB: WEEKLY RECAP
                // -------------------------------------------------------------------
                WeeklyRecapView(data: widget.data, series: widget.data.hasGutScore ? widget.series : const [], patterns: widget.patterns, history: widget.history),
              ] else ...[
                // -------------------------------------------------------------------
                // TAB: FOR YOU
                // -------------------------------------------------------------------
                // HERO CARD: Gut Score & On Track

                if (currentData.hasGutScore) ...[
                  _ForYouGutScoreCard(data: widget.data, series: widget.series, delta: delta),
                ] else ...[
                  InsightScoreCard(score: null, delta: null, onTap: null, onWhyTap: () => WhyScoreSheet.show(context, widget.data)),
                ],
                Gap.h10,

                if (_selectedFilter == 'For You') ...[
                  // TOP INSIGHT CARD (Replaces duplicate PatternCard on For You tab)
                  if (widget.data.topInsight != null)
                    TopInsightCard(
                      topInsight: widget.data.topInsight!,
                      onTap: () => context.push(AppRoutes.smartInsightDetail, extra: widget.data.topInsight),
                    )
                  else if (widget.patterns.isNotEmpty)
                    PatternCard(
                      pattern: widget.patterns.first,
                      onTap: () => context.push(AppRoutes.patternDetail, extra: widget.patterns.first),
                    ),
                  Gap.h10,

                  // SIDE-BY-SIDE CARDS: What's Improving & Something to Watch
                  _SideBySideImprovingAndWatch(
                    improvingData: improving,
                    series: currentData.hasGutScore ? widget.series : const [],
                    observationCount: widget.data.topInsight?.frequency,
                    watchData: watch,
                    onImprovingTap: () {
                      final hasEnoughData = scored.length > 1;
                      context.push(
                        AppRoutes.highlightDetail,
                        extra: HighlightDetailArgs(
                          tag: hasEnoughData ? 'Your Progress' : 'Building Baseline',
                          emoji: '🌱',
                          title: improving.headline,
                          body: hasEnoughData ? improving.encouragement : 'We’re learning what works for you.',
                          accentColor: 0xFF1F7A3D,
                          backgroundColor: 0xFFE7F6E7,
                          chartType: 'healing',
                          chartValues: widget.series,
                          footLeft: 'this window',
                          frequency: improving.deltaPts == 0 ? null : '${improving.deltaPts > 0 ? '+' : ''}${improving.deltaPts} pts',
                        ),
                      );
                    },
                    onWatchTap: (watch == null || watch.pattern == null || watch.title.isEmpty || watch.title == 'No Triggers Detected')
                        ? null
                        : () => context.push(
                            AppRoutes.highlightDetail,
                            extra: HighlightDetailArgs(
                              tag: 'Something to Watch',
                              emoji: '⚠️',
                              title: watch.title,
                              body: watch.description,
                              accentColor: 0xFFC4302B,
                              backgroundColor: 0xFFFFF1F0,
                              chartType: 'trigger',
                              chartValues: const [],
                              footLeft: watch.windowLabel,
                              frequency: watch.pattern?.frequency != null ? '${watch.pattern!.frequency} occurrences' : watch.meta,
                              whyPoints: watch.pattern?.commonFactors.map((f) => f.label).toList() ?? const [],
                            ),
                          ),
                  ),

                  Gap.h16,
                  Container(
                    padding: EdgeInsets.all(12.w),
                    decoration: BoxDecoration(
                      color: context.insightColor(const Color(0xFFF8FAFC)),
                      borderRadius: BorderRadius.circular(14.w),
                      border: Border.all(color: context.insightColor(const Color(0xFFE2E8F0))),
                    ),
                    child: Row(
                      children: [
                        Icon(LucideIcons.shieldAlert, size: 16.w, color: context.insightColor(const Color(0xFF94A3B8))),
                        Gap.w10,
                        Expanded(
                          child: Text(
                            'Patterns reflect associations in your logs, not confirmed allergies or medical diagnoses. Missing symptom follow-ups are unknown, not symptom-free.',
                            style: AppTextStyles.resolve(
                                  AppTextRole.caption,
                                  height: 1.35,
                                )
                                .copyWith(
                                  color: context.insightColor(const Color(0xFF64748B)),
                                ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (GenerateInsightAiInterpretationUseCase.canExplain(widget.data)) ...[
                    Gap.h10,
                    Consumer<InsightsNotifier>(
                      builder: (context, notifier, _) => InsightAiContextCard(
                        interpretation: notifier.aiInterpretationFor(widget.data),
                        isLoading: notifier.isGeneratingAiInterpretation,
                        errorMessage: notifier.aiInterpretationError,
                        onGenerate: () => notifier.generateAiInterpretation(widget.data),
                      ),
                    ),
                  ],
                ],
              ],
            ]),
          ),
        ),
      ],
    );
  }
}

class _StickyTabBarDelegate extends SliverPersistentHeaderDelegate {
  _StickyTabBarDelegate({required this.child, required this.isCupertino});
  final Widget child;
  final bool isCupertino;

  double get _extent => isCupertino ? 44 + 14.w : 44.w;

  @override
  double get minExtent => _extent;
  @override
  double get maxExtent => _extent;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => child;

  @override
  bool shouldRebuild(_StickyTabBarDelegate oldDelegate) => oldDelegate.isCupertino != isCupertino || oldDelegate.child != child;
}

// =============================================================================
// HEADER & FILTER CHIPS WIDGET
// =============================================================================
class _InsightsHeaderWidget extends StatelessWidget {
  const _InsightsHeaderWidget({required this.selectedFilter, required this.onFilterSelected});
  final String selectedFilter;
  final ValueChanged<String> onFilterSelected;

  @override
  Widget build(BuildContext context) => AppPillTabBar(
    tabs: const ['For You', 'Patterns', 'Food Impact', 'Weekly Recap'],
    selectedTab: selectedFilter,
    onChanged: onFilterSelected,
  );
}

// =============================================================================
// FOOD IMPACT TAB: 1. FOOD IMPACT BALANCE HERO CARD (Compact Layout)
// =============================================================================
