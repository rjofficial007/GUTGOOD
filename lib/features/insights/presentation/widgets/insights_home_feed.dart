import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:gutgood/core/constants/app_assets.dart';
import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/router/app_routes.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/features/insights/domain/models/food_pattern_summary.dart';
import 'package:gutgood/features/insights/presentation/providers/insights_notifier.dart';
import 'package:gutgood/features/insights/presentation/widgets/better_food_swap_card.dart';
import 'package:gutgood/features/insights/presentation/widgets/gutgood_score_instagram_share.dart';
import 'package:gutgood/features/insights/presentation/widgets/insight_ai_quota_notice.dart';
import 'package:gutgood/features/insights/presentation/widgets/insights_pattern_style.dart';
import 'package:gutgood/features/insights/presentation/widgets/score_data_resolver.dart';
import 'package:gutgood/features/profile/presentation/providers/profile_provider.dart';
import 'package:gutgood/features/profile/presentation/widgets/cycle_sync_summary_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shimmer/shimmer.dart';

/// Feed-shaped loading state shown until the first usable insight is ready.
/// Keeping the card silhouettes here prevents placeholder scores or generic
/// insight copy from looking like real user data.
class InsightsHomeFeedSkeleton extends StatelessWidget {
  const InsightsHomeFeedSkeleton({super.key});

  @override
  Widget build(BuildContext context) => SliverToBoxAdapter(
    child: Semantics(
      label: 'Loading your insights',
      liveRegion: true,
      child: ExcludeSemantics(
        child: Padding(
          padding: EdgeInsets.fromLTRB(16.w, 6.w, 16.w, 28.w),
          child: Column(children: [const _GutScoreCardSkeleton(), Gap.h20, const _InsightsSectionsSkeleton()]),
        ),
      ),
    ),
  );
}

class _GutScoreCardSkeleton extends StatelessWidget {
  const _GutScoreCardSkeleton();

  @override
  Widget build(BuildContext context) => _InsightsShimmer(
    baseColor: const Color(0xFF7185FF),
    highlightColor: const Color(0xFFA9B6FF),
    child: Container(
      width: double.infinity,
      height: 216.w,
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(28.w)),
    ),
  );
}

class _NoticingSectionSkeleton extends StatelessWidget {
  const _NoticingSectionSkeleton();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return _InsightsShimmer(
      baseColor: isDark ? const Color(0xFF292A30) : const Color(0xFFE7E4EC),
      highlightColor: isDark ? const Color(0xFF3A3B43) : const Color(0xFFFAF9FC),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _InsightsPlaceholder(width: 148.w, height: 18.w, radius: 8.w),
          Gap.h12,
          LayoutBuilder(
            builder: (context, constraints) {
              final gap = 8.w;
              final cardWidth = (constraints.maxWidth - gap * 2) / 3;
              return Row(
                children: [
                  for (var i = 0; i < 3; i++) ...[
                    SizedBox(
                      width: cardWidth,
                      child: _InsightsPlaceholder(height: 184.w, radius: 20.w),
                    ),
                    if (i < 2) Gap.w8,
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _InsightsSectionsSkeleton extends StatelessWidget {
  const _InsightsSectionsSkeleton();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return _InsightsShimmer(
      baseColor: isDark ? const Color(0xFF292A30) : const Color(0xFFE7E4EC),
      highlightColor: isDark ? const Color(0xFF3A3B43) : const Color(0xFFFAF9FC),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Cycle Sync Card Shimmer ──
          _InsightsPlaceholder(height: 96.w, radius: 20.w),
          Gap.h24,

          // ── "What we're noticing" Header + 3 Pattern Cards Shimmer ──
          _InsightsPlaceholder(width: 148.w, height: 18.w, radius: 8.w),
          Gap.h12,
          LayoutBuilder(
            builder: (context, constraints) {
              final gap = 8.w;
              final cardWidth = (constraints.maxWidth - gap * 2) / 3;
              return Row(
                children: [
                  for (var i = 0; i < 3; i++) ...[
                    SizedBox(
                      width: cardWidth,
                      child: _InsightsPlaceholder(height: 184.w, radius: 20.w),
                    ),
                    if (i < 2) Gap.w8,
                  ],
                ],
              );
            },
          ),
          Gap.h24,

          // ── "Better food swaps" Header + Swap Card Shimmer ──
          _InsightsPlaceholder(width: 136.w, height: 18.w, radius: 8.w),
          Gap.h12,
          LayoutBuilder(
            builder: (context, constraints) {
              final tileWidth = (constraints.maxWidth - 48.w) / 2;
              final tileHeight = tileWidth / 1.55;
              return Row(
                children: [
                  Expanded(
                    child: _InsightsPlaceholder(height: tileHeight, radius: 17.w),
                  ),
                  SizedBox(
                    width: 48.w,
                    child: Center(
                      child: _InsightsPlaceholder(width: 34.w, height: 34.w, radius: 100.w),
                    ),
                  ),
                  Expanded(
                    child: _InsightsPlaceholder(height: tileHeight, radius: 17.w),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _InsightsShimmer extends StatelessWidget {
  const _InsightsShimmer({required this.child, required this.baseColor, required this.highlightColor});

  final Widget child;
  final Color baseColor;
  final Color highlightColor;

  @override
  Widget build(BuildContext context) => Shimmer.fromColors(baseColor: baseColor, highlightColor: highlightColor, period: const Duration(milliseconds: 1400), child: child);
}

class _InsightsPlaceholder extends StatelessWidget {
  const _InsightsPlaceholder({this.width, required this.height, this.radius = 8});

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(color: context.appColorScheme.elevatedSurface, borderRadius: BorderRadius.circular(radius)),
  );
}

/// The Insights page feed built with full GenZ UI/UX cards and smooth motion effects.
class InsightsHomeFeed extends StatelessWidget {
  const InsightsHomeFeed({super.key, required this.data, required this.patterns, required this.series});

  final AIInsight data;
  final List<BodyPattern> patterns;
  final List<double> series;

  @override
  Widget build(BuildContext context) {
    final scoreRecord = ScoreDataResolver.resolveRecord(context);
    final now = DateTime.now();
    final currentWeekStart = _scoreWeekStart(now);
    final scoreRecordIsCurrentWeek = scoreRecord != null && _scoreWeekStart(scoreRecord.periodFrom) == currentWeekStart;
    final recap = data.weeklyRecap;
    final recapWeekStart = recap?.periodFrom == null ? null : _scoreWeekStart(recap!.periodFrom!.toLocal());
    final recapIsPreviousWeek = recapWeekStart != null && recapWeekStart.isBefore(currentWeekStart) && (recap?.scoredDayCount ?? 0) > 0 && recap?.avgScore != null;
    final recordIsPreviousWeek = scoreRecord?.hasScore == true && !scoreRecordIsCurrentWeek;
    final hasOngoingScore = scoreRecord == null
        ? ScoreDataResolver.hasScore(context, data)
        : scoreRecord.hasAllTimeData
        ? scoreRecord.hasAllTimeScore
        : scoreRecord.hasContinuityData
        ? scoreRecord.hasContinuityScore
        : scoreRecordIsCurrentWeek && scoreRecord.hasScore;
    final showPreviousScore = !hasOngoingScore && (recapIsPreviousWeek || recordIsPreviousWeek);
    final previousScore = recapIsPreviousWeek ? recap!.avgScore! : (scoreRecord?.hasContinuityScore == true ? scoreRecord!.continuityScore : scoreRecord?.gutScore ?? 0);
    final previousWeekStart = recapIsPreviousWeek ? recapWeekStart : (recordIsPreviousWeek ? _scoreWeekStart(scoreRecord!.periodFrom) : null);
    final previousScoreTag = previousWeekStart != null && _isPreviousCalendarWeek(previousWeekStart, currentWeekStart) ? 'Last week' : 'Previous score';
    final score = showPreviousScore ? previousScore : ScoreDataResolver.resolveScore(context, data);
    final hasScore = hasOngoingScore || showPreviousScore;
    final profile = Provider.of<ProfileNotifier?>(context)?.profile;
    final chartValues = showPreviousScore && recapIsPreviousWeek && recap?.gutScoreTrend?.isNotEmpty == true
        ? recap!.gutScoreTrend!.map((value) => value.toDouble()).toList()
        : scoreRecord?.dailyScores.isNotEmpty == true
        ? scoreRecord!.dailyScores.map((value) => value.toDouble()).toList()
        : series;
    final hasScoreBeforeToday = _hasScoredDayBeforeToday(scoreRecord);
    final isStartingBaseline = hasScore && !hasScoreBeforeToday;
    final dailyScoreComparison = showPreviousScore || isStartingBaseline ? null : _resolveYesterdayAndTodayComparison(scoreRecord);
    final fallbackTagResult = ScoreDataResolver.resolveTag(hasScore: hasScore, scoreRecord: scoreRecord, series: series, hasPreviousWeekScore: recapIsPreviousWeek);
    final tagResult = showPreviousScore
        ? GutScoreTagResult(text: previousScoreTag, tone: GenzTone.blue)
        : isStartingBaseline
        ? const GutScoreTagResult(text: 'starting baseline', tone: GenzTone.lime)
        : dailyScoreComparison != null
        ? _dailyScoreTag(dailyScoreComparison)
        : fallbackTagResult;
    final insightsNotifier = context.watch<InsightsNotifier>();
    final noticingItems = _resolveNoticingItems(patterns, foodPattern: insightsNotifier.foodPatternSummary, hasRecentSymptoms: insightsNotifier.recentSymptoms > 0);
    final swapState = insightsNotifier.betterFoodSwapsListenable;

    return SliverPadding(
      padding: EdgeInsets.fromLTRB(16.w, 6.w, 16.w, 28.w),
      sliver: SliverList(
        delegate: SliverChildListDelegate([
          _GenzStaggeredEntrance(
            index: 1,
            child: _InsightsScoreCard(
              score: score,
              hasScore: hasScore,
              tagResult: tagResult,
              dailyScoreComparison: dailyScoreComparison,
              weeklyScores: chartValues,
              onWhyTap: showPreviousScore
                  ? () => _showPreviousScoreDetails(context, score: score, recap: recapIsPreviousWeek ? recap : null, scoreRecord: scoreRecord)
                  : () => context.push(AppRoutes.scoreBreakdown, extra: data),
            ),
          ),
          if (profile?.cycleSyncEnabled == true) ...[
            Gap.h16,
            _GenzStaggeredEntrance(
              index: 2,
              child: CycleSyncSummaryCard(
                phase: profile?.cyclePhase,
                onTap: () => context.push(AppRoutes.cycleSyncDetails, extra: profile?.cyclePhase),
              ),
            ),
          ],
          if (noticingItems.isNotEmpty) ...[
            Gap.h16,
            _GenzStaggeredEntrance(index: 3, child: _NoticingSection(items: noticingItems)),
          ] else if (insightsNotifier.isLoading) ...[
            Gap.h16,
            const _GenzStaggeredEntrance(index: 3, child: _NoticingSectionSkeleton()),
          ] else ...[
            Gap.h16,
            const _GenzStaggeredEntrance(index: 3, child: _KeepLoggingInsightsCard()),
          ],
          Gap.h16,
          _GenzStaggeredEntrance(
            index: 4,
            child: _BetterSwapsFeedSection(data: data, swapState: swapState),
          ),
        ]),
      ),
    );
  }
}

class _KeepLoggingInsightsCard extends StatelessWidget {
  const _KeepLoggingInsightsCard();

  @override
  Widget build(BuildContext context) {
    final colors = context.appColorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: double.infinity,
      constraints: BoxConstraints(minHeight: 154.w),
      padding: EdgeInsets.symmetric(horizontal: 18.w, vertical: 18.w),
      decoration: BoxDecoration(
        color: isDark ? colors.elevatedSurface : const Color(0xFFF0F9F4),
        borderRadius: BorderRadius.circular(24.w),
        border: Border.all(color: isDark ? colors.border : Colors.white, width: 1.5.w),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'YOUR INSIGHTS ARE GROWING',
                  style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold).copyWith(color: isDark ? const Color(0xFF8FE0A0) : const Color(0xFF27894A), letterSpacing: 0.7),
                ),
                Gap.h6,
                Text(
                  'Keep logging to unlock insights',
                  style: AppTextStyles.resolve(AppTextRole.body, weight: AppTextWeight.bold).copyWith(color: colors.textPrimary, fontSize: 17.w, height: 1.2),
                ),
                Gap.h6,
                Text(
                  'More meal and symptom logs help us spot your personal patterns over time.',
                  style: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.medium).copyWith(color: colors.textSecondary, fontSize: 13.w, height: 1.4),
                ),
              ],
            ),
          ),
          Gap.w8,
          ExcludeSemantics(
            child: Image.asset(AppAssets.patternBloating, width: 68.w, height: 92.w, fit: BoxFit.contain),
          ),
        ],
      ),
    );
  }
}

/// Motion Helper: Smooth staggered entrance fade & upward slide
class _GenzStaggeredEntrance extends StatefulWidget {
  const _GenzStaggeredEntrance({required this.index, required this.child});

  final int index;
  final Widget child;
  static const int delayMs = 80;

  @override
  State<_GenzStaggeredEntrance> createState() => _GenzStaggeredEntranceState();
}

class _GenzStaggeredEntranceState extends State<_GenzStaggeredEntrance> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeAnimation;
  late final Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 600));

    _fadeAnimation = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);

    _slideAnimation = Tween<Offset>(begin: const Offset(0.0, 0.08), end: Offset.zero).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));

    Future.delayed(Duration(milliseconds: widget.index * _GenzStaggeredEntrance.delayMs), () {
      if (mounted) {
        _controller.forward();
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _fadeAnimation,
    child: SlideTransition(position: _slideAnimation, child: widget.child),
  );
}

/// Motion Helper: Micro press scale effect for interactive cards
class _GenzPressScale extends StatefulWidget {
  const _GenzPressScale({required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  State<_GenzPressScale> createState() => _GenzPressScaleState();
}

class _GenzPressScaleState extends State<_GenzPressScale> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTapDown: widget.onTap != null ? (_) => setState(() => _isPressed = true) : null,
    onTapUp: widget.onTap != null ? (_) => setState(() => _isPressed = false) : null,
    onTapCancel: widget.onTap != null ? () => setState(() => _isPressed = false) : null,
    onTap: widget.onTap,
    child: AnimatedScale(scale: _isPressed ? 0.98 : 1.0, duration: const Duration(milliseconds: 120), curve: Curves.easeOutCubic, child: widget.child),
  );
}

class _InsightsScoreCard extends StatelessWidget {
  const _InsightsScoreCard({required this.score, required this.hasScore, required this.tagResult, required this.dailyScoreComparison, required this.weeklyScores, required this.onWhyTap});

  final int score;
  final bool hasScore;
  final GutScoreTagResult tagResult;
  final _RecentScoreComparison? dailyScoreComparison;
  final List<double> weeklyScores;
  final VoidCallback onWhyTap;

  @override
  Widget build(BuildContext context) {
    final progressCopy = _scoreProgressCopy(score, hasScore: hasScore, tagResult: tagResult);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(15.w),
      decoration: BoxDecoration(
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF1747E8), Color(0xFF2866F2)]),
        borderRadius: BorderRadius.circular(28.w),
        boxShadow: [BoxShadow(color: const Color(0xFF1648D8).withValues(alpha: 0.16), blurRadius: 18.w, offset: Offset(0, 8.w))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'GUTGOOD SCORE',
                style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold, letterSpacing: 1.2).copyWith(color: Colors.white.withValues(alpha: 0.86)),
              ),

              // if (dailyScoreComparison != null) ...[const Spacer(), _RecentScoreComparisonPill(comparison: dailyScoreComparison!)],
            ],
          ),
          Gap.h10,
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 10,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(hasScore ? '$score' : '—', style: AppTextStyles.genzMetricScoreSecondary.copyWith(fontSize: 84, color: Colors.white)),
                            Padding(
                              padding: EdgeInsetsDirectional.only(start: 3.w, bottom: 9.w),
                              child: Text('/100', style: AppTextStyles.genzMetricDenominator.copyWith(fontSize: 22, color: Colors.white.withValues(alpha: 0.78))),
                            ),
                          ],
                        ),
                      ),
                      if (hasScore) ...[Gap.h6, _ScoreCategoryPill(score: score)],
                    ],
                  ),
                ),
                Container(
                  width: 1.w,
                  margin: EdgeInsets.symmetric(horizontal: 16.w, vertical: 5.w),
                  color: Colors.white.withValues(alpha: 0.42),
                ),
                Expanded(
                  flex: 11,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        progressCopy.$1,
                        style: AppTextStyles.resolve(AppTextRole.bodyEmphasis, weight: AppTextWeight.bold, height: 1.12).copyWith(color: Colors.white, fontSize: 16.w),
                      ),
                      Gap.h8,
                      Text(
                        progressCopy.$2,
                        style: AppTextStyles.resolve(AppTextRole.body, weight: AppTextWeight.medium, height: 1.3).copyWith(color: Colors.white.withValues(alpha: 0.9), fontSize: 12.w),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Gap.h10,
          _ScoreComparisonBanner(text: tagResult.text, tone: tagResult.tone),
          Gap.h10,
          Row(
            children: [
              Expanded(
                flex: 5,
                child: _ScoreActionButton(label: 'Why this score?', icon: AppIcons.arrowUpRight, background: const Color(0xFFC9FF3B), foreground: const Color(0xFF0B0B12), onTap: onWhyTap),
              ),
              Gap.w10,
              Expanded(
                flex: 4,
                child: _ScoreActionButton(
                  label: 'Share',
                  icon: AppIcons.upload,
                  background: Colors.white.withValues(alpha: 0.16),
                  foreground: Colors.white,
                  onTap: () => shareGutGoodScoreImage(context, score: score, hasScore: hasScore, tagResult: tagResult, weeklyScores: weeklyScores),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RecentScoreComparison {
  const _RecentScoreComparison({required this.yesterdayScore, required this.todayScore, required this.hasYesterdayScore, required this.hasTodayScore});

  final int yesterdayScore;
  final int? todayScore;
  final bool hasYesterdayScore;
  final bool hasTodayScore;

  int? get difference => hasYesterdayScore && hasTodayScore ? todayScore! - yesterdayScore : null;
}

bool _hasScoredDayBeforeToday(GutScoreRecord? record) {
  if (record == null || !record.hasAllTimeScore) return false;

  final periodStart = record.hasContinuityData && record.continuityPeriodFrom != null
      ? record.continuityPeriodFrom!.toLocal()
      : record.dailyScores.isNotEmpty
      ? record.periodFrom.toLocal()
      : null;

  if (periodStart == null) {
    return record.allTimeScoredDayCount != null && record.allTimeScoredDayCount! > 1;
  }

  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final start = DateTime(periodStart.year, periodStart.month, periodStart.day);
  final todayIndex = today.difference(start).inDays;
  final scores = record.hasContinuityData ? record.continuityDailyScores : record.dailyScores;
  final scoredIndices = record.hasContinuityData ? record.continuityScoredIndices : record.scoredIndices;
  final hasTodayScore = todayIndex >= 0 && todayIndex < scores.length && scoredIndices.contains(todayIndex);

  if (record.allTimeScoredDayCount != null) {
    return record.allTimeScoredDayCount! > (hasTodayScore ? 1 : 0);
  }
  return scoredIndices.any((index) => index < todayIndex);
}

_RecentScoreComparison? _resolveYesterdayAndTodayComparison(GutScoreRecord? record) {
  if (record == null || !record.hasAllTimeScore) return null;

  final List<int> scores;
  final List<int> scoredIndices;
  final DateTime periodStart;
  if (record.hasContinuityData && record.continuityPeriodFrom != null) {
    scores = record.continuityDailyScores;
    scoredIndices = record.continuityScoredIndices;
    periodStart = record.continuityPeriodFrom!.toLocal();
  } else if (record.dailyScores.isNotEmpty) {
    scores = record.dailyScores;
    scoredIndices = record.scoredIndices;
    periodStart = record.periodFrom.toLocal();
  } else {
    return null;
  }

  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final start = DateTime(periodStart.year, periodStart.month, periodStart.day);
  final todayIndex = today.difference(start).inDays;
  final yesterdayIndex = todayIndex - 1;
  if (yesterdayIndex < 0 || todayIndex >= scores.length) {
    return null;
  }

  final hasYesterdayScore = scoredIndices.contains(yesterdayIndex);
  final hasTodayScore = scoredIndices.contains(todayIndex);
  return _RecentScoreComparison(
    yesterdayScore: hasYesterdayScore ? scores[yesterdayIndex] : 0,
    todayScore: hasTodayScore ? scores[todayIndex] : null,
    hasYesterdayScore: hasYesterdayScore,
    hasTodayScore: hasTodayScore,
  );
}

GutScoreTagResult _dailyScoreTag(_RecentScoreComparison comparison) {
  if (!comparison.hasYesterdayScore) {
    return const GutScoreTagResult(text: 'Log daily to compare', tone: GenzTone.blue);
  }
  if (!comparison.hasTodayScore) {
    return const GutScoreTagResult(text: 'no score today', tone: GenzTone.blue);
  }

  final difference = comparison.difference!;
  return GutScoreTagResult(
    text: '${difference > 0 ? '+' : ''}$difference vs yesterday',
    tone: difference > 0
        ? GenzTone.lime
        : difference < 0
        ? GenzTone.pink
        : GenzTone.blue,
  );
}

class _ScoreCategoryPill extends StatelessWidget {
  const _ScoreCategoryPill({required this.score});

  final int score;

  @override
  Widget build(BuildContext context) {
    final category = _scoreCategoryFor(score);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 11.w, vertical: 5.w),
      decoration: BoxDecoration(color: category.$2, borderRadius: BorderRadius.circular(100.w)),
      child: Text(
        category.$1,
        textAlign: TextAlign.center,
        style: AppTextStyles.genzSticker.copyWith(color: const Color(0xFF0B0B12)),
      ),
    );
  }
}

class _ScoreActionButton extends StatelessWidget {
  const _ScoreActionButton({required this.label, required this.icon, required this.background, required this.foreground, required this.onTap});

  final String label;
  final IconData icon;
  final Color background;
  final Color foreground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _GenzPressScale(
    onTap: onTap,
    child: Container(
      height: 52.w,
      padding: EdgeInsets.symmetric(horizontal: 9.w),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(100.w)),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 16.w, color: foreground),
          Gap.w5,
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.genzButtonLabelSmall.copyWith(color: foreground, fontSize: 15.w),
            ),
          ),
        ],
      ),
    ),
  );
}

class _ScoreComparisonBanner extends StatelessWidget {
  const _ScoreComparisonBanner({required this.text, required this.tone});

  final String text;
  final GenzTone tone;

  IconData? get _changeIcon {
    final match = RegExp(r'^\s*([+-]?\d+)\s+vs\b', caseSensitive: false).firstMatch(text);
    final change = int.tryParse(match?.group(1) ?? '');
    if (change == null || change == 0) return null;
    return change > 0 ? AppIcons.trendingUp : AppIcons.trendingDown;
  }

  @override
  Widget build(BuildContext context) {
    final background = switch (tone) {
      GenzTone.lime => const Color(0xFFC9FF3B),
      GenzTone.pink => const Color(0xFFFF5E8C),
      GenzTone.ink => const Color(0xFF0B0B12),
      GenzTone.blue => Colors.white.withValues(alpha: 0.92),
      GenzTone.lilac => Colors.white.withValues(alpha: 0.92),
    };
    final foreground = tone == GenzTone.pink || tone == GenzTone.ink ? Colors.white : const Color(0xFF0B0B12);

    return Container(
      width: double.infinity,
      // constraints: BoxConstraints(minHeight: 40.w),
      alignment: Alignment.center,
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.w),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(100.w),
        // boxShadow: [BoxShadow(color: const Color(0xFF0B0B12).withValues(alpha: 0.8), offset: Offset(0, 3.w))],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (_changeIcon case final icon?) ...[Icon(icon, size: 17.w, color: foreground), Gap.w6],
          Flexible(
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: AppTextStyles.genzButtonLabelSmall.copyWith(color: foreground, fontSize: 15.w, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

(String, Color) _scoreCategoryFor(int score) {
  final value = score.clamp(0, 100).toInt();
  if (value >= 90) return ('Excellent', const Color(0xFFC9FF3B));
  if (value >= 80) return ('Good', const Color(0xFFB9F0A7));
  if (value >= 60) return ('Fair', const Color(0xFFFFD36E));
  if (value >= 40) return ('Needs Improvement', const Color(0xFFFFB987));
  return ('Low', const Color(0xFFFF91A5));
}

(String, String) _scoreProgressCopy(int score, {required bool hasScore, required GutScoreTagResult tagResult}) {
  if (!hasScore) {
    return ('Your score starts here.', 'Log meals to build your ongoing average.');
  }

  if (tagResult.text.trim().toLowerCase() == 'starting baseline') {
    return ('Your starting point.', 'Keep logging to track your progress over time.');
  }

  final category = _scoreCategoryFor(score).$1;
  return switch (category) {
    'Excellent' => ('Excellent progress.', 'Your recent food choices are scoring very well.'),
    'Good' => ("You're doing well.", 'Your recent food choices are scoring well.'),
    'Fair' => ("You're making progress.", 'Your recent food choices have room to improve.'),
    'Needs Improvement' => ('Small steps count.', 'A few balanced choices can help raise your score.'),
    _ => ('A fresh start.', 'Keep logging to build your score over time.'),
  };
}

DateTime _scoreWeekStart(DateTime date) {
  final local = date.toLocal();
  return DateTime(local.year, local.month, local.day - local.weekday % 7);
}

bool _isPreviousCalendarWeek(DateTime previousWeekStart, DateTime currentWeekStart) {
  final previousUtc = DateTime.utc(previousWeekStart.year, previousWeekStart.month, previousWeekStart.day);
  final currentUtc = DateTime.utc(currentWeekStart.year, currentWeekStart.month, currentWeekStart.day);
  return currentUtc.difference(previousUtc).inDays == 7;
}

Future<void> _showPreviousScoreDetails(BuildContext context, {required int score, WeeklyRecap? recap, GutScoreRecord? scoreRecord}) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (sheetContext) {
    final colors = sheetContext.appColorScheme;
    final scoredDays = recap?.scoredDayCount ?? scoreRecord?.scoredDayCount ?? 0;
    final periodLabel = recap?.dateRange;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20.w, 8.h, 20.w, 24.h),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Your previous GutGood Score',
              style: AppTextStyles.resolve(AppTextRole.titleMedium, weight: AppTextWeight.bold).copyWith(color: colors.textPrimary),
            ),
            Gap.h8,
            Text(
              '$score/100',
              style: AppTextStyles.resolve(AppTextRole.metricLarge, weight: AppTextWeight.heavy).copyWith(color: colors.textPrimary),
            ),
            if (periodLabel != null || scoredDays > 0) ...[
              Gap.h4,
              Text(
                [?periodLabel, if (scoredDays > 0) '$scoredDays of 7 days scored'].join(' · '),
                style: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.semibold).copyWith(color: colors.textMuted),
              ),
            ],
            Gap.h16,
            Text(
              'The weekly score averages days with confirmed food scans that have a score. Days without a scored scan are left out.',
              style: AppTextStyles.resolve(AppTextRole.body, weight: AppTextWeight.semibold, height: 1.45).copyWith(color: colors.textPrimary),
            ),
            Gap.h8,
            Text(
              'This week’s score will build as you log meals with scored food scans.',
              style: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.semibold, height: 1.4).copyWith(color: colors.textMuted),
            ),
          ],
        ),
      ),
    );
  },
);

class _NoticingItem {
  const _NoticingItem({required this.title, required this.description, required this.summary, required this.background, required this.accent, required this.iconAsset, this.pattern});

  final String title;
  final String description;
  final InsightSummary summary;
  final Color background;
  final Color accent;
  final String iconAsset;
  final BodyPattern? pattern;
}

List<_NoticingItem> _resolveNoticingItems(List<BodyPattern> patterns, {FoodPatternSummary? foodPattern, bool hasRecentSymptoms = false}) {
  final items = <_NoticingItem>[];
  final seen = <String>{};

  void add({required String title, required String description, required InsightSummary summary, required String kind, BodyPattern? pattern}) {
    final cleanTitle = title.trim();
    if (!_hasDynamicValue(cleanTitle) || !_hasDynamicValue(description)) return;
    final key = kind.toLowerCase();
    if (!seen.add(key)) return;
    final visual = insightPatternVisual(kind);
    items.add(_NoticingItem(title: cleanTitle, description: description.trim(), summary: summary, background: visual.background, accent: visual.accent, iconAsset: visual.iconAsset, pattern: pattern));
  }

  if (foodPattern?.isReady == true) {
    final description = hasRecentSymptoms ? 'Early food observations from all your confirmed food logs.' : 'Early food observations from all your confirmed food logs (no recent symptoms reported).';
    final foods = foodPattern!.meals.expand((meal) => meal.foods).toSet().take(5).toList(growable: false);
    add(
      title: 'Your Food Patterns',
      description: description,
      kind: FoodPatternSummary.domain,
      summary: InsightSummary(
        title: 'Your Food Patterns',
        description: description,
        observation: 'Nutrition patterns in confirmed food logs',
        type: FoodPatternSummary.domain,
        domain: FoodPatternSummary.domain,
        involvedFoods: foods,
        frequency: foodPattern.mealCount,
      ),
    );
  }

  for (final pattern in patterns) {
    final title = insightPatternCategoryTitle(pattern.type) ?? insightPatternTitle(type: pattern.type, reaction: pattern.reaction);
    if (!_hasDynamicValue(pattern.reaction) && !_hasDynamicValue(pattern.trigger) && pattern.involvedFoods.where(_hasDynamicValue).isEmpty && !_hasDynamicValue(pattern.description)) {
      continue;
    }
    final trigger = pattern.trigger.trim();
    final description = _simplePatternDescription(pattern);
    final foods = pattern.involvedFoods.where(_hasDynamicValue).toList();
    if (foods.isEmpty && _hasDynamicValue(trigger)) foods.add(trigger);

    add(
      title: title,
      description: description,
      kind: pattern.type,
      pattern: pattern,
      summary: InsightSummary(
        id: pattern.id,
        title: title,
        description: _insightText(pattern.description, fallback: description),
        observation: _hasDynamicValue(pattern.reaction) ? pattern.reaction : description,
        type: pattern.type,
        domain: pattern.type,
        involvedFoods: foods,
        strength: pattern.confidence,
        nextSteps: [if (_hasDynamicValue(pattern.recommendation ?? '')) pattern.recommendation!],
        frequency: pattern.frequency > 0 ? pattern.frequency : null,
        evidenceRatio: pattern.evidenceRatio,
        positiveCount: pattern.positiveCount,
        negativeCount: pattern.negativeCount,
      ),
    );
  }

  return items;
}

String _simplePatternDescription(BodyPattern pattern) {
  final providedDescription = pattern.description.trim();
  if (_hasDynamicValue(providedDescription)) return providedDescription;

  final trigger = pattern.trigger.trim();
  final foods = pattern.involvedFoods.where(_hasDynamicValue).toList();
  final foodLabel = foods.isNotEmpty ? foods.join(' and ') : trigger;
  final frequency = pattern.frequency;
  final category = insightPatternCategoryTitle(pattern.type)?.toLowerCase() ?? 'response';
  final response = pattern.reaction.trim().isNotEmpty
      ? pattern.reaction.trim().toLowerCase()
      : switch (category) {
          'energy' => 'an energy dip',
          'digestion' => 'digestive changes',
          'fullness' => 'feeling overly full',
          'sleep' => 'sleep changes',
          _ => category,
        };

  if (frequency > 0) {
    final countLabel = frequency == 1 ? '1 recent meal' : '$frequency recent meals';
    final foodContext = foodLabel.isEmpty ? '' : ' containing $foodLabel';
    return 'You reported $response after $countLabel$foodContext.';
  }
  if (foodLabel.isNotEmpty) return 'Logged after meals containing $foodLabel.';
  return 'Seen in your recent food logs.';
}

class _NoticingSection extends StatefulWidget {
  const _NoticingSection({required this.items});

  final List<_NoticingItem> items;

  @override
  State<_NoticingSection> createState() => _NoticingSectionState();
}

class _NoticingSectionState extends State<_NoticingSection> {
  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) return const SizedBox.shrink();

    final hasMore = widget.items.length > 6;
    final visibleItems = _isExpanded ? widget.items : widget.items.take(6).toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = visibleItems.length == 2 ? 2 : 3;
        final gap = 8.w;
        final cardWidth = (constraints.maxWidth - gap * (columns - 1)) / columns;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _InsightsSectionHeader(title: 'What we’re noticing', onTap: hasMore ? () => setState(() => _isExpanded = !_isExpanded) : null, actionLabel: _isExpanded ? 'Show less' : 'See all'),
            Gap.h12,
            if (visibleItems.length == 1)
              SizedBox(
                width: constraints.maxWidth,
                child: _NoticingCard(item: visibleItems.single, fullWidth: true),
              )
            else
              AnimatedSize(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeInOut,
                child: Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final item in visibleItems)
                      SizedBox(
                        width: cardWidth,
                        child: _NoticingCard(item: item),
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _NoticingCard extends StatelessWidget {
  const _NoticingCard({required this.item, this.fullWidth = false});

  final _NoticingItem item;
  final bool fullWidth;

  @override
  Widget build(BuildContext context) {
    void onTap() => _openNoticingItem(context, item);
    final colors = context.appColorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? Color.alphaBlend(item.accent.withValues(alpha: 0.12), colors.elevatedSurface) : item.background;
    Widget buildChevron() => Container(
      width: 24.w,
      height: 24.w,
      decoration: BoxDecoration(color: isDark ? colors.cardBackground : Colors.white.withValues(alpha: 0.88), shape: BoxShape.circle),
      alignment: Alignment.center,
      child: Icon(AppIcons.chevronRight, size: 15.w, color: colors.textPrimary),
    );
    final content = fullWidth
        ? Row(
            children: [
              Image.asset(item.iconAsset, width: 68.w, height: 68.w, fit: BoxFit.contain),
              Gap.w12,
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.genzSubheading.copyWith(color: colors.textPrimary, fontSize: 16, height: 1.2),
                    ),
                    Gap.h4,
                    Text(
                      item.description,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.genzCardDescription.copyWith(color: colors.textSecondary, fontSize: 13, height: 1.4, fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
              Gap.w8,
              buildChevron(),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Align(
                alignment: Alignment.topCenter,
                child: Image.asset(item.iconAsset, width: 60.w, height: 60.w, fit: BoxFit.contain),
              ),
              Gap.h4,
              Text(
                item.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.genzSubheading.copyWith(color: colors.textPrimary, fontSize: 14, height: 1.15),
              ),
              Gap.h3,
              Expanded(
                child: Text(
                  item.description,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.genzCardDescription.copyWith(color: colors.textSecondary, fontSize: 12, height: 1.4, fontWeight: FontWeight.w500),
                ),
              ),
              Gap.h4,
              Align(alignment: AlignmentDirectional.bottomEnd, child: buildChevron()),
            ],
          );

    return Semantics(
      button: true,
      label: '${item.title}. ${item.description}',
      onTap: onTap,
      child: _GenzPressScale(
        onTap: onTap,
        child: Container(
          constraints: fullWidth ? BoxConstraints(minHeight: 100.w) : null,
          height: fullWidth ? null : 184.w,
          padding: EdgeInsets.all(fullWidth ? 14.w : 10.w),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(20.w),
            border: isDark ? Border.all(color: colors.border) : null,
          ),
          child: content,
        ),
      ),
    );
  }
}

class _InsightsSectionHeader extends StatelessWidget {
  const _InsightsSectionHeader({required this.title, this.onTap, this.actionLabel = 'See all'});

  final String title;
  final VoidCallback? onTap;
  final String actionLabel;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(title, style: AppTextStyles.genzSectionTitle.copyWith(color: context.appColorScheme.textPrimary, fontSize: 23)),
      ),
      if (onTap != null) _SeeAllButton(onTap: onTap!, label: actionLabel),
    ],
  );
}

class _SeeAllButton extends StatelessWidget {
  const _SeeAllButton({required this.onTap, this.label = 'See all'});

  final VoidCallback onTap;
  final String label;

  @override
  Widget build(BuildContext context) => Material(
    color: context.appColorScheme.lavender,
    borderRadius: BorderRadius.circular(100.w),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(100.w),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.w),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: AppTextStyles.resolve(
                AppTextRole.bodySmall,
                weight: AppTextWeight.bold,
              ).copyWith(color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF9BAEFF) : const Color(0xFF244FE4)),
            ),
            Gap.w4,
            Icon(
              label == 'Show less' ? AppIcons.chevronUp : AppIcons.chevronRight,
              size: 16.w,
              color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF9BAEFF) : const Color(0xFF244FE4),
            ),
          ],
        ),
      ),
    ),
  );
}

void _openNoticingItem(BuildContext context, _NoticingItem item) {
  context.push(
    AppRoutes.insightDetails,
    extra: NoticingDetailArgs(summary: item.summary, pattern: item.pattern),
  );
}

String _cleanFoodName(String raw) {
  if (raw.trim().isEmpty) return 'Food';
  var name = raw.split(',').first.trim();
  final withIdx = name.toLowerCase().indexOf(' with ');
  if (withIdx > 0) {
    name = name.substring(0, withIdx).trim();
  }
  return name.isEmpty ? raw.trim() : name;
}

class _FoodSwapPair {
  const _FoodSwapPair({required this.swap});

  final FoodSwap swap;
}

List<_FoodSwapPair> _resolveSwapPairs(AIInsight data, {required List<FoodSwap> recommendations}) {
  final combined = <FoodSwap>[...recommendations, ...data.foodSwaps];
  final pairs = <_FoodSwapPair>[];
  final seenPairKeys = <String>{};

  for (final swap in combined) {
    final alt = swap.alternatives.firstOrNull;
    if (!_hasDynamicValue(swap.source.name) || !_hasDynamicValue(alt?.name)) continue;
    final cleanSource = _cleanFoodName(swap.source.name).toLowerCase();
    final cleanTarget = _cleanFoodName(alt!.name).toLowerCase();

    if (cleanSource.isEmpty || cleanTarget.isEmpty) continue;
    final pairKey = '${cleanSource}_$cleanTarget';
    if (!seenPairKeys.add(pairKey)) continue;

    pairs.add(_FoodSwapPair(swap: swap));
  }
  return pairs;
}

class _BetterSwapsFeedSection extends StatelessWidget {
  const _BetterSwapsFeedSection({required this.data, required this.swapState});

  final AIInsight data;
  final ValueListenable<BetterFoodSwapsState> swapState;

  @override
  Widget build(BuildContext context) {
    final insightsNotifier = context.watch<InsightsNotifier>();
    return ValueListenableBuilder<BetterFoodSwapsState>(
      valueListenable: swapState,
      builder: (context, state, _) {
        final pairs = _resolveSwapPairs(data, recommendations: state.recommendations);
        final isSwapsLoading = state.isLoading || insightsNotifier.isLoadingBetterFoodSwaps || insightsNotifier.shouldGetBetterFoodSwaps;
        return _BetterSwapsSection(pairs: pairs, isLoading: isSwapsLoading, quotaExceeded: state.quotaExceeded);
      },
    );
  }
}

class _EmptySwapsCard extends StatelessWidget {
  const _EmptySwapsCard();

  @override
  Widget build(BuildContext context) {
    final colors = context.appColorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: double.infinity,
      constraints: BoxConstraints(minHeight: 140.w),
      padding: EdgeInsets.symmetric(horizontal: 18.w, vertical: 18.w),
      decoration: BoxDecoration(color: isDark ? colors.elevatedSurface : const Color(0xFFFFF9E6), borderRadius: BorderRadius.circular(24.w)),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'NO SWAPS NEEDED',
                  style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold).copyWith(color: isDark ? const Color(0xFFFFD36E) : const Color(0xFFD98200), letterSpacing: 0.7),
                ),
                Gap.h6,
                Text(
                  'Your meals are on track!',
                  style: AppTextStyles.resolve(AppTextRole.body, weight: AppTextWeight.bold).copyWith(color: colors.textPrimary, fontSize: 17.w, height: 1.2),
                ),
                Gap.h6,
                Text(
                  'Your recent logged meals already align with your gut goals and profile preferences.',
                  style: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.medium).copyWith(color: colors.textSecondary, fontSize: 13.w, height: 1.4),
                ),
              ],
            ),
          ),
          Gap.w8,
          ExcludeSemantics(
            child: Image.asset(AppAssets.betterSwaps, width: 88.w, height: 88.w, fit: BoxFit.contain),
          ),
        ],
      ),
    );
  }
}

class _BetterSwapsSection extends StatelessWidget {
  const _BetterSwapsSection({required this.pairs, required this.isLoading, required this.quotaExceeded});

  final List<_FoodSwapPair> pairs;
  final bool isLoading;
  final bool quotaExceeded;

  @override
  Widget build(BuildContext context) {
    if (pairs.isEmpty && !isLoading && !quotaExceeded) {
      return const _EmptySwapsCard();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _InsightsSectionHeader(title: AppStrings.betterFoodSwapsHeader, onTap: pairs.length > 1 ? () => _showAllSwaps(context, pairs) : null),
        Gap.h12,
        if (pairs.isNotEmpty)
          BetterFoodSwapCard(swap: pairs.first.swap)
        else if (isLoading)
          LayoutBuilder(
            builder: (context, constraints) {
              final tileWidth = (constraints.maxWidth - 48.w) / 2;
              final tileHeight = tileWidth / 1.55;
              return _InsightsShimmer(
                baseColor: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF292832) : const Color(0xFFE0D9FA),
                highlightColor: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF3A3945) : const Color(0xFFF8F6FF),
                child: Row(
                  children: [
                    Expanded(
                      child: _InsightsPlaceholder(height: tileHeight, radius: 17.w),
                    ),
                    SizedBox(
                      width: 48.w,
                      child: Center(
                        child: _InsightsPlaceholder(width: 34.w, height: 34.w, radius: 100.w),
                      ),
                    ),
                    Expanded(
                      child: _InsightsPlaceholder(height: tileHeight, radius: 17.w),
                    ),
                  ],
                ),
              );
            },
          ),
        if (quotaExceeded) ...[if (pairs.isNotEmpty) Gap.h12, const InsightAiQuotaNotice()],
      ],
    );
  }
}

void _showAllSwaps(BuildContext context, List<_FoodSwapPair> pairs) {
  if (pairs.isEmpty) return;
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.appColorScheme.cardBackground,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26.w))),
    builder: (sheetContext) => Padding(
      padding: EdgeInsets.fromLTRB(16.w, 16.w, 16.w, 20.w),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Semantics(
                label: 'Back to Insights',
                button: true,
                child: InkWell(
                  onTap: () => Navigator.of(sheetContext).pop(),
                  borderRadius: BorderRadius.circular(100.w),
                  child: Padding(
                    padding: EdgeInsets.all(8.w),
                    child: Icon(AppIcons.arrowLeft, size: 22.w, color: sheetContext.appColorScheme.textPrimary),
                  ),
                ),
              ),
              Gap.w8,
              Expanded(
                child: Text(AppStrings.betterFoodSwapsHeader, style: AppTextStyles.genzSectionTitle.copyWith(color: sheetContext.appColorScheme.textPrimary)),
              ),
            ],
          ),
          Gap.h14,
          SizedBox(
            height: MediaQuery.sizeOf(sheetContext).height * 0.68,
            child: ListView.separated(
              itemCount: pairs.length,
              separatorBuilder: (_, _) => Gap.h12,
              itemBuilder: (_, index) => BetterFoodSwapCard(swap: pairs[index].swap),
            ),
          ),
        ],
      ),
    ),
  );
}

bool _hasDynamicValue(String? value) {
  final normalized = value?.trim().toLowerCase();
  return normalized != null && normalized.isNotEmpty && !const {'string', 'null', 'undefined', 'nan', 'infinity', 'n/a', 'not available', '—'}.contains(normalized);
}

String _insightText(String? value, {required String fallback}) => _hasDynamicValue(value) ? value!.trim() : fallback;
