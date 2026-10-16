import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/router/app_routes.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/utils/image_utils.dart';
import 'package:gutgood/core/utils/insight_values.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/features/insights/domain/utils/negative_food_evidence.dart';
import 'package:gutgood/features/insights/presentation/widgets/gut_score_card.dart';
import 'package:gutgood/features/insights/presentation/widgets/score_data_resolver.dart';

/// The Insights page focuses on score, personal observations, and food swaps.
class InsightsHomeFeed extends StatelessWidget {
  const InsightsHomeFeed({
    super.key,
    required this.data,
    required this.patterns,
    required this.series,
    this.isLoading = false,
    this.swapRecommendations = const [],
    this.isLoadingSwaps = false,
  });

  final AIInsight data;
  final List<BodyPattern> patterns;
  final List<double> series;
  final bool isLoading;
  final List<FoodSwap> swapRecommendations;
  final bool isLoadingSwaps;

  @override
  Widget build(BuildContext context) {
    final scoreRecord = ScoreDataResolver.resolveRecord(context);
    final score = ScoreDataResolver.resolveScore(context, data);
    final hasScore = ScoreDataResolver.hasScore(context, data);
    final hasScoreRecordTrend = scoreRecord?.dailyScores.isNotEmpty == true;
    final scoredDayCount = hasScoreRecordTrend ? scoreRecord!.scoredDayCount : series.where((value) => value > 0).length;
    final observation = _resolveObservation(data, patterns);
    final swapPairs = _resolveSwapPairs(
      data,
      patterns,
      recommendations: swapRecommendations,
    );

    return SliverPadding(
      padding: EdgeInsets.fromLTRB(16.w, 8.w, 16.w, 28.w),
      sliver: SliverList(
        delegate: SliverChildListDelegate([
          _GutGoodScoreCard(
            score: score,
            hasScore: hasScore,
            scoredDayCount: scoredDayCount,
            scoreRecord: scoreRecord,
            series: series,
            onWhyTap: () => context.push(AppRoutes.scoreBreakdown, extra: data),
          ),
          Gap.h12,
          _NoticingCard(
            observation: observation,
            isLoading: isLoading,
            onTap: observation.isPersonalized ? () => _openObservationDetails(context, observation) : null,
          ),
          Gap.h12,
          _BetterSwapsSection(
            pairs: swapPairs,
            isLoading: isLoading || isLoadingSwaps,
          ),
        ]),
      ),
    );
  }
}

class _GutGoodScoreCard extends StatelessWidget {
  const _GutGoodScoreCard({required this.score, required this.hasScore, required this.scoredDayCount, required this.scoreRecord, required this.series, required this.onWhyTap});

  final int score;
  final bool hasScore;
  final int scoredDayCount;
  final GutScoreRecord? scoreRecord;
  final List<double> series;
  final VoidCallback onWhyTap;

  @override
  Widget build(BuildContext context) {
    final chartValues = scoreRecord?.dailyScores.isNotEmpty == true ? scoreRecord!.dailyScores.map((value) => value.toDouble()).toList() : series;
    final chartIndices = scoreRecord?.dailyScores.isNotEmpty == true ? scoreRecord?.scoredDayIndices : null;
    final headline = !hasScore
        ? 'Your score is taking shape.'
        : scoredDayCount <= 1
        ? 'You’re building your baseline.'
        : 'Based on recent food logs.';

    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F8F1),
        borderRadius: BorderRadius.circular(24.w),
        border: Border.all(color: const Color(0xFFE2F0E4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        'YOUR GUTGOOD SCORE',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.resolve(AppTextRole.label, weight: AppTextWeight.semibold, height: 1.25, letterSpacing: 0.65).copyWith(color: const Color(0xFF69756D)),
                      ),
                    ),
                    Gap.w6,
                    Tooltip(
                      message: 'Your score reflects your recent food logs.',
                      child: Icon(Icons.info_outline_rounded, size: 16.w, color: const Color(0xFF7A847D)),
                    ),
                  ],
                ),
                Gap.h4,
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: hasScore ? '$score' : '—',
                          style: AppTextStyles.resolve(AppTextRole.metricXXL, weight: AppTextWeight.semibold, height: 1.05).copyWith(color: const Color(0xFF111713)),
                        ),
                        TextSpan(
                          text: ' /100',
                          style: AppTextStyles.resolve(AppTextRole.titleMedium, weight: AppTextWeight.regular).copyWith(color: const Color(0xFF7A847D)),
                        ),
                      ],
                    ),
                    maxLines: 1,
                  ),
                ),
                Gap.h4,
                Text(
                  headline,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.resolve(AppTextRole.label, weight: AppTextWeight.semibold, height: 1.2).copyWith(color: const Color(0xFF18221A)),
                ),
                Gap.h4,
                Text(
                  hasScore ? 'Keep logging to see how your food choices add up over time.' : 'Log food scans and meals to start building your baseline.',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.regular, height: 1.4).copyWith(color: const Color(0xFF5D6B60)),
                ),
                Gap.h8,
                SizedBox(
                  width: 180.w,
                  height: 40.w,
                  child: FilledButton(
                    onPressed: onWhyTap,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF111713),
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.symmetric(horizontal: 12.w),
                      textStyle: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.semibold),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(100.w)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('Why this score?'),
                        Gap.w8,
                        Icon(Icons.arrow_forward_rounded, size: 17.w),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Gap.w10,
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _ScoreRing(score: score, hasScore: hasScore, size: 112.w),
              Gap.h18,
              CompactSeriesBars(values: chartValues, scoredDayIndices: chartIndices, color: const Color(0xFF209F54), width: 112, height: 42),
            ],
          ),
        ],
      ),
    );
  }
}

class _ScoreRing extends StatelessWidget {
  const _ScoreRing({required this.score, required this.hasScore, required this.size});

  final int score;
  final bool hasScore;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: hasScore ? 'GutGood score $score out of 100' : 'GutGood score is being prepared',
    child: SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox.expand(
            child: CircularProgressIndicator(
              value: hasScore ? (score / 100).clamp(0.0, 1.0).toDouble() : 0.0,
              strokeWidth: 8.w,
              strokeCap: StrokeCap.round,
              backgroundColor: const Color(0xFFD7E5D9),
              valueColor: const AlwaysStoppedAnimation(Color(0xFF1EA34A)),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                hasScore ? '$score' : '—',
                style: AppTextStyles.resolve(AppTextRole.metricMedium, weight: AppTextWeight.semibold, height: 1.05).copyWith(color: const Color(0xFF111713)),
              ),
              Text(
                '/100',
                style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.medium).copyWith(color: const Color(0xFF66716A)),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _Observation {
  const _Observation({
    required this.tag,
    required this.title,
    required this.description,
    required this.foodName,
    required this.imageUrl,
    required this.isPersonalized,
    this.insightSummary,
    this.pattern,
    this.highlight,
    this.highlightIsTrigger = false,
  });

  final String tag;
  final String title;
  final String description;
  final String? foodName;
  final String? imageUrl;
  final bool isPersonalized;
  final InsightSummary? insightSummary;
  final BodyPattern? pattern;
  final TopHighlight? highlight;
  final bool highlightIsTrigger;
}

_Observation _resolveObservation(AIInsight data, List<BodyPattern> patterns) {
  final summary = data.topInsight;
  if (summary != null && (_hasDynamicValue(summary.title) || _hasDynamicValue(summary.description) || _hasDynamicValue(summary.observation))) {
    final triggerFood = data.validTopTrigger?.food.trim();
    final healingFood = data.topHealing?.food.trim();
    final foodName =
        summary.involvedFoods.where(_hasDynamicValue).firstOrNull ??
        (_hasDynamicValue(triggerFood) ? triggerFood : null) ??
        (_hasDynamicValue(healingFood) ? healingFood : null);
    final imageUrl = _imageForFood(data, foodName);
    return _Observation(
      tag: _observationTag(summary.frequency),
      title: _insightText(summary.title, fallback: 'Your food and symptom snapshot'),
      description: _insightText(summary.description, fallback: _insightText(summary.observation, fallback: 'More meal and symptom logs will help this observation become clearer.')),
      foodName: foodName,
      imageUrl: imageUrl,
      isPersonalized: true,
      insightSummary: summary,
    );
  }

  final pattern = patterns
      .where((item) => _hasDynamicValue(item.trigger) || item.involvedFoods.any(_hasDynamicValue))
      .firstOrNull;
  if (pattern != null) {
    final foodName = pattern.involvedFoods.where(_hasDynamicValue).firstOrNull ?? (_hasDynamicValue(pattern.trigger) ? pattern.trigger : null);
    return _Observation(
      tag: _observationTag(pattern.frequency),
      title: _hasDynamicValue(pattern.trigger) ? pattern.trigger : 'A pattern in your logs',
      description: _insightText(pattern.description, fallback: 'More logs will help this observation become clearer.'),
      foodName: foodName,
      imageUrl: _imageForFood(data, foodName),
      isPersonalized: true,
      pattern: pattern,
    );
  }

  final highlight = [data.validTopTrigger, data.topTrigger, data.topHealing]
      .whereType<TopHighlight>()
      .where((item) => _hasDynamicValue(item.food))
      .firstOrNull;
  if (highlight != null) {
    return _Observation(
      tag: _observationTag(InsightValues.integer(highlight.frequency)),
      title: highlight.food,
      description: _insightText(highlight.effects, fallback: 'Keep logging to see how this food fits into your personal patterns.'),
      foodName: highlight.food,
      imageUrl: highlight.userImageUrl ?? highlight.imageUrl,
      isPersonalized: true,
      highlight: highlight,
      highlightIsTrigger: highlight == data.validTopTrigger || highlight == data.topTrigger,
    );
  }

  return const _Observation(
    tag: 'Getting started',
    title: 'Your first trends are taking shape',
    description: 'As you log meals and symptoms, your personal observations will appear here.',
    foodName: null,
    imageUrl: null,
    isPersonalized: false,
  );
}

String _observationTag(int? frequency) {
  if (frequency == null || frequency < 1) return 'Insight';
  return frequency == 1 ? 'Early trend' : 'Trend noticed';
}

bool _hasDynamicValue(String? value) {
  final normalized = value?.trim().toLowerCase();
  return normalized != null &&
      normalized.isNotEmpty &&
      !const {'string', 'null', 'undefined', 'nan', 'infinity', 'n/a', 'not available', '—'}.contains(normalized);
}

String _insightText(String? value, {required String fallback}) => _hasDynamicValue(value) ? value!.trim() : fallback;

void _openObservationDetails(BuildContext context, _Observation observation) {
  final summary = observation.insightSummary ?? _summaryFromObservation(observation);
  context.push(AppRoutes.insightDetails, extra: summary);
}

InsightSummary _summaryFromObservation(_Observation observation) {
  final pattern = observation.pattern;
  if (pattern != null) {
    final trigger = pattern.trigger.trim();
    final reaction = pattern.reaction.trim();
    return InsightSummary(
      title: reaction.isNotEmpty && trigger.isNotEmpty ? '$reaction after $trigger' : (trigger.isNotEmpty ? trigger : 'Your food and symptom snapshot'),
      description: observation.description,
      observation: reaction.isNotEmpty ? reaction : observation.description,
      type: pattern.type,
      domain: pattern.type,
      involvedFoods: pattern.involvedFoods.isNotEmpty ? pattern.involvedFoods : (trigger.isNotEmpty ? [trigger] : const []),
      strength: pattern.confidence,
      frequency: pattern.frequency > 0 ? pattern.frequency : null,
      evidenceRatio: pattern.evidenceRatio,
      positiveCount: pattern.positiveCount,
      negativeCount: pattern.negativeCount,
    );
  }

  final highlight = observation.highlight;
  if (highlight != null) {
    final food = highlight.food.trim();
    return InsightSummary(
      title: food.isNotEmpty ? food : 'Your food and symptom snapshot',
      description: observation.description,
      observation: highlight.symptom,
      type: observation.highlightIsTrigger ? 'trigger' : 'supportive food',
      involvedFoods: food.isNotEmpty ? [food] : const [],
      frequency: InsightValues.integer(highlight.frequency),
    );
  }

  return InsightSummary(
    title: observation.title,
    description: observation.description,
    type: 'observation',
    involvedFoods: observation.foodName == null ? const [] : [observation.foodName!],
  );
}

String? _imageForFood(AIInsight data, String? foodName) {
  if (!_hasDynamicValue(foodName)) return null;
  final key = foodName!.toLowerCase().trim();
  for (final food in data.healingFoods) {
    if (food.name.toLowerCase().contains(key) || key.contains(food.name.toLowerCase())) {
      return food.userImageUrl ?? food.imageUrl;
    }
  }
  for (final food in data.triggerFoods) {
    if (food.name.toLowerCase().contains(key) || key.contains(food.name.toLowerCase())) {
      return food.userImageUrl ?? food.imageUrl;
    }
  }
  for (final impact in data.foodImpacts) {
    if (impact.food.toLowerCase().contains(key) || key.contains(impact.food.toLowerCase())) {
      return impact.userImageUrl ?? impact.imageUrl;
    }
  }
  final highlight = [
    data.validTopTrigger,
    data.topTrigger,
    data.topHealing,
  ].whereType<TopHighlight>().where((item) => item.food.toLowerCase().contains(key) || key.contains(item.food.toLowerCase())).firstOrNull;
  return highlight?.userImageUrl ?? highlight?.imageUrl;
}

class _NoticingCard extends StatelessWidget {
  const _NoticingCard({required this.observation, required this.isLoading, this.onTap});

  final _Observation observation;
  final bool isLoading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final image = observation.foodName;
    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: const Color(0xFFF6F2FF),
        borderRadius: BorderRadius.circular(24.w),
        border: Border.all(color: const Color(0xFFEDE5FF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32.w,
                height: 32.w,
                decoration: BoxDecoration(color: const Color(0xFF8058D8), borderRadius: BorderRadius.circular(10.w)),
                child: Icon(Icons.auto_awesome_rounded, size: 17.w, color: Colors.white),
              ),
              Gap.w8,
              Expanded(
                child: Text(
                  'WHAT WE’RE NOTICING',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.semibold, letterSpacing: 0.35).copyWith(color: const Color(0xFF6C647B)),
                ),
              ),
              Gap.w8,
              Container(
                padding: EdgeInsets.symmetric(horizontal: 7.w, vertical: 4.w),
                decoration: BoxDecoration(color: const Color(0xFFFFF2D7), borderRadius: BorderRadius.circular(100.w)),
                child: Text(
                  observation.tag,
                  style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.semibold).copyWith(color: const Color(0xFF9A6A0A)),
                ),
              ),
            ],
          ),
          Gap.h10,
          LayoutBuilder(
            builder: (context, constraints) {
              final showImageBesideCopy = image != null && constraints.maxWidth >= 320.w;
              final imageWidget = image == null
                  ? null
                  : ClipRRect(
                      borderRadius: BorderRadius.circular(16.w),
                      child: SizedBox(
                        width: showImageBesideCopy ? 120.w : double.infinity,
                        height: showImageBesideCopy ? 144.w : 136.w,
                        child: DynamicFoodImage(
                          keyword: image,
                          imageUrl: observation.imageUrl,
                          placeholder: Container(color: const Color(0xFFE7DFF7)),
                          errorWidget: Container(
                            color: const Color(0xFFE7DFF7),
                            alignment: Alignment.center,
                            child: Icon(Icons.restaurant_rounded, color: const Color(0xFF8058D8), size: 28.w),
                          ),
                        ),
                      ),
                    );

              final copy = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    observation.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.resolve(AppTextRole.titleSmall, weight: AppTextWeight.semibold, height: 1.22).copyWith(color: const Color(0xFF111713)),
                  ),
                  Gap.h4,
                  Text(
                    isLoading && !observation.isPersonalized ? 'We’re looking for patterns in your recent logs.' : observation.description,
                    maxLines: showImageBesideCopy ? 3 : 4,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.regular, height: 1.4).copyWith(color: const Color(0xFF625C6B)),
                  ),
                  if (onTap != null) ...[
                    Gap.h6,
                    TextButton.icon(
                      onPressed: onTap,
                      style: TextButton.styleFrom(
                        backgroundColor: const Color(0xFFE9E1FF),
                        foregroundColor: const Color(0xFF6041C2),
                        padding: EdgeInsets.symmetric(horizontal: 12.w),
                        minimumSize: Size(36.w, 36.w),
                        alignment: Alignment.centerLeft,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(100.w)),
                        textStyle: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.semibold),
                      ),
                      iconAlignment: IconAlignment.end,
                      icon: Icon(Icons.arrow_forward_rounded, size: 16.w),
                      label: const Text('View details'),
                    ),
                  ],
                ],
              );

              if (showImageBesideCopy) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: copy),
                    Gap.w12,
                    imageWidget!,
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  copy,
                  if (imageWidget != null) ...[Gap.h10, imageWidget],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _BetterSwapsSection extends StatelessWidget {
  const _BetterSwapsSection({required this.pairs, this.isLoading = false});

  final List<_FoodSwapPair> pairs;
  final bool isLoading;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.all(14.w),
    decoration: BoxDecoration(
      color: const Color(0xFFFFFAF1),
      borderRadius: BorderRadius.circular(24.w),
      border: Border.all(color: const Color(0xFFF2E8D8)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 32.w,
              height: 32.w,
              decoration: BoxDecoration(color: const Color(0xFFFFE3B3), borderRadius: BorderRadius.circular(10.w)),
              alignment: Alignment.center,
              child: Icon(Icons.swap_horiz_rounded, color: const Color(0xFFD78A1D), size: 20.w),
            ),
            Gap.w8,
            Expanded(
              child: Text(
                'BETTER FOOD SWAPS',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.semibold, letterSpacing: 0.35).copyWith(color: const Color(0xFF7A7368)),
              ),
            ),
          ],
        ),
        Gap.h10,
        Text(
          'Familiar foods. Smarter choices.',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.resolve(AppTextRole.titleMedium, weight: AppTextWeight.semibold, height: 1.2).copyWith(color: const Color(0xFF191B19)),
        ),
        Gap.h2,
        Text(
          'Better options for foods linked to an unwanted effect in your logs.',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.regular, height: 1.4).copyWith(color: const Color(0xFF737B75)),
        ),
        Gap.h12,
        if (pairs.isEmpty)
          _SwapEmptyState(isLoading: isLoading)
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _SwapPairPreview(pair: pairs[0])),
              if (pairs.length > 1) ...[
                Gap.w10,
                Expanded(child: _SwapPairPreview(pair: pairs[1])),
              ],
            ],
          ),
      ],
    ),
  );
}

class _SwapEmptyState extends StatelessWidget {
  const _SwapEmptyState({required this.isLoading});

  final bool isLoading;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.all(12.w),
    decoration: BoxDecoration(color: const Color(0xFFFFFCF7), borderRadius: BorderRadius.circular(16.w)),
    child: Row(
      children: [
        Container(
          width: 38.w,
          height: 38.w,
          decoration: BoxDecoration(color: const Color(0xFFFFF0D8), borderRadius: BorderRadius.circular(12.w)),
          alignment: Alignment.center,
          child: Icon(Icons.swap_horiz_rounded, color: const Color(0xFFD78A1D), size: 20.w),
        ),
        Gap.w10,
        Expanded(
          child: Text(
            isLoading
                ? 'Finding alternatives for foods linked to an unwanted effect…'
                : 'Swaps appear when your logs link a food to an unwanted effect.',
            style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.regular, height: 1.4).copyWith(color: const Color(0xFF796F61)),
          ),
        ),
      ],
    ),
  );
}

class _FoodSwapPair {
  const _FoodSwapPair({required this.swap, required this.alternative});

  final FoodSwap swap;
  final SwapAlternative alternative;

  String? get resolvedAlternativeTag {
    final benefit = alternative.benefitTags.where(_hasDynamicValue).firstOrNull;
    if (benefit != null) return benefit;
    if (_hasDynamicValue(alternative.badge)) return alternative.badge!.trim();
    if (_hasDynamicValue(alternative.tag)) return alternative.tag!.trim();
    return null;
  }
}

List<_FoodSwapPair> _resolveSwapPairs(
  AIInsight data,
  List<BodyPattern> patterns, {
  List<FoodSwap> recommendations = const [],
}) {
  final negativeSources = NegativeFoodEvidence.collect(
    data,
    additionalPatterns: patterns,
  );
  final seenSources = <String>{};
  final pairs = <_FoodSwapPair>[];
  for (final swap in [...data.foodSwaps, ...recommendations]) {
    final sourceKey = NegativeFoodEvidence.normalize(swap.source.name);
    if (!_hasDynamicValue(swap.source.name) ||
        !negativeSources.containsKey(sourceKey) ||
        !seenSources.add(sourceKey)) {
      continue;
    }
    final alternative = swap.alternatives
        .where((candidate) => _hasDynamicValue(candidate.name))
        .firstOrNull;
    if (alternative != null) {
      pairs.add(_FoodSwapPair(swap: swap, alternative: alternative));
    }
  }

  final smartSwap = data.smartSwap;
  final after = _hasDynamicValue(smartSwap?.after) ? smartSwap!.after.trim() : '';
  if (after.isEmpty || pairs.length >= 2) return pairs;

  final trigger = data.validTopTrigger?.food.trim();
  final triggerFood = data.triggerFoods.map((food) => food.name).where(_hasDynamicValue).firstOrNull;
  final patternFood = patterns
      .expand((pattern) => [...pattern.involvedFoods, pattern.trigger])
      .where(_hasDynamicValue)
      .where(
        (food) => negativeSources.containsKey(
          NegativeFoodEvidence.normalize(food),
        ),
      )
      .firstOrNull;
  final before = [trigger, triggerFood, patternFood]
      .whereType<String>()
      .where(_hasDynamicValue)
      .where(
        (food) => negativeSources.containsKey(
          NegativeFoodEvidence.normalize(food),
        ),
      )
      .firstOrNull;
  if (before == null) return pairs;

  final benefit = _hasDynamicValue(smartSwap?.benefit) ? smartSwap!.benefit!.trim() : null;
  final sourceName = before;
  final swap = FoodSwap(
    id: 'insight_smart_swap',
    source: SwapSource(foodId: sourceName, name: sourceName, imageUrl: _imageForFood(data, sourceName)),
    alternatives: [
      SwapAlternative(
        foodId: 'insight_smart_swap_alternative',
        name: after,
        imageKeyword: after,
        reason: benefit?.isNotEmpty == true ? benefit : smartSwap?.tip,
        benefitTags: benefit?.isNotEmpty == true ? [benefit!] : const [],
      ),
    ],
  );
  if (seenSources.add(NegativeFoodEvidence.normalize(sourceName))) {
    pairs.add(_FoodSwapPair(swap: swap, alternative: swap.alternatives.first));
  }
  return pairs;
}

class _SwapPairPreview extends StatelessWidget {
  const _SwapPairPreview({required this.pair});

  final _FoodSwapPair pair;

  @override
  Widget build(BuildContext context) {
    final swap = pair.swap;
    final alternative = pair.alternative;
    final source = swap.source;

    return Padding(
      padding: EdgeInsets.symmetric(vertical: 2.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            height: 76.w,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _SwapFoodImage(
                        name: source.name,
                        imageUrl: source.imageUrl,
                      ),
                    ),
                    Gap.w10,
                    Expanded(
                      child: _SwapFoodImage(
                        name: alternative.name,
                        imageUrl: alternative.imageUrl,
                        imageKeyword: alternative.imageKeyword,
                      ),
                    ),
                  ],
                ),
                Container(
                  width: 30.w,
                  height: 30.w,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF382D1C).withValues(alpha: 0.12),
                        blurRadius: 8.w,
                        offset: Offset(0, 2.w),
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.arrow_forward_rounded,
                    size: 16.w,
                    color: const Color(0xFF5B554B),
                  ),
                ),
              ],
            ),
          ),
          Gap.h6,
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _SwapFoodName(source.name)),
              Gap.w6,
              Expanded(child: _SwapFoodName(alternative.name)),
            ],
          ),
          if (pair.resolvedAlternativeTag != null) ...[
            Gap.h6,
            _SwapTagPill(label: pair.resolvedAlternativeTag!),
          ],
        ],
      ),
    );
  }
}

class _SwapFoodImage extends StatelessWidget {
  const _SwapFoodImage({required this.name, this.imageUrl, this.imageKeyword});

  final String name;
  final String? imageUrl;
  final String? imageKeyword;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(12.w),
    child: SizedBox(
      height: 76.w,
      width: double.infinity,
      child: DynamicFoodImage(
        keyword: imageKeyword?.trim().isNotEmpty == true ? imageKeyword!.trim() : name,
        imageUrl: imageUrl,
        placeholder: Container(color: const Color(0xFFF2EADB)),
        errorWidget: Container(
          color: const Color(0xFFF2EADB),
          alignment: Alignment.center,
          child: Icon(Icons.restaurant_rounded, color: const Color(0xFF9A8B70), size: 24.w),
        ),
      ),
    ),
  );
}

class _SwapFoodName extends StatelessWidget {
  const _SwapFoodName(this.name);

  final String name;

  @override
  Widget build(BuildContext context) => Text(
    name,
    textAlign: TextAlign.center,
    maxLines: 2,
    overflow: TextOverflow.ellipsis,
    style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.semibold, height: 1.2).copyWith(color: const Color(0xFF29251F)),
  );
}

class _SwapTagPill extends StatelessWidget {
  const _SwapTagPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: EdgeInsets.symmetric(horizontal: 5.w, vertical: 4.w),
    decoration: BoxDecoration(color: const Color(0xFFE5F6E9), borderRadius: BorderRadius.circular(100.w)),
    child: Text(
      label,
      textAlign: TextAlign.center,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.medium, height: 1.15).copyWith(color: const Color(0xFF24743E)),
    ),
  );
}
