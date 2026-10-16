import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/router/app_routes.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/utils/image_utils.dart';
import 'package:gutgood/core/utils/insight_values.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/core/widgets/gut_app_bar.dart';
import 'package:gutgood/features/insights/presentation/providers/insights_notifier.dart';
import 'package:provider/provider.dart';

/// Focused detail view for the personalized observation shown on Insights.
class InsightDetailsScreen extends StatelessWidget {
  const InsightDetailsScreen({super.key, required this.insight});

  final InsightSummary insight;

  @override
  Widget build(BuildContext context) {
    final notifier = context.watch<InsightsNotifier>();
    final latestInsight = notifier.latestInsight;
    final relatedPattern = _relatedPattern(insight, notifier.prioritizedPatterns, latestInsight?.detectedPatterns ?? const []);
    final observationCount = insight.frequency ?? (relatedPattern != null && relatedPattern.frequency > 0 ? relatedPattern.frequency : null);
    final foods = _resolveFoods(insight, latestInsight, relatedPattern, observationCount);
    final symptom = _resolveSymptom(insight, latestInsight, relatedPattern);
    final leadingFood = foods.firstOrNull;
    final heroImageUrl = leadingFood?.imageUrl ?? _imageForFood(latestInsight, relatedPattern, insight.involvedFoods.firstOrNull ?? '');

    return Scaffold(
      backgroundColor: context.appColorScheme.cardBackground,
      appBar: const GutAppBar(title: 'Insight details', centerTitle: true, showBrandingIcon: false),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(16.w, 10.w, 16.w, 22.w),
          children: [
            _InsightHero(
              insight: insight,
              observationCount: observationCount,
              foodKeyword: leadingFood?.name ?? insight.involvedFoods.firstOrNull ?? insight.title,
              imageUrl: heroImageUrl,
            ),
            Gap.h12,
            _ObservationEvidenceCard(
              observationCount: observationCount,
              trigger: _observationTrigger(insight, relatedPattern),
              symptom: symptom,
              isEarlyTrend: _isEarlyTrend(insight, observationCount),
            ),
            if (foods.isNotEmpty) ...[
              Gap.h12,
              _FoodsInInsightCard(foods: foods),
            ],
            Gap.h16,
            SizedBox(
              height: 54.w,
              child: FilledButton(
                onPressed: () => context.go(AppRoutes.chat),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF111313),
                  foregroundColor: Colors.white,
                  shape: const StadiumBorder(),
                  textStyle: AppTextStyles.resolve(AppTextRole.body, weight: AppTextWeight.semibold),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('Keep tracking to learn more'),
                    Gap.w10,
                    Icon(Icons.arrow_forward_rounded, size: 20.w),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InsightHero extends StatelessWidget {
  const _InsightHero({required this.insight, required this.observationCount, required this.foodKeyword, required this.imageUrl});

  final InsightSummary insight;
  final int? observationCount;
  final String foodKeyword;
  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final title = InsightValues.text(insight.title, fallback: 'Your food and symptom snapshot');
    final description = InsightValues.text(insight.description, fallback: insight.observation ?? 'A personal observation from your food and symptom logs.');
    final countLabel = observationCount == null
        ? 'Your insight'
        : 'Top insight · $observationCount ${observationCount == 1 ? 'observation' : 'observations'}';

    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F0FF),
        borderRadius: BorderRadius.circular(24.w),
        border: Border.all(color: const Color(0xFFE7E1FF)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.w),
                  decoration: BoxDecoration(color: const Color(0xFFE5DEFF), borderRadius: BorderRadius.circular(100.w)),
                  child: Text(
                    countLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.semibold).copyWith(color: const Color(0xFF5141C5)),
                  ),
                ),
                Gap.h10,
                Text(
                  title,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.resolve(AppTextRole.titleMedium, weight: AppTextWeight.bold, height: 1.12).copyWith(color: const Color(0xFF17151D)),
                ),
                if (description.trim().isNotEmpty) ...[
                  Gap.h6,
                  Text(
                    description,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.regular, height: 1.38).copyWith(color: const Color(0xFF5C5C6B)),
                  ),
                ],
              ],
            ),
          ),
          Gap.w10,
          ClipRRect(
            borderRadius: BorderRadius.circular(18.w),
            child: SizedBox(
              width: 112.w,
              height: 148.w,
              child: DynamicFoodImage(
                keyword: foodKeyword,
                imageUrl: imageUrl,
                placeholder: const ColoredBox(color: Color(0xFFE4DFFD)),
                errorWidget: const ColoredBox(
                  color: Color(0xFFE4DFFD),
                  child: Icon(Icons.restaurant_rounded, color: Color(0xFF7767D8)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ObservationEvidenceCard extends StatelessWidget {
  const _ObservationEvidenceCard({required this.observationCount, required this.trigger, required this.symptom, required this.isEarlyTrend});

  final int? observationCount;
  final String? trigger;
  final String? symptom;
  final bool isEarlyTrend;

  @override
  Widget build(BuildContext context) {
    final countCopy = observationCount == null
        ? 'Matched observations are recorded in your logs.'
        : '$observationCount matched ${observationCount == 1 ? 'observation' : 'observations'} recorded.';
    final explanation = isEarlyTrend
        ? 'This is an early pattern, not a confirmed trigger. Keep logging to see if it repeats.'
        : 'This observation has repeated in your logs. Keep tracking to see how it changes over time.';

    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24.w),
        border: Border.all(color: const Color(0xFFE9E9EF)),
        boxShadow: [BoxShadow(color: const Color(0xFF17171B).withValues(alpha: 0.025), blurRadius: 14.w, offset: Offset(0, 5.w))],
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _IconBadge(icon: Icons.bar_chart_rounded, background: const Color(0xFFEDE9FF), foreground: const Color(0xFF5E4BDC), size: 44),
              Gap.w10,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('What we’re noticing', style: AppTextStyles.resolve(AppTextRole.titleSmall, weight: AppTextWeight.semibold).copyWith(color: const Color(0xFF18191B))),
                    Gap.h4,
                    Text(countCopy, style: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.medium).copyWith(color: const Color(0xFF34363C))),
                    Gap.h2,
                    Text(explanation, style: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.regular, height: 1.4).copyWith(color: const Color(0xFF686B76))),
                  ],
                ),
              ),
              Gap.w6,
              Container(
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 7.w),
                decoration: BoxDecoration(color: const Color(0xFFFFF6E7), borderRadius: BorderRadius.circular(100.w)),
                child: Text(
                  isEarlyTrend ? 'Early trend' : 'Trend noticed',
                  style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.semibold).copyWith(color: const Color(0xFFB87909)),
                ),
              ),
            ],
          ),
          if (observationCount != null || trigger != null || symptom != null) ...[
            Gap.h14,
            Container(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.w),
              decoration: BoxDecoration(color: const Color(0xFFF6F5FB), borderRadius: BorderRadius.circular(20.w)),
              child: Column(
                children: [
                  if (observationCount != null)
                    _EvidenceRow(
                      icon: Icons.calendar_month_rounded,
                      title: '$observationCount ${observationCount == 1 ? 'time' : 'times'}',
                      subtitle: trigger == null ? 'Matched in your food and symptom logs' : 'Observed after $trigger meals',
                    ),
                  if (observationCount != null && symptom != null) Gap.h12,
                  if (symptom != null)
                    _EvidenceRow(icon: Icons.sick_outlined, title: 'Symptom reported', subtitle: symptom!),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FoodsInInsightCard extends StatelessWidget {
  const _FoodsInInsightCard({required this.foods});

  final List<_InsightFood> foods;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.all(16.w),
    decoration: BoxDecoration(color: const Color(0xFFFFFAEF), borderRadius: BorderRadius.circular(24.w), border: Border.all(color: const Color(0xFFF4E9D4))),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _IconBadge(icon: Icons.restaurant_menu_rounded, background: const Color(0xFFFFF0D3), foreground: const Color(0xFFE5A126), size: 44),
            Gap.w10,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Foods in this insight', style: AppTextStyles.resolve(AppTextRole.titleSmall, weight: AppTextWeight.semibold).copyWith(color: const Color(0xFF18191B))),
                  Gap.h2,
                  Text('Meals you logged that were linked to this insight.', style: AppTextStyles.resolve(AppTextRole.bodySmall).copyWith(color: const Color(0xFF777B84))),
                ],
              ),
            ),
          ],
        ),
        Gap.h12,
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var index = 0; index < foods.length; index++) ...[
              if (index > 0) Gap.w8,
              Expanded(child: _FoodInsightTile(food: foods[index])),
            ],
          ],
        ),
      ],
    ),
  );
}

class _FoodInsightTile extends StatelessWidget {
  const _FoodInsightTile({required this.food});

  final _InsightFood food;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      AspectRatio(
        aspectRatio: 1.05,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16.w),
          child: DynamicFoodImage(
            keyword: food.name,
            imageUrl: food.imageUrl,
            placeholder: const ColoredBox(color: Color(0xFFF0E6D2)),
            errorWidget: const ColoredBox(color: Color(0xFFF0E6D2), child: Icon(Icons.fastfood_rounded, color: Color(0xFFB58B4C))),
          ),
        ),
      ),
      Gap.h6,
      Text(
        food.name,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.semibold, height: 1.2).copyWith(color: const Color(0xFF252525)),
      ),
      Gap.h2,
      Text(
        food.observationCount == null ? 'In this insight' : '${food.observationCount} ${food.observationCount == 1 ? 'time' : 'times'}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTextStyles.resolve(AppTextRole.caption).copyWith(color: const Color(0xFF747985)),
      ),
    ],
  );
}

class _EvidenceRow extends StatelessWidget {
  const _EvidenceRow({required this.icon, required this.title, required this.subtitle});

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      _IconBadge(icon: icon, background: Colors.white, foreground: const Color(0xFF22252A), size: 44),
      Gap.w10,
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.resolve(AppTextRole.body, weight: AppTextWeight.semibold).copyWith(color: const Color(0xFF242529))),
            Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.resolve(AppTextRole.bodySmall).copyWith(color: const Color(0xFF777B84))),
          ],
        ),
      ),
    ],
  );
}

class _IconBadge extends StatelessWidget {
  const _IconBadge({required this.icon, required this.background, required this.foreground, required this.size});

  final IconData icon;
  final Color background;
  final Color foreground;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size.w,
    height: size.w,
    decoration: BoxDecoration(color: background, shape: BoxShape.circle),
    alignment: Alignment.center,
    child: Icon(icon, size: (size * 0.48).w, color: foreground),
  );
}

class _InsightFood {
  const _InsightFood({required this.name, this.imageUrl, this.observationCount});

  final String name;
  final String? imageUrl;
  final int? observationCount;
}

BodyPattern? _relatedPattern(InsightSummary summary, List<BodyPattern> primary, List<BodyPattern> secondary) {
  final candidates = <BodyPattern>[];
  final seen = <String>{};
  for (final pattern in [...primary, ...secondary]) {
    final key = '${pattern.type.toLowerCase()}:${pattern.trigger.toLowerCase()}';
    if (seen.add(key)) candidates.add(pattern);
  }
  final foods = summary.involvedFoods.map(_normalize).where((value) => value.isNotEmpty).toSet();
  final title = _normalize(summary.title);
  return candidates.where((pattern) {
    final patternFoods = [...pattern.involvedFoods, pattern.trigger].map(_normalize).where((value) => value.isNotEmpty);
    return patternFoods.any((food) => foods.contains(food) || (title.isNotEmpty && title.contains(food)));
  }).firstOrNull;
}

List<_InsightFood> _resolveFoods(InsightSummary summary, AIInsight? insight, BodyPattern? pattern, int? observationCount) {
  final names = <String>[];
  final seen = <String>{};
  void add(String? value) {
    final name = value?.trim() ?? '';
    if (name.isNotEmpty && seen.add(_normalize(name))) names.add(name);
  }

  for (final name in summary.involvedFoods) {
    add(name);
  }
  if (names.isEmpty && pattern != null) {
    for (final name in pattern.involvedFoods) {
      add(name);
    }
    add(pattern.trigger);
  }
  if (names.isEmpty && insight != null) {
    add(insight.validTopTrigger?.food ?? insight.topTrigger?.food ?? insight.topHealing?.food);
  }

  return names.take(3).map((name) {
    final exactCount = _foodOccurrenceCount(name, insight, pattern);
    final count = exactCount ?? (names.length == 1 ? observationCount : null);
    return _InsightFood(name: name, imageUrl: _imageForFood(insight, pattern, name), observationCount: count);
  }).toList();
}

int? _foodOccurrenceCount(String name, AIInsight? insight, BodyPattern? pattern) {
  final key = _normalize(name);
  if (key.isEmpty) return null;
  final patternCount = pattern?.occurrences.where((occurrence) => _matchesFood(occurrence.mealName, key)).length ?? 0;
  if (patternCount > 0) return patternCount;
  final impactCount = insight?.foodImpacts.where((impact) => _normalize(impact.food) == key).length ?? 0;
  return impactCount > 0 ? impactCount : null;
}

String? _imageForFood(AIInsight? insight, BodyPattern? pattern, String name) {
  final key = _normalize(name);
  for (final occurrence in pattern?.occurrences ?? const <PatternOccurrence>[]) {
    if (_matchesFood(occurrence.mealName, key) && _hasText(occurrence.imageUrl)) return occurrence.imageUrl;
  }
  if (insight == null) return null;
  for (final food in insight.foodImpacts) {
    if (_normalize(food.food) == key && _hasText(food.userImageUrl ?? food.imageUrl)) return food.userImageUrl ?? food.imageUrl;
  }
  for (final food in insight.triggerFoods) {
    if (_normalize(food.name) == key && _hasText(food.userImageUrl ?? food.imageUrl)) return food.userImageUrl ?? food.imageUrl;
  }
  for (final food in insight.healingFoods) {
    if (_normalize(food.name) == key && _hasText(food.userImageUrl ?? food.imageUrl)) return food.userImageUrl ?? food.imageUrl;
  }
  for (final food in [...(insight.triggerSummary?.foods ?? const <InsightFood>[]), ...(insight.healingSummary?.foods ?? const <InsightFood>[])]) {
    if (_normalize(food.name) == key && _hasText(food.imageUrl)) return food.imageUrl;
  }
  for (final highlight in [insight.validTopTrigger, insight.topTrigger, insight.topHealing].whereType<TopHighlight>()) {
    if (_normalize(highlight.food) == key && _hasText(highlight.userImageUrl ?? highlight.imageUrl)) return highlight.userImageUrl ?? highlight.imageUrl;
  }
  return null;
}

String? _resolveSymptom(InsightSummary summary, AIInsight? insight, BodyPattern? pattern) {
  final patternReaction = pattern?.reaction.trim();
  if (_hasText(patternReaction)) return patternReaction;
  for (final occurrence in pattern?.occurrences ?? const <PatternOccurrence>[]) {
    if (_hasText(occurrence.reaction)) return occurrence.reaction.trim();
  }
  final symptom = insight?.triggerSymptom ?? insight?.triggerSummary?.primarySymptom ?? insight?.validTopTrigger?.symptom;
  if (_hasText(symptom)) return symptom!.trim();
  return _hasText(summary.observation) ? summary.observation!.trim() : null;
}

String? _observationTrigger(InsightSummary summary, BodyPattern? pattern) {
  final value = pattern?.trigger.trim();
  if (_hasText(value)) return value;
  final food = summary.involvedFoods.firstOrNull?.trim();
  return _hasText(food) ? food : null;
}

bool _isEarlyTrend(InsightSummary insight, int? count) {
  final strength = insight.strength?.toLowerCase().trim() ?? '';
  return count == null || count <= 2 || strength.contains('low') || strength.contains('early');
}

bool _matchesFood(String mealName, String key) {
  final meal = _normalize(mealName);
  return key.isNotEmpty && meal.isNotEmpty && (meal == key || meal.contains(key) || key.contains(meal));
}

String _normalize(String value) => value.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();

bool _hasText(String? value) {
  final normalized = value?.trim().toLowerCase();
  return normalized != null && normalized.isNotEmpty && !const {'null', 'undefined', 'n/a', 'not available', '—'}.contains(normalized);
}
