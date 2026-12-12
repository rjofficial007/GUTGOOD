import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:gutgood/core/ai/client/ai_exceptions.dart';
import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/theme/insight_theme.dart';
import 'package:gutgood/core/utils/image_utils.dart';
import 'package:gutgood/core/utils/insight_values.dart';
import 'package:gutgood/core/utils/pattern_detail_evidence.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/core/widgets/gut_offline_error_card.dart';
import 'package:gutgood/features/insights/domain/models/food_pattern_summary.dart';
import 'package:gutgood/features/insights/presentation/pages/swap_detail_screen.dart';
import 'package:gutgood/features/insights/presentation/providers/insights_notifier.dart';
import 'package:gutgood/features/insights/presentation/widgets/insight_ai_quota_notice.dart';
import 'package:gutgood/features/insights/presentation/widgets/insight_feed/insight_ui_kit.dart';
import 'package:gutgood/features/insights/presentation/widgets/insights_pattern_style.dart';
import 'package:gutgood/features/profile/presentation/providers/profile_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shimmer/shimmer.dart';

/// Pattern details for an item selected from the Insights feed.
class InsightDetailsScreen extends StatefulWidget {
  const InsightDetailsScreen({super.key, required this.insight, this.selectedPattern, this.selectedFoodImpact});

  final InsightSummary insight;
  final BodyPattern? selectedPattern;
  final FoodImpact? selectedFoodImpact;

  @override
  State<InsightDetailsScreen> createState() => _InsightDetailsScreenState();
}

class _InsightDetailsScreenState extends State<InsightDetailsScreen> {
  List<FoodToTryInstead>? _cachedSuggestions;

  @override
  Widget build(BuildContext context) {
    final notifier = context.watch<InsightsNotifier>();
    final latestInsight = notifier.latestInsight;
    final isFoodPattern = widget.insight.domain == FoodPatternSummary.domain;
    final foodPattern = isFoodPattern && notifier.foodPatternSummary.isReady ? notifier.foodPatternSummary : null;
    final relatedPattern =
        widget.selectedPattern ??
        (!isFoodPattern && widget.selectedFoodImpact == null ? _relatedPattern(widget.insight, notifier.prioritizedPatterns, latestInsight?.detectedPatterns ?? const []) : null);
    final relatedFoodImpact = widget.selectedFoodImpact ?? (!isFoodPattern && widget.selectedPattern == null ? _relatedFoodImpact(widget.insight, latestInsight) : null);
    final rawObservationCount =
        widget.insight.frequency ?? (relatedPattern != null && relatedPattern.frequency > 0 ? relatedPattern.frequency : _foodImpactCount(relatedFoodImpact?.food ?? '', latestInsight));
    final observationCount = rawObservationCount != null && rawObservationCount > 0 ? rawObservationCount : null;
    final foods = _resolveFoods(widget.insight, latestInsight, relatedPattern, observationCount);
    final symptom = widget.selectedFoodImpact == null ? _resolveSymptom(widget.insight, latestInsight, relatedPattern) : null;
    final leadingFood = foods.firstOrNull;
    final heroImageUrl = leadingFood?.imageUrl ?? _imageForFood(latestInsight, relatedPattern, widget.insight.involvedFoods.firstOrNull ?? '') ?? foodPattern?.meals.firstOrNull?.imageUrl;
    final profile = Provider.of<ProfileNotifier?>(context)?.profile;

    if (_cachedSuggestions == null && foodPattern != null) {
      _cachedSuggestions = foodPattern.suggestions(goals: profile?.goals ?? const [], sensitivities: profile?.sensitivities ?? const [], shuffle: true);
    }

    return _NoticingDetailPage(
      insight: widget.insight,
      sourceInsight: latestInsight,
      pattern: relatedPattern,
      foodImpact: relatedFoodImpact,
      observationCount: observationCount,
      symptom: symptom,
      foodName: leadingFood?.name ?? relatedFoodImpact?.food ?? relatedPattern?.trigger ?? foodPattern?.meals.firstOrNull?.foods.firstOrNull,
      imageUrl: heroImageUrl ?? relatedFoodImpact?.userImageUrl ?? relatedFoodImpact?.imageUrl,
      foodPattern: foodPattern,
      foodSuggestions: _cachedSuggestions ?? const [],
    );
  }
}

class _NoticingDetailPage extends StatelessWidget {
  const _NoticingDetailPage({
    required this.insight,
    required this.sourceInsight,
    required this.pattern,
    required this.foodImpact,
    required this.observationCount,
    required this.symptom,
    required this.foodName,
    required this.imageUrl,
    required this.foodPattern,
    required this.foodSuggestions,
  });

  final InsightSummary insight;
  final AIInsight? sourceInsight;
  final BodyPattern? pattern;
  final FoodImpact? foodImpact;
  final int? observationCount;
  final String? symptom;
  final String? foodName;
  final String? imageUrl;
  final FoodPatternSummary? foodPattern;
  final List<FoodToTryInstead> foodSuggestions;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final title = _noticingHeadline(insight, pattern);
    final cleanFood = foodName?.trim();
    final cleanSymptom = symptom?.trim();
    final subtitle = _noticingSubtitle(insight, pattern, foodImpact, cleanFood, cleanSymptom);
    final foodPatternMealCount = foodPattern?.mealCount;
    final whyItMatters = foodPatternMealCount != null
        ? 'Meal logs can reveal which food groups appeared across your confirmed food history. These counts describe all $foodPatternMealCount confirmed meals, not your overall diet or health outcomes.'
        : _noticingWhyCopy(pattern, foodImpact, observationCount, cleanFood, cleanSymptom);
    final patternVisual = insightPatternVisual(pattern?.type ?? insight.domain ?? insight.type);
    final safeTop = MediaQuery.paddingOf(context).top;

    return Scaffold(
      backgroundColor: context.insightTheme.scaffold,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
        child: Stack(
          children: [
            StretchingOverscrollIndicator(
              axisDirection: AxisDirection.down,
              child: CustomScrollView(
                physics: const ClampingScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: _NoticingHeroHeader(title: title, subtitle: subtitle, foodName: cleanFood, imageUrl: imageUrl, patternVisual: patternVisual),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(18.w, 10.h, 18.w, MediaQuery.paddingOf(context).bottom + 18.h),
                      child: Column(
                        children: [
                          _InsightExplanationCards(
                            sourceInsight: sourceInsight,
                            sourceFoodName: cleanFood ?? '',
                            pattern: pattern,
                            whyFallback: whyItMatters,
                            whyVisual: patternVisual,
                            patternCard: foodPattern != null
                                ? _FoodPatternYourPatternCard(summary: foodPattern!)
                                : _NoticingPatternCard(insight: insight, pattern: pattern, foodName: cleanFood, symptom: cleanSymptom, observationCount: observationCount),
                            foodPattern: foodPattern,
                            foodSuggestions: foodSuggestions,
                          ),
                          Padding(
                            padding: EdgeInsets.only(top: 12.h),
                            child: _GenzPressScale(
                              onTap: () => context.pop(),
                              child: Container(
                                height: 54.w,
                                width: double.infinity,
                                decoration: BoxDecoration(color: colors.textPrimary, borderRadius: BorderRadius.circular(100.w)),
                                alignment: Alignment.center,
                                child: Text(AppStrings.gotIt, style: AppTextStyles.genzButtonLabel.copyWith(color: colors.cardBackground)),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Keep the back control above the scrolling hero, like Swap Details.
            Positioned(
              left: 18.w,
              top: safeTop + 10.h,
              child: Material(
                color: isDark ? colors.elevatedSurface.withValues(alpha: 0.96) : Colors.white.withValues(alpha: 0.96),
                shape: CircleBorder(side: BorderSide(color: isDark ? colors.border : Colors.white.withValues(alpha: 0.72))),
                elevation: 3,
                shadowColor: const Color(0x33000000),
                child: IconButton(
                  onPressed: () => context.pop(),
                  icon: Icon(AppIcons.arrowLeftBold, size: 21.w),
                  color: colors.textPrimary,
                  constraints: BoxConstraints.tightFor(width: 46.w, height: 46.w),
                  padding: EdgeInsets.zero,
                  tooltip: 'Back',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Full-width hero header following the Swap Details image and title layout,
/// with a pattern label in place of the swap badge.
class _NoticingHeroHeader extends StatelessWidget {
  const _NoticingHeroHeader({required this.title, required this.subtitle, required this.foodName, required this.imageUrl, required this.patternVisual});

  final String title;
  final String subtitle;
  final String? foodName;
  final String? imageUrl;
  final InsightPatternVisual patternVisual;

  @override
  Widget build(BuildContext context) {
    final theme = context.insightTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final labelBackground = isDark ? _detailTint(theme.card, patternVisual.accent) : patternVisual.background;
    final labelAccent = isDark ? Color.lerp(patternVisual.accent, Colors.white, 0.28)! : patternVisual.accent;
    const label = 'WHAT WE’RE NOTICING';
    final heroHeight = 390.h;
    final labelStyle = AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold).copyWith(color: labelAccent);
    final titleStyle = AppTextStyles.resolve(AppTextRole.titleLarge, weight: AppTextWeight.heavy).copyWith(color: theme.textPrimary);
    final descriptionStyle = AppTextStyles.resolve(AppTextRole.body, weight: AppTextWeight.semibold, height: 1.4).copyWith(color: theme.textSecondary);
    final textWidth = math.max(0.0, MediaQuery.sizeOf(context).width - 88.w).toDouble();
    final textScaler = MediaQuery.textScalerOf(context);

    double measureTextHeight(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: Directionality.of(context),
        textScaler: textScaler,
      )..layout(maxWidth: textWidth);
      final height = painter.height;
      painter.dispose();
      return height;
    }

    final labelHeight = measureTextHeight(label, labelStyle) + 10.h;
    final titleHeight = measureTextHeight(title, titleStyle);
    final descriptionHeight = subtitle.trim().isEmpty ? 0.0 : measureTextHeight(subtitle, descriptionStyle) + 4.h;
    final contentHeight = labelHeight + 20.h + 8.h + titleHeight + descriptionHeight;
    final fadeStart = (heroHeight - contentHeight).clamp(0.0, heroHeight).toDouble();
    final imageHeight = math.min(fadeStart + 64.h, heroHeight - 24.h).toDouble();
    final fadeStartStop = (fadeStart / imageHeight).clamp(0.0, 1.0).toDouble();
    final imageKeyword = foodName?.trim().isNotEmpty == true ? foodName!.trim() : title;

    return SizedBox(
      height: heroHeight,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: imageHeight,
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (bounds) => LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0, fadeStartStop, 1],
                colors: const [Colors.white, Colors.white, Colors.transparent],
              ).createShader(bounds),
              child: InsightUiKit.foodImage(
                imageKeyword,
                imageUrl: imageUrl,
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
                filterQuality: FilterQuality.high,
                fallbackWidth: 1800,
                fallbackHeight: 1700,
                preferHighResolution: true,
                placeholder: ColoredBox(color: theme.cardSubtle),
                errorWidget: ColoredBox(color: theme.cardSubtle),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 150.h,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.black.withValues(alpha: 0.22), Colors.transparent]),
              ),
            ),
          ),
          Positioned(
            left: 24.w,
            right: 64.w,
            bottom: 0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
                  decoration: BoxDecoration(color: labelBackground, borderRadius: BorderRadius.circular(100.w)),
                  child: Text(label, style: labelStyle),
                ),
                Gap.h8,
                Text(title, style: titleStyle),
                if (subtitle.trim().isNotEmpty) ...[Gap.h4, Text(subtitle, style: descriptionStyle)],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NoticingPatternCard extends StatelessWidget {
  const _NoticingPatternCard({required this.insight, required this.pattern, required this.foodName, required this.symptom, required this.observationCount});

  final InsightSummary insight;
  final BodyPattern? pattern;
  final String? foodName;
  final String? symptom;
  final int? observationCount;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final visual = insightPatternVisual(pattern?.type ?? insight.domain ?? insight.type);
    final count = observationCount ?? (pattern != null && pattern!.frequency > 0 ? pattern!.frequency : null);
    final timeframe = pattern?.timeframeDays ?? 0;
    final timeframeLabel = timeframe > 0 ? 'Last $timeframe days' : 'Recent logs';
    final foodLabel = _plainSentencePart(foodName, fallback: pattern?.trigger ?? 'Meals');
    final responseLabel = _plainSentencePart(symptom ?? pattern?.reaction, fallback: 'Reported response');
    final evidenceLabel = _hasText(pattern?.evidenceLabel) ? pattern!.evidenceLabel : 'Pattern noticed';
    final evidenceTitle = switch (_normalize(evidenceLabel)) {
      'repeated observation' => 'Repeat',
      'pattern noticed' => 'Pattern',
      _ => evidenceLabel,
    };
    final isComparison = RegExp(r'^(higher|lower|more|less)\b', caseSensitive: false).hasMatch(evidenceLabel.trim());

    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: colors.elevatedSurface,
        borderRadius: BorderRadius.circular(24.w),
        border: Border.all(color: isDark ? colors.border : Colors.white, width: 1.w),
        boxShadow: isDark ? const [] : [BoxShadow(color: const Color(0xFF17171B).withValues(alpha: 0.04), blurRadius: 14.w, offset: Offset(0, 4.w))],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Your pattern',
                    style: AppTextStyles.resolve(AppTextRole.titleMedium, weight: AppTextWeight.bold).copyWith(color: colors.textPrimary),
                  ),
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 7.h),
                decoration: BoxDecoration(color: isDark ? colors.cardBackground : colors.lavender.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(100.w)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(AppIcons.calendarMonth, size: 15.w, color: colors.textMuted),
                    Gap.w5,
                    Text(
                      timeframeLabel,
                      style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.semibold).copyWith(color: colors.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Gap.h14,
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _PatternMetric(
                  value: count?.toString() ?? '—',
                  title: foodLabel,
                  caption: 'Times logged',
                  valueStyle: AppTextStyles.resolve(
                    AppTextRole.metricLarge,
                    weight: AppTextWeight.bold,
                  ).copyWith(fontFamily: 'Roboto', fontSize: 38.w, height: 1.05, letterSpacing: 0, color: colors.textPrimary, fontFeatures: const [FontFeature.tabularFigures()]),
                ),
              ),
              _PatternMetricDivider(),
              Expanded(
                child: _PatternMetric(
                  icon: AppIcons.northEast,
                  iconColor: isDark ? const Color(0xFFFF8FA6) : const Color(0xFFE95072),
                  title: evidenceTitle,
                  caption: isComparison ? 'Vs. your usual' : 'Recent logs',
                ),
              ),
              _PatternMetricDivider(),
              Expanded(
                child: _PatternMetric(asset: visual.iconAsset, title: responseLabel, caption: 'After meals'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FoodPatternYourPatternCard extends StatelessWidget {
  const _FoodPatternYourPatternCard({required this.summary});

  final FoodPatternSummary summary;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final observation = summary.addedSugarObservation;
    final notes = [_foodCountSentence('Protein', summary.mealsWithProtein, summary.mealCount), _foodCountSentence('Fiber-rich foods', summary.mealsWithFiber, summary.mealCount), ?observation];

    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: colors.elevatedSurface,
        borderRadius: BorderRadius.circular(24.w),
        border: Border.all(color: isDark ? colors.border : Colors.white, width: 1.w),
        boxShadow: isDark ? const [] : [BoxShadow(color: const Color(0xFF17171B).withValues(alpha: 0.04), blurRadius: 14.w, offset: Offset(0, 4.w))],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Your pattern',
                  style: AppTextStyles.resolve(AppTextRole.titleMedium, weight: AppTextWeight.bold).copyWith(color: colors.textPrimary),
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 7.h),
                decoration: BoxDecoration(color: isDark ? colors.cardBackground : colors.lavender.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(100.w)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(AppIcons.calendarMonth, size: 15.w, color: colors.textMuted),
                    Gap.w5,
                    Text(
                      'All logged meals',
                      style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.semibold).copyWith(color: colors.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Gap.h14,
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _FoodPatternMetric(
                  icon: AppIcons.restaurant,
                  value: summary.mealCount.toString(),
                  title: 'Meals logged',
                  caption: '',
                  iconColor: isDark ? const Color(0xFF83B6FF) : const Color(0xFF2775E8),
                  valueStyle: AppTextStyles.resolve(
                    AppTextRole.metricLarge,
                    weight: AppTextWeight.bold,
                  ).copyWith(fontFamily: 'Roboto', fontSize: 38.w, height: 1.05, letterSpacing: 0, color: colors.textPrimary, fontFeatures: const [FontFeature.tabularFigures()]),
                ),
              ),
              _PatternMetricDivider(),
              Expanded(
                child: _FoodPatternMetric(
                  value: summary.mealsWithProtein.toString(),
                  title: 'Included protein',
                  caption: '',
                  icon: AppIcons.fitnessCenter,
                  iconColor: isDark ? const Color(0xFFC1A0FF) : const Color(0xFF8053E7),
                  valueStyle: AppTextStyles.resolve(
                    AppTextRole.metricLarge,
                    weight: AppTextWeight.bold,
                  ).copyWith(fontFamily: 'Roboto', fontSize: 38.w, height: 1.05, letterSpacing: 0, color: colors.textPrimary, fontFeatures: const [FontFeature.tabularFigures()]),
                ),
              ),
              _PatternMetricDivider(),
              Expanded(
                child: _FoodPatternMetric(
                  value: summary.mealsWithFiber.toString(),
                  title: 'Included fiber',
                  caption: '',
                  icon: AppIcons.eco,
                  iconColor: isDark ? const Color(0xFF94D56C) : const Color(0xFF59A83D),
                  valueStyle: AppTextStyles.resolve(
                    AppTextRole.metricLarge,
                    weight: AppTextWeight.bold,
                  ).copyWith(fontFamily: 'Roboto', fontSize: 38.w, height: 1.05, letterSpacing: 0, color: colors.textPrimary, fontFeatures: const [FontFeature.tabularFigures()]),
                ),
              ),
            ],
          ),
          Gap.h14,
          Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(horizontal: 13.w, vertical: 12.h),
            decoration: BoxDecoration(color: isDark ? colors.cardBackground : colors.lavender.withValues(alpha: 0.09), borderRadius: BorderRadius.circular(18.w)),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(AppIcons.barChartRounded, size: 24.w, color: isDark ? const Color(0xFF9BAEFF) : const Color(0xFF2455D6)),
                Gap.w10,
                Expanded(
                  child: Text(
                    notes.join(' '),
                    style: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.semibold, height: 1.4).copyWith(color: colors.textPrimary),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FoodPatternMetric extends StatelessWidget {
  const _FoodPatternMetric({required this.icon, required this.value, required this.title, required this.caption, required this.iconColor, required this.valueStyle});

  final IconData icon;
  final String value;
  final String title;
  final String caption;
  final Color iconColor;
  final TextStyle valueStyle;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Container(
        width: 42.w,
        height: 42.w,
        decoration: BoxDecoration(color: iconColor.withValues(alpha: 0.12), shape: BoxShape.circle),
        alignment: Alignment.center,
        child: Icon(icon, size: 22.w, color: iconColor),
      ),
      Gap.h3,
      Text(value, style: valueStyle),
      Gap.h3,
      Text(
        title,
        textAlign: TextAlign.center,
        style: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.semibold).copyWith(color: context.appColorScheme.textPrimary),
      ),
      if (caption.isNotEmpty)
        Text(
          caption,
          textAlign: TextAlign.center,
          style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.semibold).copyWith(color: context.appColorScheme.textSecondary),
        ),
    ],
  );
}

String _foodCountSentence(String label, int count, int total) {
  final description = label == 'Protein' ? 'protein' : 'a fiber-rich food';
  if (count == 0) return 'No confirmed meal included $description.';
  return '$count of your $total confirmed meals included $description.';
}

class _PatternMetricDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
    width: 1,
    height: 82.h,
    margin: EdgeInsets.symmetric(horizontal: 8.w),
    color: context.appColorScheme.border,
  );
}

class _PatternMetric extends StatelessWidget {
  const _PatternMetric({required this.title, required this.caption, this.value, this.valueStyle, this.icon, this.iconColor, this.asset});

  final String title;
  final String caption;
  final String? value;
  final TextStyle? valueStyle;
  final IconData? icon;
  final Color? iconColor;
  final String? asset;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      SizedBox(
        height: 46.h,
        child: Center(
          child: value != null
              ? Text(value!, style: valueStyle ?? AppTextStyles.resolve(AppTextRole.titleLarge, weight: AppTextWeight.heavy))
              : asset != null
              ? Image.asset(asset!, width: 38.w, height: 38.w, fit: BoxFit.contain)
              : Icon(icon, size: 38.w, color: iconColor),
        ),
      ),
      Gap.h4,
      Text(
        title,
        textAlign: TextAlign.center,
        style: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.semibold).copyWith(color: context.appColorScheme.textPrimary),
      ),
      Text(
        caption,
        textAlign: TextAlign.center,
        style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.semibold).copyWith(color: context.appColorScheme.textSecondary),
      ),
    ],
  );
}

class _InsightExplanationCards extends StatefulWidget {
  const _InsightExplanationCards({
    required this.sourceInsight,
    required this.sourceFoodName,
    required this.pattern,
    required this.whyFallback,
    required this.whyVisual,
    required this.patternCard,
    required this.foodPattern,
    required this.foodSuggestions,
  });

  final AIInsight? sourceInsight;
  final String sourceFoodName;
  final BodyPattern? pattern;
  final String whyFallback;
  final InsightPatternVisual whyVisual;
  final Widget patternCard;
  final FoodPatternSummary? foodPattern;
  final List<FoodToTryInstead> foodSuggestions;

  @override
  State<_InsightExplanationCards> createState() => _InsightExplanationCardsState();
}

class _InsightExplanationCardsState extends State<_InsightExplanationCards> {
  PatternDetailExplanation? _explanation;
  bool _requestStarted = false;
  bool _isGenerating = false;
  bool _quotaExceeded = false;
  bool _generationFailed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadCachedOrGenerate();
  }

  @override
  void didUpdateWidget(covariant _InsightExplanationCards oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldFingerprint = oldWidget.pattern == null ? null : PatternDetailEvidence.fingerprintFor(oldWidget.pattern!);
    final newFingerprint = widget.pattern == null ? null : PatternDetailEvidence.fingerprintFor(widget.pattern!);
    if (oldFingerprint != newFingerprint || oldWidget.sourceInsight?.uid != widget.sourceInsight?.uid || oldWidget.sourceInsight?.periodTo != widget.sourceInsight?.periodTo) {
      _explanation = null;
      _requestStarted = false;
      _isGenerating = false;
      _quotaExceeded = false;
      _generationFailed = false;
    }
    _loadCachedOrGenerate();
  }

  void _loadCachedOrGenerate() {
    final sourceInsight = widget.sourceInsight;
    if (sourceInsight == null) return;

    if (_requestStarted ||
        sourceInsight.firestoreId != 'rule_based_latest' ||
        sourceInsight.uid?.isNotEmpty != true ||
        sourceInsight.periodTo == null ||
        sourceInsight.origin != AIInsight.originRuleBased) {
      return;
    }

    final foodPattern = widget.foodPattern;
    if (foodPattern != null) {
      _requestStarted = true;
      _isGenerating = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _generateForFoodPattern(foodPattern, sourceInsight));
      return;
    }

    final pattern = widget.pattern;
    if (pattern == null || !PatternDetailEvidence.canExplain(pattern)) return;

    _requestStarted = true;
    _isGenerating = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _generate(pattern, sourceInsight));
  }

  Future<void> _generateForFoodPattern(FoodPatternSummary foodPattern, AIInsight sourceInsight) async {
    if (!mounted) return;
    final expectedUid = sourceInsight.uid;
    final expectedPeriod = sourceInsight.periodTo;
    PatternDetailExplanation? explanation;
    try {
      explanation = await context.read<InsightsNotifier>().generateFoodPatternExplanation(sourceInsight, foodPattern);
    } catch (error) {
      if (!mounted || widget.foodPattern == null || widget.sourceInsight?.uid != expectedUid || widget.sourceInsight?.periodTo != expectedPeriod) {
        return;
      }
      setState(() {
        _isGenerating = false;
        _quotaExceeded = error is AiQuotaExceededException;
        _generationFailed = error is! AiQuotaExceededException;
      });
      return;
    }
    if (!mounted || widget.foodPattern == null || widget.sourceInsight?.uid != expectedUid || widget.sourceInsight?.periodTo != expectedPeriod) {
      return;
    }
    setState(() {
      _explanation = explanation;
      _isGenerating = false;
      _generationFailed = false;
    });
  }

  Future<void> _generate(BodyPattern pattern, AIInsight sourceInsight) async {
    if (!mounted) return;
    final expectedFingerprint = PatternDetailEvidence.fingerprintFor(pattern);
    final expectedUid = sourceInsight.uid;
    final expectedPeriod = sourceInsight.periodTo;
    PatternDetailExplanation? explanation;
    try {
      explanation = await context.read<InsightsNotifier>().generatePatternDetailExplanation(sourceInsight, pattern);
    } catch (error) {
      if (!mounted ||
          widget.pattern == null ||
          PatternDetailEvidence.fingerprintFor(widget.pattern!) != expectedFingerprint ||
          widget.sourceInsight?.uid != expectedUid ||
          widget.sourceInsight?.periodTo != expectedPeriod) {
        return;
      }
      setState(() {
        _isGenerating = false;
        _quotaExceeded = error is AiQuotaExceededException;
        _generationFailed = error is! AiQuotaExceededException;
      });
      return;
    }
    if (!mounted ||
        widget.pattern == null ||
        PatternDetailEvidence.fingerprintFor(widget.pattern!) != expectedFingerprint ||
        widget.sourceInsight?.uid != expectedUid ||
        widget.sourceInsight?.periodTo != expectedPeriod) {
      return;
    }
    setState(() {
      _explanation = explanation;
      _isGenerating = false;
      _generationFailed = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isLoadingExplanation = _isGenerating && _explanation == null;
    final foodSuggestions = widget.foodPattern == null ? (_explanation?.foodsToTryInstead ?? const <FoodToTryInstead>[]) : widget.foodSuggestions;
    final accent = isDark ? Color.lerp(widget.whyVisual.accent, Colors.white, 0.28)! : widget.whyVisual.accent;
    final background = isDark ? _detailTint(colors.elevatedSurface, widget.whyVisual.accent) : widget.whyVisual.background;
    return Column(
      children: [
        _NoticingDetailInfoCard(
          title: 'Why this matters',
          body: _explanation?.whyItMatters ?? widget.whyFallback,
          patternAsset: widget.whyVisual.iconAsset,
          background: background,
          accent: accent,
          isBodyShimmer: isLoadingExplanation,
        ),
        Gap.h12,
        widget.patternCard,
        if (_quotaExceeded) ...[
          Gap.h12,
          const InsightAiQuotaNotice(),
        ] else if (_generationFailed) ...[
          Gap.h12,
          GutOfflineErrorCard(
            title: 'AI Insight Explanation Offline',
            subtitle: 'Connect to the internet to generate detailed AI analysis for this pattern.',
            onRetry: () {
              setState(() {
                _requestStarted = false;
                _generationFailed = false;
                _quotaExceeded = false;
              });
              _loadCachedOrGenerate();
            },
          ),
        ],
        if (foodSuggestions.isNotEmpty) ...[
          Gap.h12,
          _FoodsToTryInsteadCard(items: foodSuggestions, sourceFoodName: widget.foodPattern == null ? widget.sourceFoodName : ''),
        ] else if (widget.foodPattern != null) ...[
          Gap.h12,
          const _GreatVarietyCard(),
        ],
        if (isLoadingExplanation && widget.foodPattern == null) ...[Gap.h12, const _FoodsToTryInsteadCard.shimmer()],
        if (widget.foodPattern == null && _explanation?.tipsForYou.isNotEmpty == true) ...[Gap.h12, _TipsForYouCard(items: _explanation!.tipsForYou, patternVisual: widget.whyVisual)],
        if (isLoadingExplanation && widget.foodPattern == null) ...[Gap.h12, const _TipsForYouCard.shimmer()],
      ],
    );
  }
}

class _GreatVarietyCard extends StatelessWidget {
  const _GreatVarietyCard();

  @override
  Widget build(BuildContext context) {
    final colors = context.appColorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: isDark ? colors.elevatedSurface : colors.surfaceSubtle,
        borderRadius: BorderRadius.circular(22.w),
        border: Border.all(color: colors.success.withAlpha(70), width: 1.w),
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(10.w),
            decoration: BoxDecoration(color: colors.success.withAlpha(25), shape: BoxShape.circle),
            child: Icon(AppIcons.stars, color: colors.success, size: 24.w),
          ),
          Gap.w12,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(AppStrings.greatMacroVariety, style: context.bodyBold.copyWith(color: colors.textPrimary)),
                Gap.h4,
                Text(
                  'Your recent meal logs cover a rich mix of protein and fiber sources. Keep up the excellent gut diversity!',
                  style: context.caption.copyWith(color: colors.textSecondary, height: 1.35),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FoodsToTryInsteadCard extends StatelessWidget {
  const _FoodsToTryInsteadCard({required this.items, required this.sourceFoodName}) : _isShimmer = false;

  const _FoodsToTryInsteadCard.shimmer() : items = const [], sourceFoodName = '', _isShimmer = true;

  final List<FoodToTryInstead> items;
  final String sourceFoodName;
  final bool _isShimmer;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final shimmerColors = _insightDetailShimmerColors(isDark);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: colors.cardBackground,
        borderRadius: BorderRadius.circular(22.w),
        border: Border.all(color: isDark ? colors.border : Colors.white, width: 1.w),
        boxShadow: isDark ? const [] : [BoxShadow(color: const Color(0xFF17171B).withValues(alpha: 0.04), blurRadius: 14.w, offset: Offset(0, 4.w))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Foods to try instead',
            style: AppTextStyles.resolve(AppTextRole.titleSmall, weight: AppTextWeight.bold).copyWith(color: colors.textPrimary),
          ),
          Gap.h10,
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var index = 0; index < (_isShimmer ? 3 : items.length); index++) ...[
                if (index > 0) Gap.w6,
                Expanded(
                  child: _isShimmer
                      ? _FoodTryInsteadTileShimmer(baseColor: shimmerColors.base, highlightColor: shimmerColors.highlight)
                      : _FoodTryInsteadTile(item: items[index], sourceFoodName: sourceFoodName),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _FoodTryInsteadTileShimmer extends StatelessWidget {
  const _FoodTryInsteadTileShimmer({required this.baseColor, required this.highlightColor});

  final Color baseColor;
  final Color highlightColor;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Shimmer.fromColors(
      baseColor: baseColor,
      highlightColor: highlightColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12.w),
            child: AspectRatio(
              aspectRatio: 1.55,
              child: _InsightDetailSkeletonBlock(height: 72.h, radius: 12.w),
            ),
          ),
          Gap.h5,
          FractionallySizedBox(widthFactor: 0.82, child: _InsightDetailSkeletonBlock(height: 9.w)),
          Gap.h5,
          FractionallySizedBox(widthFactor: 0.68, child: _InsightDetailSkeletonBlock(height: 8.w)),
        ],
      ),
    ),
  );
}

class _FoodTryInsteadTile extends StatelessWidget {
  const _FoodTryInsteadTile({required this.item, required this.sourceFoodName});

  final FoodToTryInstead item;
  final String sourceFoodName;

  @override
  Widget build(BuildContext context) {
    final name = item.name.trim();
    final description = item.description.trim();
    final alternative = SwapAlternative(foodId: name, name: name, imageKeyword: name, reason: description.isEmpty ? null : description, benefitTags: description.isEmpty ? const [] : [description]);

    void openDetails() {
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => SwapDetailScreen(alternative: alternative, sourceFoodName: sourceFoodName.trim()),
        ),
      );
    }

    return Semantics(
      button: true,
      label: 'View $name details',
      onTap: openDetails,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12.w),
        child: InkWell(
          onTap: openDetails,
          borderRadius: BorderRadius.circular(12.w),
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 2.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12.w),
                  child: AspectRatio(
                    aspectRatio: 1.55,
                    child: DynamicFoodImage(
                      keyword: name,
                      fit: BoxFit.cover,
                      placeholder: ColoredBox(color: context.appColorScheme.surfaceSubtle),
                      errorWidget: ColoredBox(color: context.appColorScheme.surfaceSubtle),
                    ),
                  ),
                ),
                Gap.h5,
                Text(
                  item.name,
                  style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold).copyWith(color: context.appColorScheme.textPrimary),
                ),
                Text(
                  item.description,
                  style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.semibold).copyWith(color: context.appColorScheme.textSecondary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TipsForYouCard extends StatelessWidget {
  const _TipsForYouCard({required this.items, this.patternVisual}) : _isShimmer = false;

  const _TipsForYouCard.shimmer() : items = const [], patternVisual = null, _isShimmer = true;

  final List<PatternTip> items;
  final InsightPatternVisual? patternVisual;
  final bool _isShimmer;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final shimmerColors = _insightDetailShimmerColors(isDark);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: colors.cardBackground,
        borderRadius: BorderRadius.circular(22.w),
        border: Border.all(color: isDark ? colors.border : Colors.white, width: 1.w),
        boxShadow: isDark ? const [] : [BoxShadow(color: const Color(0xFF17171B).withValues(alpha: 0.04), blurRadius: 14.w, offset: Offset(0, 4.w))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tips for you',
            style: AppTextStyles.resolve(AppTextRole.titleSmall, weight: AppTextWeight.bold).copyWith(color: colors.textPrimary),
          ),
          Gap.h8,
          for (var index = 0; index < (_isShimmer ? 3 : items.length); index++) ...[
            if (index > 0) Gap.h5,
            if (_isShimmer) _PatternTipRowShimmer(baseColor: shimmerColors.base, highlightColor: shimmerColors.highlight) else _PatternTipRow(item: items[index], patternVisual: patternVisual),
          ],
        ],
      ),
    );
  }
}

class _PatternTipRowShimmer extends StatelessWidget {
  const _PatternTipRowShimmer({required this.baseColor, required this.highlightColor});

  final Color baseColor;
  final Color highlightColor;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Shimmer.fromColors(
      baseColor: baseColor,
      highlightColor: highlightColor,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 9.w),
        child: Row(
          children: [
            Container(
              width: 40.w,
              height: 40.w,
              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
            ),
            Gap.w10,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FractionallySizedBox(widthFactor: 0.56, child: _InsightDetailSkeletonBlock(height: 10.w)),
                  Gap.h6,
                  FractionallySizedBox(widthFactor: 0.96, child: _InsightDetailSkeletonBlock(height: 8.w)),
                  Gap.h4,
                  FractionallySizedBox(widthFactor: 0.72, child: _InsightDetailSkeletonBlock(height: 8.w)),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _PatternTipRow extends StatelessWidget {
  const _PatternTipRow({required this.item, this.patternVisual});

  final PatternTip item;
  final InsightPatternVisual? patternVisual;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColorScheme;
    final visual = _tipVisualFor(item);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = patternVisual?.accent ?? (isDark ? visual.darkAccent : visual.accent);
    final background = patternVisual?.background ?? (isDark ? _detailTint(colors.elevatedSurface, visual.darkAccent) : visual.background);

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 0.w, vertical: 9.w),
      decoration: BoxDecoration(color: colors.cardBackground, borderRadius: BorderRadius.circular(16.w)),
      child: Row(
        children: [
          Container(
            width: 40.w,
            height: 40.w,
            decoration: BoxDecoration(color: background, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Icon(visual.icon, size: 21.w, color: accent),
          ),
          Gap.w10,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.bold).copyWith(color: colors.textPrimary),
                ),
                Text(
                  item.description,
                  style: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.semibold).copyWith(color: colors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

({IconData icon, Color accent, Color darkAccent, Color background}) _tipVisualFor(PatternTip tip) {
  final content = '${tip.title} ${tip.description}'.toLowerCase();
  if (RegExp('portion|serving|amount|size').hasMatch(content)) {
    return (icon: AppIcons.scalesFill, accent: const Color(0xFFE98513), darkAccent: const Color(0xFFFFC45C), background: const Color(0xFFFFF0CC));
  }
  if (RegExp('timing|time of day|schedule|morning|evening').hasMatch(content)) {
    return (icon: AppIcons.clockFill, accent: const Color(0xFF2385F3), darkAccent: const Color(0xFF75BCFF), background: const Color(0xFFE1F0FF));
  }
  if (RegExp('prepar|cook|soak|toast|roast|bake|grill').hasMatch(content)) {
    return (icon: AppIcons.cookingPotFill, accent: const Color(0xFF16A36A), darkAccent: const Color(0xFF66D5A3), background: const Color(0xFFE1F5EB));
  }
  if (RegExp('hydrat|water|fluid|drink').hasMatch(content)) {
    return (icon: AppIcons.dropFill, accent: const Color(0xFF168FDA), darkAccent: const Color(0xFF74B9F6), background: const Color(0xFFE2F3FC));
  }
  if (RegExp('sleep|rest|bedtime').hasMatch(content)) {
    return (icon: AppIcons.moonStarsFill, accent: const Color(0xFF7356DB), darkAccent: const Color(0xFFB4A8FF), background: const Color(0xFFEAE5FF));
  }
  if (RegExp('protein|muscle|strength').hasMatch(content)) {
    return (icon: AppIcons.barbellFill, accent: const Color(0xFFF0446A), darkAccent: const Color(0xFFFF8FA6), background: const Color(0xFFFFE3EA));
  }
  if (RegExp('energy|active|movement').hasMatch(content)) {
    return (icon: AppIcons.lightningFill, accent: const Color(0xFFE9A400), darkAccent: const Color(0xFFFFD166), background: const Color(0xFFFFF0C2));
  }
  if (RegExp('fiber|fibre|digest|gut|plant|vegetable|whole grain').hasMatch(content)) {
    return (icon: AppIcons.leafFill, accent: const Color(0xFF16A34A), darkAccent: const Color(0xFF66D5A3), background: const Color(0xFFDDF5E7));
  }
  if (RegExp('meal|plate|food|balance|combine|pair').hasMatch(content)) {
    return (icon: AppIcons.bowlFoodFill, accent: const Color(0xFF7C3AED), darkAccent: const Color(0xFFB4A0FF), background: const Color(0xFFEDE8FF));
  }
  return (icon: AppIcons.lightbulbFill, accent: const Color(0xFFE98513), darkAccent: const Color(0xFFFFC45C), background: const Color(0xFFFFF0CC));
}

class _NoticingDetailInfoCard extends StatelessWidget {
  const _NoticingDetailInfoCard({required this.title, required this.body, required this.patternAsset, required this.background, required this.accent, this.isBodyShimmer = false});

  final String title;
  final String body;
  final String patternAsset;
  final Color background;
  final Color accent;
  final bool isBodyShimmer;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = context.appColorScheme;
    final shimmerColors = _insightDetailShimmerColors(isDark);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(24.w),
        border: Border.all(color: isDark ? colors.border : Colors.white, width: 1.2.w),
        boxShadow: isDark ? const [] : [BoxShadow(color: accent.withValues(alpha: 0.09), blurRadius: 18.w, offset: Offset(0, 6.w))],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Image.asset(patternAsset, width: 40.w, height: 40.w, fit: BoxFit.contain, excludeFromSemantics: true),
          Gap.w14,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyles.resolve(AppTextRole.titleSmall, weight: AppTextWeight.bold).copyWith(color: colors.textPrimary),
                ),
                Gap.h2,
                if (isBodyShimmer)
                  ExcludeSemantics(
                    child: Shimmer.fromColors(
                      baseColor: shimmerColors.base,
                      highlightColor: shimmerColors.highlight,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _InsightDetailSkeletonBlock(height: 10.w),
                          Gap.h6,
                          FractionallySizedBox(widthFactor: 0.92, child: _InsightDetailSkeletonBlock(height: 10.w)),
                          Gap.h6,
                          FractionallySizedBox(widthFactor: 0.68, child: _InsightDetailSkeletonBlock(height: 10.w)),
                        ],
                      ),
                    ),
                  )
                else
                  Text(
                    body,
                    style: AppTextStyles.resolve(AppTextRole.body, weight: AppTextWeight.semibold, height: 1.4).copyWith(color: colors.textSecondary),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

({Color base, Color highlight}) _insightDetailShimmerColors(bool isDark) =>
    isDark ? (base: const Color(0xFF34353D), highlight: const Color(0xFF50515A)) : (base: const Color(0xFFE8E6EC), highlight: const Color(0xFFFCFBFE));

class _InsightDetailSkeletonBlock extends StatelessWidget {
  const _InsightDetailSkeletonBlock({required this.height, this.radius = 100}) : width = double.infinity;

  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(radius)),
  );
}

Color _detailTint(Color surface, Color accent) => Color.alphaBlend(accent.withValues(alpha: 0.16), surface);

/// Motion Helper: Micro press scale effect for interactive buttons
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

class _InsightFood {
  const _InsightFood({required this.name, this.imageUrl, this.observationCount});

  final String name;
  final String? imageUrl;
  final int? observationCount;
}

/// Picks a full descriptive sentence for the hero. One-word values such as
/// "Satiety" are skipped in favour of a sentence built from the pattern.
String _noticingSubtitle(InsightSummary insight, BodyPattern? pattern, FoodImpact? impact, String? food, String? symptom) {
  bool isDescriptive(String text) => text.trim().split(RegExp(r'\s+')).length >= 4;

  final candidates = <String>[
    if (_hasText(pattern?.description)) _plainSentencePart(pattern!.description),
    if (_hasText(insight.description)) _plainSentencePart(insight.description),
    if (_hasText(insight.observation)) _plainSentencePart(insight.observation),
  ];
  final descriptive = candidates.where(isDescriptive).firstOrNull;
  if (descriptive != null) return descriptive;

  if (impact != null) return _foodImpactObservation(impact);
  if (_hasText(pattern?.reaction) && _hasText(food)) {
    final reaction = _plainSentencePart(pattern!.reaction);
    final reactionAlreadyNamesFood = _normalize(reaction).contains(_normalize(food!));
    return 'We noticed you reported ${_lowerFirst(reaction)}${reactionAlreadyNamesFood ? '' : ' after $food'}.';
  }
  if (_hasText(food) && _hasText(symptom)) {
    return 'We noticed you reported ${_lowerFirst(_plainSentencePart(symptom!))} after $food.';
  }
  if (candidates.isNotEmpty) return candidates.first;
  return 'A personal observation from your recent food and symptom logs.';
}

String _noticingHeadline(InsightSummary insight, BodyPattern? pattern) {
  final categoryTitle = pattern == null ? null : insightPatternCategoryTitle(pattern.type);
  if (categoryTitle != null) return categoryTitle;

  final fallback = insightPatternTitle(type: pattern?.type ?? insight.domain ?? insight.type, reaction: pattern?.reaction);
  final headline = InsightValues.text(insight.title, fallback: fallback);
  return const {'insight', 'pattern', 'food observation'}.contains(_normalize(headline)) ? fallback : headline;
}

String _noticingWhyCopy(BodyPattern? pattern, FoodImpact? impact, int? count, String? food, String? symptom) {
  if (_hasText(pattern?.reaction) && _hasText(food)) {
    final response = _lowerFirst(_plainSentencePart(pattern!.reaction));
    final countCopy = count == null ? '' : ' You logged it ${count == 1 ? 'once' : '$count times'}.';
    final relation = _normalize(response).contains(_normalize(food!)) ? '' : ' with meals containing $food';
    return 'Your logs connect $response$relation.$countCopy This is an observation, not proof of cause.';
  }
  if (impact != null) {
    return '${_foodImpactObservation(impact)} More entries can show whether this experience repeats.';
  }
  if (_hasText(pattern?.description)) return '${_plainSentencePart(pattern!.description)} This is an observation from your logs, not a diagnosis.';
  if (_hasText(food) && _hasText(symptom)) {
    return 'Your logs connect ${_lowerFirst(_plainSentencePart(symptom!))} with meals containing $food. This is an observation, not proof of cause.';
  }
  return 'This detail comes from your recent logs. More meal and symptom entries can help show whether it repeats.';
}

String _plainSentencePart(String? value, {String fallback = 'Your food and symptom pattern'}) {
  if (!_hasText(value)) return fallback;
  final text = value!.replaceAll(RegExp(r'\s+'), ' ').trim();
  final first = text.split(RegExp('[.!?]')).first.trim();
  return first.isEmpty ? fallback : first;
}

String _lowerFirst(String value) => value.isEmpty ? value : '${value[0].toLowerCase()}${value.substring(1)}';

String _foodImpactObservation(FoodImpact impact) {
  final effect = _plainSentencePart(impact.effect, fallback: 'A response was logged');
  final food = impact.food.trim();
  if (_normalize(effect).contains(_normalize(food))) return '$effect.';
  final report = _impactResponseFragment(effect);
  return 'You reported ${_lowerFirst(report)} after $food.';
}

String _impactResponseFragment(String effect) {
  final fragment = effect.replaceFirst(RegExp(r'^(you reported|you noted)\s+', caseSensitive: false), '').replaceFirst(RegExp(r'\s+after\s+(this|the)\s+food$', caseSensitive: false), '').trim();
  return fragment.isEmpty ? 'a response' : fragment;
}

FoodImpact? _relatedFoodImpact(InsightSummary summary, AIInsight? insight) {
  if (insight == null) return null;
  final foods = summary.involvedFoods.map(_normalize).where((value) => value.isNotEmpty).toSet();
  final title = _normalize(summary.title);
  final effect = _normalize(summary.observation ?? '');
  return insight.foodImpacts.where((impact) {
    final food = _normalize(impact.food);
    final impactEffect = _normalize(impact.effect);
    return (foods.isNotEmpty && foods.contains(food)) || (title.isNotEmpty && title == food) || (effect.isNotEmpty && effect == impactEffect);
  }).firstOrNull;
}

int? _foodImpactCount(String food, AIInsight? insight) {
  final key = _normalize(food);
  if (key.isEmpty || insight == null) return null;
  final count = insight.foodImpacts.where((impact) => _normalize(impact.food) == key).length;
  return count > 0 ? count : null;
}

BodyPattern? _relatedPattern(InsightSummary summary, List<BodyPattern> primary, List<BodyPattern> secondary) {
  final candidates = <BodyPattern>[];
  final seen = <String>{};
  for (final pattern in [...primary, ...secondary]) {
    final key = '${pattern.type.toLowerCase()}:${pattern.trigger.toLowerCase()}';
    if (seen.add(key)) candidates.add(pattern);
  }
  if (_hasText(summary.id)) {
    final exact = candidates.where((pattern) => pattern.id == summary.id).firstOrNull;
    if (exact != null) return exact;
  }
  final foods = summary.involvedFoods.map(_normalize).where((value) => value.isNotEmpty).toSet();
  final title = _normalize(summary.title);
  final matches = candidates.where((pattern) {
    final patternFoods = [...pattern.involvedFoods, pattern.trigger].map(_normalize).where((value) => value.isNotEmpty);
    return patternFoods.any((food) => foods.contains(food) || (title.isNotEmpty && title.contains(food)));
  }).toList();
  final domain = _normalize(summary.domain ?? summary.type);
  return matches.where((pattern) => _normalize(pattern.type) == domain).firstOrNull ?? matches.firstOrNull;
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

bool _matchesFood(String mealName, String key) {
  final meal = _normalize(mealName);
  return key.isNotEmpty && meal.isNotEmpty && (meal == key || meal.contains(key) || key.contains(meal));
}

String _normalize(String value) => value.trim().toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), ' ').trim();

bool _hasText(String? value) {
  final normalized = value?.trim().toLowerCase();
  return normalized != null && normalized.isNotEmpty && !const {'null', 'undefined', 'n/a', 'not available', '—'}.contains(normalized);
}
