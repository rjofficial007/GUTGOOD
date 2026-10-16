import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/utils/image_utils.dart';
import 'package:gutgood/core/utils/insight_values.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/features/insights/presentation/widgets/score_data_resolver.dart';

/// Detail page reached from the main Insights score card.
class ScoreBreakdownScreen extends StatelessWidget {
  const ScoreBreakdownScreen({super.key, this.insight});

  final AIInsight? insight;

  @override
  Widget build(BuildContext context) {
    final data = insight ??
        AIInsight(
          gutScore: 0,
          hasGutScore: false,
          updatedAt: DateTime.now(),
          status: AIInsight.statusInsufficientData,
        );
    final scoreRecord = ScoreDataResolver.resolveRecord(context);
    final score = ScoreDataResolver.resolveScore(context, data);
    final hasScore = ScoreDataResolver.hasScore(context, data);
    final helping = _helpingFoods(data);
    final watch = _watchFoods(data);
    final sampleSizes = data.evidence?.sampleSizes;

    return Scaffold(
      backgroundColor: context.appColorScheme.cardBackground,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF181B19)),
        ),
        title: Text(
          'Why this score?',
          style: AppTextStyles.resolve(
            AppTextRole.titleMedium,
            weight: AppTextWeight.semibold,
          ).copyWith(color: const Color(0xFF181B19)),
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(16.w, 12.w, 16.w, 28.w),
          children: [
            _ScoreSummaryCard(score: score, hasScore: hasScore),
            Gap.h12,
            _LoggingContextBanner(
              scoredDays: scoreRecord?.scoredDayCount ?? 0,
              scans: scoreRecord?.scansCount ?? sampleSizes?.scans ?? 0,
              meals: scoreRecord?.mealsCount ?? sampleSizes?.meals ?? 0,
              symptoms: scoreRecord?.symptomsCount ?? sampleSizes?.symptoms ?? 0,
            ),
            Gap.h18,
            _FoodSignalSection(
              title: 'What’s helping',
              subtitle: 'Foods that appear in your supportive logs',
              items: helping,
              isPositive: true,
              emptyCopy: 'More food and symptom logs will help us spot supportive patterns.',
            ),
            Gap.h16,
            _FoodSignalSection(
              title: 'What to watch',
              subtitle: 'Foods that appeared alongside reported symptoms',
              items: watch,
              isPositive: false,
              emptyCopy: 'There are no clear food signals to highlight yet.',
            ),
            Gap.h16,
            const _CalculationCard(),
          ],
        ),
      ),
    );
  }
}

class _ScoreSummaryCard extends StatelessWidget {
  const _ScoreSummaryCard({required this.score, required this.hasScore});

  final int score;
  final bool hasScore;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.all(18.w),
    decoration: BoxDecoration(
      color: const Color(0xFFF0F8F1),
      borderRadius: BorderRadius.circular(24.w),
      border: Border.all(color: const Color(0xFFE2F0E4)),
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'YOUR GUTGOOD SCORE',
                style: AppTextStyles.resolve(
                  AppTextRole.label,
                  weight: AppTextWeight.semibold,
                ).copyWith(color: const Color(0xFF68756B)),
              ),
              Gap.h8,
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: hasScore ? '$score' : '—',
                      style: AppTextStyles.resolve(
                        AppTextRole.metricXXL,
                        weight: AppTextWeight.semibold,
                        height: 1.05,
                      ).copyWith(color: const Color(0xFF121713)),
                    ),
                    TextSpan(
                      text: ' /100',
                      style: AppTextStyles.resolve(
                        AppTextRole.titleMedium,
                        weight: AppTextWeight.regular,
                      ).copyWith(color: const Color(0xFF758078)),
                    ),
                  ],
                ),
                maxLines: 1,
              ),
              Gap.h8,
              Text(
                hasScore
                    ? 'This is your current score based on your logged foods.'
                    : 'Your score will appear as confirmed food scans are logged.',
                style: AppTextStyles.resolve(
                  AppTextRole.bodySmall,
                  weight: AppTextWeight.regular,
                  height: 1.45,
                ).copyWith(color: const Color(0xFF59645C)),
              ),
            ],
          ),
        ),
        Gap.w10,
        SizedBox(
          width: 92.w,
          height: 92.w,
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
                    style: AppTextStyles.resolve(
                      AppTextRole.metricSmall,
                      weight: AppTextWeight.semibold,
                      height: 1.05,
                    ).copyWith(color: const Color(0xFF121713)),
                  ),
                  Text(
                    '/100',
                    style: AppTextStyles.resolve(
                      AppTextRole.caption,
                      weight: AppTextWeight.medium,
                    ).copyWith(color: const Color(0xFF68756B)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _LoggingContextBanner extends StatelessWidget {
  const _LoggingContextBanner({required this.scoredDays, required this.scans, required this.meals, required this.symptoms});

  final int scoredDays;
  final int scans;
  final int meals;
  final int symptoms;

  @override
  Widget build(BuildContext context) {
    final activity = [
      if (scans > 0) '$scans ${scans == 1 ? 'food scan' : 'food scans'}',
      if (meals > 0) '$meals ${meals == 1 ? 'meal' : 'meals'}',
      if (symptoms > 0) '$symptoms ${symptoms == 1 ? 'symptom log' : 'symptom logs'}',
    ].join(', ');
    final message = scoredDays > 0
        ? 'You’ve logged food on $scoredDays ${scoredDays == 1 ? 'day' : 'days'} so far. Your score will become more useful as you add more days.'
        : activity.isNotEmpty
        ? 'Your logs include $activity. More confirmed food scans and logged days add context to your score.'
        : 'No recent log data is available yet. Log food and symptoms to build your score context.';

    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F2F4),
        borderRadius: BorderRadius.circular(18.w),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, size: 21.w, color: const Color(0xFF68727C)),
          Gap.w10,
          Expanded(
            child: Text(
              message,
              style: AppTextStyles.resolve(
                AppTextRole.bodySmall,
                weight: AppTextWeight.regular,
                height: 1.45,
              ).copyWith(color: const Color(0xFF5E6770)),
            ),
          ),
        ],
      ),
    );
  }
}

class _FoodSignalSection extends StatelessWidget {
  const _FoodSignalSection({
    required this.title,
    required this.subtitle,
    required this.items,
    required this.isPositive,
    required this.emptyCopy,
  });

  final String title;
  final String subtitle;
  final List<_FoodSignal> items;
  final bool isPositive;
  final String emptyCopy;

  @override
  Widget build(BuildContext context) {
    final accent = isPositive ? const Color(0xFF1DA34A) : const Color(0xFFE34F5F);
    final background = isPositive ? const Color(0xFFF0F8F1) : const Color(0xFFFFF2F2);
    final icon = isPositive ? Icons.north_east_rounded : Icons.south_east_rounded;
    final maxObservationCount = items.take(3).fold<int>(0, (maxCount, item) {
      final count = item.observationCount ?? 0;
      return count > maxCount ? count : maxCount;
    });
    return Container(
      padding: EdgeInsets.fromLTRB(14.w, 14.w, 14.w, 12.w),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(22.w)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32.w,
                height: 32.w,
                decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
                child: Icon(icon, size: 19.w, color: Colors.white),
              ),
              Gap.w8,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTextStyles.resolve(
                        AppTextRole.titleSmall,
                        weight: AppTextWeight.semibold,
                      ).copyWith(color: const Color(0xFF171B18)),
                    ),
                    Text(
                      subtitle,
                      style: AppTextStyles.resolve(
                        AppTextRole.caption,
                        weight: AppTextWeight.regular,
                      ).copyWith(color: const Color(0xFF68716A)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Gap.h10,
          if (items.isEmpty)
            Padding(
              padding: EdgeInsets.fromLTRB(4.w, 2.w, 4.w, 4.w),
              child: Text(
                emptyCopy,
                style: AppTextStyles.resolve(
                  AppTextRole.bodySmall,
                  weight: AppTextWeight.regular,
                  height: 1.45,
                ).copyWith(color: const Color(0xFF606A63)),
              ),
            )
          else
            for (var index = 0; index < items.length && index < 3; index++) ...[
              if (index > 0) Gap.h10,
              _FoodSignalRow(item: items[index], accent: accent, maxObservationCount: maxObservationCount),
            ],
        ],
      ),
    );
  }
}

class _FoodSignalRow extends StatelessWidget {
  const _FoodSignalRow({required this.item, required this.accent, required this.maxObservationCount});

  final _FoodSignal item;
  final Color accent;
  final int maxObservationCount;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      ClipOval(
        child: SizedBox(
          width: 54.w,
          height: 54.w,
          child: DynamicFoodImage(
            keyword: item.name,
            imageUrl: item.imageUrl,
            placeholder: Container(color: Colors.white.withValues(alpha: 0.7)),
            errorWidget: Container(
              color: Colors.white.withValues(alpha: 0.7),
              alignment: Alignment.center,
              child: Icon(Icons.restaurant_rounded, size: 22.w, color: accent),
            ),
          ),
        ),
      ),
      Gap.w10,
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              item.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.resolve(
                AppTextRole.bodySmall,
                weight: AppTextWeight.semibold,
              ).copyWith(color: const Color(0xFF222723)),
            ),
            if (item.description?.isNotEmpty == true) ...[
              Gap.h2,
              Text(
                item.description!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.resolve(
                  AppTextRole.caption,
                  weight: AppTextWeight.regular,
                  height: 1.35,
                ).copyWith(color: const Color(0xFF68716A)),
              ),
            ] else if (item.observationCount != null) ...[
              Gap.h2,
              Text(
                'Observed in logs ${item.observationCount} ${item.observationCount == 1 ? 'time' : 'times'}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.regular).copyWith(color: const Color(0xFF68716A)),
              ),
            ],
            if (item.observationCount != null && maxObservationCount > 0) ...[
              Gap.h6,
              Semantics(
                label: 'Observed in logs ${item.observationCount} ${item.observationCount == 1 ? 'time' : 'times'}',
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(100.w),
                  child: SizedBox(
                    height: 5.w,
                    width: double.infinity,
                    child: Stack(
                      children: [
                        Positioned.fill(child: ColoredBox(color: accent.withValues(alpha: 0.14))),
                        FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          heightFactor: 1,
                          widthFactor: (item.observationCount! / maxObservationCount).clamp(0.08, 1.0).toDouble(),
                          child: ColoredBox(color: accent),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    ],
  );
}

class _CalculationCard extends StatelessWidget {
  const _CalculationCard();

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.all(16.w),
    decoration: BoxDecoration(
      color: const Color(0xFFF0F2F4),
      borderRadius: BorderRadius.circular(20.w),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.bar_chart_rounded, size: 27.w, color: const Color(0xFF69737D)),
        Gap.w12,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'How your score is calculated',
                style: AppTextStyles.resolve(
                  AppTextRole.body,
                  weight: AppTextWeight.semibold,
                ).copyWith(color: const Color(0xFF202522)),
              ),
              Gap.h6,
              Text(
                'We look at ingredients, nutrition, additives, whole foods, fiber, protein, and how your foods fit together over time.',
                style: AppTextStyles.resolve(
                  AppTextRole.bodySmall,
                  weight: AppTextWeight.regular,
                  height: 1.45,
                ).copyWith(color: const Color(0xFF66706A)),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _FoodSignal {
  const _FoodSignal({required this.name, this.description, this.imageUrl, this.observationCount});

  final String name;
  final String? description;
  final String? imageUrl;
  final int? observationCount;
}

List<_FoodSignal> _helpingFoods(AIInsight data) {
  final items = <_FoodSignal>[];
  final seen = <String>{};

  void add(String name, String description, String? imageUrl) {
    final normalized = name.trim().toLowerCase();
    if (!_hasDynamicText(name) || !seen.add(normalized)) return;
    items.add(
      _FoodSignal(
        name: name.trim(),
        description: _hasDynamicText(description) ? description.trim() : null,
        imageUrl: imageUrl,
        observationCount: _foodObservationCount(data, name, isPositive: true),
      ),
    );
  }

  for (final food in data.healingFoods) {
    add(food.name, food.effect, food.userImageUrl ?? food.imageUrl);
  }
  for (final food in data.healingSummary?.foods ?? const <InsightFood>[]) {
    add(food.name, food.effect ?? '', food.imageUrl);
  }
  for (final impact in data.foodImpacts.where(_isPositiveImpact)) {
    add(impact.food, impact.effect, impact.userImageUrl ?? impact.imageUrl);
  }
  if (items.isEmpty && data.topHealing != null) {
    final food = data.topHealing!;
    add(food.food, food.effects, food.userImageUrl ?? food.imageUrl);
  }
  return items;
}

List<_FoodSignal> _watchFoods(AIInsight data) {
  final items = <_FoodSignal>[];
  final seen = <String>{};

  void add(String name, String description, String? imageUrl) {
    final normalized = name.trim().toLowerCase();
    if (!_hasDynamicText(name) || !seen.add(normalized)) return;
    items.add(
      _FoodSignal(
        name: name.trim(),
        description: _hasDynamicText(description) ? description.trim() : null,
        imageUrl: imageUrl,
        observationCount: _foodObservationCount(data, name, isPositive: false),
      ),
    );
  }

  for (final food in data.triggerFoods) {
    add(food.name, food.effect, food.userImageUrl ?? food.imageUrl);
  }
  for (final food in data.triggerSummary?.foods ?? const <InsightFood>[]) {
    add(food.name, food.effect ?? '', food.imageUrl);
  }
  for (final impact in data.foodImpacts.where(_isNegativeImpact)) {
    add(impact.food, impact.effect, impact.userImageUrl ?? impact.imageUrl);
  }
  if (items.isEmpty && data.validTopTrigger != null) {
    final food = data.validTopTrigger!;
    add(food.food, food.effects, food.userImageUrl ?? food.imageUrl);
  }
  return items;
}

int? _foodObservationCount(AIInsight data, String name, {required bool isPositive}) {
  final foodKey = name.trim().toLowerCase();
  if (foodKey.isEmpty) return null;

  final impactCount = data.foodImpacts.where((impact) {
    final sameFood = impact.food.trim().toLowerCase() == foodKey;
    return sameFood && (isPositive ? _isPositiveImpact(impact) : _isNegativeImpact(impact));
  }).length;

  final highlight = isPositive ? data.topHealing : data.validTopTrigger ?? data.topTrigger;
  final highlightCount = highlight != null && highlight.food.trim().toLowerCase() == foodKey
      ? InsightValues.integer(highlight.frequency) ?? 0
      : 0;
  final patternCount = data.detectedPatterns
      .where((pattern) => pattern.trigger.trim().toLowerCase() == foodKey || pattern.involvedFoods.any((food) => food.trim().toLowerCase() == foodKey))
      .fold<int>(0, (count, pattern) => pattern.frequency > count ? pattern.frequency : count);
  final summary = data.topInsight;
  final summaryCount = summary != null && summary.involvedFoods.any((food) => food.trim().toLowerCase() == foodKey) ? summary.frequency ?? 0 : 0;
  final count = [impactCount, highlightCount, patternCount, summaryCount].fold<int>(0, (maxCount, value) => value > maxCount ? value : maxCount);
  return count > 0 ? count : null;
}

bool _hasDynamicText(String value) {
  final normalized = value.trim().toLowerCase();
  return normalized.isNotEmpty && !const {'string', 'null', 'undefined', 'nan', 'infinity', 'n/a', 'not available', '—'}.contains(normalized);
}

bool _isPositiveImpact(FoodImpact impact) {
  final type = impact.impactType.toLowerCase();
  return type.contains('positive') || type.contains('support') || type.contains('healing') || InsightValues.isPositiveReaction(impact.effect);
}

bool _isNegativeImpact(FoodImpact impact) {
  final type = impact.impactType.toLowerCase();
  if (type.contains('negative') || type.contains('trigger') || type.contains('watch')) return true;
  const signals = ['bloating', 'pain', 'gas', 'nausea', 'cramp', 'fatigue', 'discomfort', 'reflux', 'heartburn', 'indigestion'];
  final text = '${impact.effect} ${impact.food}'.toLowerCase();
  return signals.any(text.contains);
}
