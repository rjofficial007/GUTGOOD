import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/router/app_routes.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/utils/image_utils.dart';
import 'package:gutgood/core/utils/insight_values.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/features/insights/presentation/widgets/genz_gut_score_card.dart';
import 'package:gutgood/features/insights/presentation/widgets/gutgood_score_instagram_share.dart';
import 'package:gutgood/features/insights/presentation/widgets/score_data_resolver.dart';
import 'package:gutgood/features/profile/presentation/providers/profile_provider.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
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
          child: Column(
            children: [
              const _GutScoreCardSkeleton(),
              Gap.h20,
              const _InsightsSectionsSkeleton(),
            ],
          ),
        ),
      ),
    ),
  );
}

class _GutScoreCardSkeleton extends StatelessWidget {
  const _GutScoreCardSkeleton();

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: EdgeInsets.all(20.w),
    decoration: BoxDecoration(
      color: const Color(0xFF1747E8),
      borderRadius: BorderRadius.circular(28.w),
    ),
    child: _InsightsShimmer(
      baseColor: const Color(0xFF7185FF),
      highlightColor: const Color(0xFFA9B6FF),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _InsightsPlaceholder(width: 122.w, height: 12.w),
          Gap.h10,
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _InsightsPlaceholder(width: 108.w, height: 58.w, radius: 10.w),
                    Gap.h8,
                    _InsightsPlaceholder(width: 104.w, height: 26.w, radius: 100.w),
                  ],
                ),
              ),
              Gap.w14,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _InsightsPlaceholder(width: 112.w, height: 13.w, radius: 6.w),
                    Gap.h8,
                    _InsightsPlaceholder(width: double.infinity, height: 12.w, radius: 6.w),
                    Gap.h6,
                    _InsightsPlaceholder(width: 92.w, height: 12.w, radius: 6.w),
                  ],
                ),
              ),
            ],
          ),
          Gap.h20,
          Row(
            children: [
              Expanded(flex: 6, child: _InsightsPlaceholder(height: 42.w, radius: 100.w)),
              Gap.w8,
              Expanded(flex: 3, child: _InsightsPlaceholder(height: 42.w, radius: 100.w)),
            ],
          ),
        ],
      ),
    ),
  );
}

class _InsightsSectionsSkeleton extends StatelessWidget {
  const _InsightsSectionsSkeleton();

  @override
  Widget build(BuildContext context) {
    const tileColors = [Color(0xFFFFEAF0), Color(0xFFFFF2DF), Color(0xFFF0EBFF)];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [_InsightsPlaceholder(width: 184.w, height: 24.w), _InsightsPlaceholder(width: 78.w, height: 28.w, radius: 100.w)],
        ),
        Gap.h12,
        Row(
          children: [
            for (var index = 0; index < 3; index++) ...[
              Expanded(
                child: Container(
                  height: 186.w,
                  padding: EdgeInsets.all(12.w),
                  decoration: BoxDecoration(color: tileColors[index], borderRadius: BorderRadius.circular(22.w)),
                  child: _InsightsShimmer(
                    baseColor: const Color(0xFFE7E4EC),
                    highlightColor: const Color(0xFFFAF9FC),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _InsightsPlaceholder(width: 28.w, height: 28.w, radius: 14.w),
                        Gap.h12,
                        _InsightsPlaceholder(width: double.infinity, height: 13.w, radius: 6.w),
                        Gap.h6,
                        _InsightsPlaceholder(width: 54.w, height: 13.w, radius: 6.w),
                        Gap.h10,
                        _InsightsPlaceholder(width: double.infinity, height: 11.w, radius: 5.w),
                        Gap.h6,
                        _InsightsPlaceholder(width: double.infinity, height: 11.w, radius: 5.w),
                      ],
                    ),
                  ),
                ),
              ),
              if (index < 2) Gap.w8,
            ],
          ],
        ),
        Gap.h20,
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [_InsightsPlaceholder(width: 154.w, height: 24.w), _InsightsPlaceholder(width: 78.w, height: 28.w, radius: 100.w)],
        ),
        Gap.h12,
        Container(
          height: 126.w,
          padding: EdgeInsets.all(8.w),
          decoration: BoxDecoration(color: const Color(0xFFF1EEFF), borderRadius: BorderRadius.circular(22.w)),
          child: _InsightsShimmer(
            baseColor: const Color(0xFFE0D9FA),
            highlightColor: const Color(0xFFF8F6FF),
            child: Row(children: [Expanded(child: _InsightsPlaceholder(height: 110.w, radius: 17.w)), SizedBox(width: 24.w), Expanded(child: _InsightsPlaceholder(height: 110.w, radius: 17.w))]),
          ),
        ),
      ],
    );
  }
}

class _InsightsShimmer extends StatelessWidget {
  const _InsightsShimmer({
    required this.child,
    required this.baseColor,
    required this.highlightColor,
  });

  final Widget child;
  final Color baseColor;
  final Color highlightColor;

  @override
  Widget build(BuildContext context) => Shimmer.fromColors(
    baseColor: baseColor,
    highlightColor: highlightColor,
    period: const Duration(milliseconds: 1400),
    child: child,
  );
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
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(radius)),
  );
}

/// The Insights page feed built with full GenZ UI/UX cards and smooth motion effects.
class InsightsHomeFeed extends StatelessWidget {
  const InsightsHomeFeed({super.key, required this.data, required this.patterns, required this.series, this.swapRecommendations = const [], this.isLoadingSwaps = false});

  final AIInsight data;
  final List<BodyPattern> patterns;
  final List<double> series;
  final List<FoodSwap> swapRecommendations;
  final bool isLoadingSwaps;

  @override
  Widget build(BuildContext context) {
    final scoreRecord = ScoreDataResolver.resolveRecord(context);
    final score = ScoreDataResolver.resolveScore(context, data);
    final hasScore = ScoreDataResolver.hasScore(context, data);
    final profile = Provider.of<ProfileNotifier?>(context)?.profile;
    final chartValues = scoreRecord?.dailyScores.isNotEmpty == true ? scoreRecord!.dailyScores.map((value) => value.toDouble()).toList() : series;
    final tagResult = ScoreDataResolver.resolveTag(hasScore: hasScore, scoreRecord: scoreRecord, series: series);
    final noticingItems = _resolveNoticingItems(data, patterns);
    final swapPairs = _resolveSwapPairs(data, recommendations: swapRecommendations);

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
              weeklyScores: chartValues,
              onWhyTap: () => context.push(AppRoutes.scoreBreakdown, extra: data),
            ),
          ),
          Gap.h16,
          _GenzStaggeredEntrance(
            index: 2,
            child: _CycleSyncCard(
              enabled: profile?.cycleSyncEnabled ?? false,
              phase: profile?.cyclePhase,
              onTap: () {
                if (profile?.cycleSyncEnabled == true) {
                  context.push(AppRoutes.cycleSyncDetails, extra: profile?.cyclePhase);
                } else {
                  context.go(AppRoutes.profile);
                }
              },
            ),
          ),
          if (noticingItems.isNotEmpty) ...[
            Gap.h24,
            _GenzStaggeredEntrance(
              index: 3,
              child: _NoticingSection(items: noticingItems),
            ),
          ],
          if (swapPairs.isNotEmpty || isLoadingSwaps) Gap.h24,
          _GenzStaggeredEntrance(
            index: 4,
            child: _BetterSwapsSection(pairs: swapPairs, isLoading: isLoadingSwaps),
          ),
          Gap.h20,
          Center(
            child: Text(
              'just vibes from your logs. not medical advice.',
              style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold).copyWith(color: context.appColorScheme.textMuted),
            ),
          ),
        ]),
      ),
    );
  }
}

class _CycleSyncCard extends StatelessWidget {
  const _CycleSyncCard({required this.enabled, required this.phase, required this.onTap});

  final bool enabled;
  final String? phase;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final phaseLabel = phase?.trim() ?? '';

    return _GenzPressScale(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.w),
        decoration: BoxDecoration(
          color: const Color(0xFFFFEFF4),
          borderRadius: BorderRadius.circular(21.w),
        ),
        child: Row(
          children: [
            Container(
              width: 44.w,
              height: 44.w,
              decoration: const BoxDecoration(color: Color(0xFFFFDCE8), shape: BoxShape.circle),
              child: Icon(AppIcons.flower, size: 23.w, color: const Color(0xFFE95088)),
            ),
            Gap.w12,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Cycle Sync', style: AppTextStyles.genzSubheading.copyWith(color: const Color(0xFF11111A), fontSize: 15)),
                  if (enabled) ...[
                    Gap.h2,
                    Text(
                      phaseLabel.isNotEmpty ? phaseLabel : 'Choose your cycle phase',
                      style: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.bold).copyWith(color: const Color(0xFFB13D68)),
                    ),
                    Text(
                      phaseLabel.isNotEmpty ? 'Your food guidance for today' : 'Set your phase for today’s guidance',
                      style: AppTextStyles.genzCardDescription.copyWith(color: const Color(0xFF6E6470), fontSize: 12),
                    ),
                  ] else ...[
                    Gap.h2,
                    Text('Set up for cycle-aware food guidance', style: AppTextStyles.genzCardDescription.copyWith(color: const Color(0xFF6E6470), fontSize: 12)),
                  ],
                ],
              ),
            ),
            Gap.w8,
            Icon(LucideIcons.chevronRight, size: 19.w, color: const Color(0xFF11111A)),
          ],
        ),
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
  const _InsightsScoreCard({required this.score, required this.hasScore, required this.tagResult, required this.weeklyScores, required this.onWhyTap});

  final int score;
  final bool hasScore;
  final GutScoreTagResult tagResult;
  final List<double> weeklyScores;
  final VoidCallback onWhyTap;

  @override
  Widget build(BuildContext context) {
    final progressCopy = _scoreProgressCopy(tagResult);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(18.w),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1747E8), Color(0xFF2866F2)],
        ),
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
              Gap.w6,
              GestureDetector(
                onTap: onWhyTap,
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: EdgeInsets.all(3.w),
                  child: Icon(LucideIcons.info, size: 17.w, color: Colors.white.withValues(alpha: 0.92)),
                ),
              ),
            ],
          ),
          Gap.h10,
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                flex: 11,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(hasScore ? '$score' : '—', style: AppTextStyles.genzMetricScoreSecondary.copyWith(fontSize: 76, color: Colors.white)),
                          Padding(
                            padding: EdgeInsetsDirectional.only(start: 2.w, bottom: 7.w),
                            child: Text('/100', style: AppTextStyles.genzMetricDenominator.copyWith(fontSize: 21, color: Colors.white.withValues(alpha: 0.78))),
                          ),
                        ],
                      ),
                    ),
                    Gap.h8,
                    GenzScoreCardSticker(text: tagResult.text, tone: tagResult.tone, angle: -0.02),
                  ],
                ),
              ),
              Gap.w12,
              Expanded(
                flex: 10,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      progressCopy.$1,
                      style: AppTextStyles.resolve(AppTextRole.bodyEmphasis).copyWith(color: Colors.white),
                    ),
                    Gap.h4,
                    Text(
                      progressCopy.$2,
                      style: AppTextStyles.resolve(AppTextRole.bodySmall, height: 1.4).copyWith(color: Colors.white.withValues(alpha: 0.9)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Gap.h18,
          Row(
            children: [
              Expanded(
                flex: 6,
                child: _ScoreActionButton(
                  label: 'Why this score?',
                  icon: LucideIcons.arrowUpRight,
                  background: const Color(0xFFC9FF3B),
                  foreground: const Color(0xFF0B0B12),
                  onTap: onWhyTap,
                ),
              ),
              Gap.w8,
              Expanded(
                flex: 3,
                child: _ScoreActionButton(
                  label: 'Share',
                  icon: LucideIcons.upload,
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
      height: 42.w,
      padding: EdgeInsets.symmetric(horizontal: 9.w),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(100.w)),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 16.w, color: foreground),
          Gap.w5,
          Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.genzButtonLabelSmall.copyWith(color: foreground, fontSize: 12))),
        ],
      ),
    ),
  );
}

(String, String) _scoreProgressCopy(GutScoreTagResult tagResult) {
  final tag = tagResult.text.trim();
  final lowerTag = tag.toLowerCase();
  final changeMatch = RegExp(r'^([+-]?\d+)\s+vs\s+(.+)$', caseSensitive: false).firstMatch(tag);
  final change = changeMatch == null ? null : int.tryParse(changeMatch.group(1)!);

  return switch (true) {
    _ when lowerTag == 'starting baseline' => (
        'This is your starting point.',
        'Keep logging to see how your food choices impact your gut over time.',
      ),
    _ when change != null && change > 0 => (
        'Your score is up $change points.',
        'Keep logging to see which food choices may be supporting your gut score.',
      ),
    _ when change != null && change < 0 => (
        'Your score is down ${change.abs()} points.',
        'Keep logging to spot patterns that may be influencing your gut score.',
      ),
    _ when lowerTag.startsWith('same') => (
        'Your score is holding steady.',
        'Keep logging to build a clearer picture of how your food choices affect your gut over time.',
      ),
    _ => (
        'Your score is taking shape.',
        'Keep logging to build a clearer picture of how your food choices affect your gut over time.',
      ),
  };
}

class _NoticingItem {
  const _NoticingItem({required this.title, required this.description, required this.summary, required this.background, required this.accent, required this.icon});

  final String title;
  final String description;
  final InsightSummary summary;
  final Color background;
  final Color accent;
  final IconData icon;
}

List<_NoticingItem> _resolveNoticingItems(AIInsight data, List<BodyPattern> patterns) {
  final items = <_NoticingItem>[];
  final seen = <String>{};

  void add({required String title, required String description, required InsightSummary summary, required String kind}) {
    final cleanTitle = title.trim();
    if (!_hasDynamicValue(cleanTitle) || !_hasDynamicValue(description)) return;
    final key = cleanTitle.toLowerCase();
    if (!seen.add(key)) return;
    final (background, accent, icon) = _noticingStyle(kind);
    items.add(_NoticingItem(title: cleanTitle, description: description.trim(), summary: summary, background: background, accent: accent, icon: icon));
  }

  for (final pattern in patterns) {
    if (!_hasDynamicValue(pattern.reaction) &&
        !_hasDynamicValue(pattern.trigger) &&
        pattern.involvedFoods.where(_hasDynamicValue).isEmpty &&
        !_hasDynamicValue(pattern.description)) {
      continue;
    }
    final title = _hasDynamicValue(pattern.reaction) ? pattern.reaction : _patternDisplayName(pattern.type);
    final trigger = pattern.trigger.trim();
    final description = _simplePatternDescription(pattern);
    final foods = pattern.involvedFoods.where(_hasDynamicValue).toList();
    if (foods.isEmpty && _hasDynamicValue(trigger)) foods.add(trigger);

    add(
      title: title,
      description: description,
      kind: pattern.type,
      summary: InsightSummary(
        title: title,
        description: _insightText(pattern.description, fallback: description),
        observation: _hasDynamicValue(pattern.reaction) ? pattern.reaction : description,
        type: pattern.type,
        domain: pattern.type,
        involvedFoods: foods,
        strength: pattern.confidence,
        frequency: pattern.frequency > 0 ? pattern.frequency : null,
        evidenceRatio: pattern.evidenceRatio,
        positiveCount: pattern.positiveCount,
        negativeCount: pattern.negativeCount,
      ),
    );
  }

  // If no symptom pattern is available, surface a persisted insight derived
  // from the user's own logs before showing individual food-impact evidence.
  if (items.isEmpty) {
    final observation = _resolveObservation(data, const <BodyPattern>[]);
    if (observation.isPersonalized) {
      add(
        title: observation.title,
        description: _shortNoticingDescription(observation.description, fallback: 'Based on your recent food logs.'),
        kind: observation.pattern?.type ?? observation.insightSummary?.type ?? 'observation',
        summary: observation.insightSummary ?? _summaryFromObservation(observation),
      );
    }
  }

  if (items.length < 3) {
    for (final impact in data.foodImpacts) {
      if (items.length >= 3) break;
      if (!_hasDynamicValue(impact.food) || !_hasDynamicValue(impact.effect)) continue;
      add(
        title: impact.food,
        description: _simpleFoodImpactDescription(impact),
        kind: impact.impactType,
        summary: InsightSummary(title: impact.food, description: impact.effect, type: 'food impact', domain: impact.impactType, involvedFoods: [impact.food]),
      );
    }
  }

  return items.take(5).toList();
}

String _simplePatternDescription(BodyPattern pattern) {
  final trigger = pattern.trigger.trim();
  final frequency = pattern.frequency;
  if (trigger.isNotEmpty && frequency > 0) {
    final count = switch (frequency) {
      1 => 'once',
      2 => 'twice',
      _ => '$frequency times',
    };
    return 'You reported this after $trigger $count.';
  }
  if (trigger.isNotEmpty) return 'Logged after meals containing $trigger.';
  if (frequency > 0) return 'You reported this ${frequency == 1 ? 'once' : '$frequency times'}.';
  return 'Seen in your recent food logs.';
}

String _simpleFoodImpactDescription(FoodImpact impact) {
  final effect = _shortNoticingDescription(impact.effect, fallback: 'a response');
  final normalizedEffect = effect[0].toLowerCase() + effect.substring(1).replaceFirst(RegExp(r'[.!?]+$'), '');
  return 'You reported $normalizedEffect after this food.';
}

String _shortNoticingDescription(String value, {required String fallback}) {
  final normalized = value.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (normalized.isEmpty) return fallback;

  final sentence = normalized.split(RegExp(r'[.!?]')).first.trim();
  if (sentence.isEmpty) return fallback;
  final firstSentence = sentence.length < normalized.length ? '$sentence.' : sentence;
  const maxLength = 96;
  if (firstSentence.length <= maxLength) return firstSentence;

  final shortened = firstSentence.substring(0, maxLength - 1);
  final lastSpace = shortened.lastIndexOf(' ');
  return '${shortened.substring(0, lastSpace > 0 ? lastSpace : shortened.length).trimRight()}…';
}

String _patternDisplayName(String type) {
  final normalized = type.trim().toLowerCase();
  return switch (normalized) {
    'bloating' => 'Bloating',
    'energy' => 'Energy changes',
    'headache' => 'Headaches',
    'digestion' => 'Digestive discomfort',
    'fullness' => 'Fullness',
    'sleep' => 'Sleep changes',
    _ => normalized.isEmpty ? 'Food observation' : '${normalized[0].toUpperCase()}${normalized.substring(1)}',
  };
}

(Color, Color, IconData) _noticingStyle(String kind) {
  final value = kind.toLowerCase();
  if (value.contains('digest') || value.contains('bloat') || value.contains('full')) {
    return (const Color(0xFFFFEAF0), const Color(0xFFE95088), LucideIcons.activity);
  }
  if (value.contains('energy') || value.contains('positive') || value.contains('support')) {
    return (const Color(0xFFFFF2DF), const Color(0xFFE98A18), LucideIcons.flame);
  }
  return (const Color(0xFFF0EBFF), const Color(0xFF8752E8), LucideIcons.sparkles);
}

class _NoticingSection extends StatelessWidget {
  const _NoticingSection({required this.items});

  final List<_NoticingItem> items;

  @override
  Widget build(BuildContext context) {
    final visibleItems = items.take(3).toList();
    if (visibleItems.isEmpty) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final gap = 8.w;
        final cardWidth = (constraints.maxWidth - gap * (visibleItems.length - 1)) / visibleItems.length;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _InsightsSectionHeader(title: 'What we’re noticing', onTap: () => _showAllNoticing(context, items)),
            Gap.h12,
            Row(
              // Sliver list children are unbounded vertically. Stretching a
              // Row across that axis passes an infinite height to each card.
              // The cards already have their own fixed height.
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var index = 0; index < visibleItems.length; index++) ...[
                  SizedBox(
                    width: cardWidth,
                    child: _NoticingCard(item: visibleItems[index]),
                  ),
                  if (index < visibleItems.length - 1) SizedBox(width: gap),
                ],
              ],
            ),
          ],
        );
      },
    );
  }
}

class _NoticingCard extends StatelessWidget {
  const _NoticingCard({required this.item});

  final _NoticingItem item;

  @override
  Widget build(BuildContext context) => _GenzPressScale(
    onTap: () => context.push(AppRoutes.insightDetails, extra: item.summary),
    child: Container(
      height: 190.w,
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(color: item.background, borderRadius: BorderRadius.circular(24.w)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(item.icon, color: item.accent, size: 29.w),
          Gap.h10,
          Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.genzSubheading.copyWith(color: const Color(0xFF11111A), fontSize: 14, height: 1.12)),
          Gap.h8,
          Expanded(
            child: Text(item.description, maxLines: 4, overflow: TextOverflow.ellipsis, style: AppTextStyles.genzCardDescription.copyWith(color: const Color(0xFF55566A), fontSize: 12, height: 1.3)),
          ),
          Align(
            alignment: AlignmentDirectional.bottomStart,
            child: Container(
              width: 28.w,
              height: 28.w,
              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
              child: Icon(LucideIcons.chevronRight, size: 16.w, color: const Color(0xFF11111A)),
            ),
          ),
        ],
      ),
    ),
  );
}

class _InsightsSectionHeader extends StatelessWidget {
  const _InsightsSectionHeader({required this.title, required this.onTap});

  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: Text(title, style: AppTextStyles.genzSectionTitle.copyWith(color: context.appColorScheme.textPrimary, fontSize: 23))),
      _SeeAllButton(onTap: onTap),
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
            Text(label, style: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.bold).copyWith(color: const Color(0xFF244FE4))),
            Gap.w4,
            Icon(LucideIcons.chevronRight, size: 16.w, color: const Color(0xFF244FE4)),
          ],
        ),
      ),
    ),
  );
}

void _showAllNoticing(BuildContext context, List<_NoticingItem> items) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.appColorScheme.cardBackground,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26.w))),
    builder: (sheetContext) => Padding(
      padding: EdgeInsets.fromLTRB(16.w, 20.w, 16.w, 20.w),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('What we’re noticing', style: AppTextStyles.genzSectionTitle.copyWith(color: context.appColorScheme.textPrimary)),
          Gap.h14,
          SizedBox(
            height: MediaQuery.sizeOf(sheetContext).height * 0.68,
            child: ListView.separated(
              itemCount: items.length,
              separatorBuilder: (_, _) => Gap.h10,
              itemBuilder: (_, index) {
                final item = items[index];
                return Material(
                  color: item.background,
                  borderRadius: BorderRadius.circular(18.w),
                  child: ListTile(
                    leading: Icon(item.icon, color: item.accent),
                    title: Text(item.title, style: AppTextStyles.genzSubheading.copyWith(color: const Color(0xFF11111A))),
                    subtitle: Text(item.description, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppTextStyles.genzCardDescription.copyWith(color: const Color(0xFF55566A))),
                    trailing: const Icon(LucideIcons.chevronRight, color: Color(0xFF55566A)),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      context.push(AppRoutes.insightDetails, extra: item.summary);
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    ),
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
  final rawList = recommendations.isNotEmpty ? recommendations : data.foodSwaps;
  final pairs = <_FoodSwapPair>[];
  final seenSources = <String>{};
  final seenTargets = <String>{};

  for (final swap in rawList) {
    final alt = swap.alternatives.firstOrNull;
    if (!_hasDynamicValue(swap.source.name) || !_hasDynamicValue(alt?.name)) continue;
    final cleanSource = _cleanFoodName(swap.source.name).toLowerCase();
    final cleanTarget = _cleanFoodName(alt!.name).toLowerCase();

    if (cleanSource.isEmpty || cleanTarget.isEmpty) continue;
    if (seenSources.contains(cleanSource) || seenTargets.contains(cleanTarget)) continue;

    seenSources.add(cleanSource);
    seenTargets.add(cleanTarget);
    pairs.add(_FoodSwapPair(swap: swap));

    if (pairs.length >= 8) break;
  }
  return pairs;
}

class _BetterSwapsSection extends StatelessWidget {
  const _BetterSwapsSection({required this.pairs, required this.isLoading});

  final List<_FoodSwapPair> pairs;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    if (pairs.isEmpty && !isLoading) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (pairs.isEmpty)
          Text('Better food swaps', style: AppTextStyles.genzSectionTitle.copyWith(color: context.appColorScheme.textPrimary, fontSize: 23))
        else
          _InsightsSectionHeader(title: 'Better food swaps', onTap: () => _showAllSwaps(context, pairs)),
        Gap.h12,
        if (pairs.isNotEmpty)
          _FoodSwapPairCard(pair: pairs.first)
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final tileWidth = (constraints.maxWidth - 48.w) / 2;
              final tileHeight = tileWidth / 1.55;
              return _InsightsShimmer(
                baseColor: const Color(0xFFE0D9FA),
                highlightColor: const Color(0xFFF8F6FF),
                child: Row(
                  children: [
                    Expanded(child: _InsightsPlaceholder(height: tileHeight, radius: 17.w)),
                    SizedBox(
                      width: 48.w,
                      child: Center(child: _InsightsPlaceholder(width: 34.w, height: 34.w, radius: 100.w)),
                    ),
                    Expanded(child: _InsightsPlaceholder(height: tileHeight, radius: 17.w)),
                  ],
                ),
              );
            },
          ),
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
      padding: EdgeInsets.fromLTRB(16.w, 20.w, 16.w, 20.w),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Better food swaps', style: AppTextStyles.genzSectionTitle.copyWith(color: context.appColorScheme.textPrimary)),
          Gap.h14,
          SizedBox(
            height: MediaQuery.sizeOf(sheetContext).height * 0.68,
            child: ListView.separated(
              itemCount: pairs.length,
              separatorBuilder: (_, _) => Gap.h12,
              itemBuilder: (_, index) => _FoodSwapPairCard(pair: pairs[index]),
            ),
          ),
        ],
      ),
    ),
  );
}

class _FoodSwapPairCard extends StatelessWidget {
  const _FoodSwapPairCard({required this.pair});

  final _FoodSwapPair pair;

  @override
  Widget build(BuildContext context) {
    final swap = pair.swap;
    final alt = swap.alternatives.firstOrNull;
    final sourceName = _cleanFoodName(swap.source.name);
    final targetName = _cleanFoodName(alt?.name ?? 'Better option');
    final targetKeyword = alt?.imageKeyword?.trim().isNotEmpty == true ? alt!.imageKeyword! : targetName;

    return Row(
      children: [
        Expanded(
          child: _SwapFoodImageTile(
            keyword: sourceName,
            imageUrl: swap.source.imageUrl,
            eyebrow: 'INSTEAD OF',
            name: sourceName,
            isRecommended: false,
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 7.w),
          child: Container(
            width: 34.w,
            height: 34.w,
            decoration: BoxDecoration(color: context.appColorScheme.lavender, shape: BoxShape.circle),
            child: Icon(LucideIcons.arrowRight, size: 18.w, color: context.appColorScheme.textPrimary),
          ),
        ),
        Expanded(
          child: _SwapFoodImageTile(
            keyword: targetKeyword,
            imageUrl: alt?.imageUrl,
            eyebrow: 'TRY THIS',
            name: targetName,
            isRecommended: true,
          ),
        ),
      ],
    );
  }
}

class _SwapFoodImageTile extends StatelessWidget {
  const _SwapFoodImageTile({required this.keyword, required this.imageUrl, required this.eyebrow, required this.name, required this.isRecommended});

  final String keyword;
  final String? imageUrl;
  final String eyebrow;
  final String name;
  final bool isRecommended;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(17.w),
    child: AspectRatio(
      aspectRatio: 1.55,
      child: Stack(
        fit: StackFit.expand,
        children: [
          DynamicFoodImage(keyword: keyword, imageUrl: imageUrl, fit: BoxFit.cover),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x16000000), Color(0xCC000000)], stops: [0.2, 1]),
            ),
          ),
          Positioned(
            left: 9.w,
            right: 7.w,
            bottom: 8.w,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 5.w),
                  decoration: BoxDecoration(
                    color: isRecommended ? const Color(0xFFC9FF3B) : Colors.black.withValues(alpha: 0.74),
                    borderRadius: BorderRadius.circular(100.w),
                  ),
                  child: Text(eyebrow, style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold).copyWith(color: isRecommended ? const Color(0xFF11111A) : Colors.white, fontSize: 12)),
                ),
                Gap.h6,
                Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.genzSubheading.copyWith(color: Colors.white, fontSize: 14, height: 1.12)),
              ],
            ),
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
    final foodName = summary.involvedFoods.where(_hasDynamicValue).firstOrNull ?? (_hasDynamicValue(triggerFood) ? triggerFood : null) ?? (_hasDynamicValue(healingFood) ? healingFood : null);
    final imageUrl = _imageForFood(data, foodName);
    return _Observation(
      tag: _observationTag(summary.frequency),
      title: _insightText(summary.title, fallback: 'Your food and symptom snapshot'),
      description: _insightText(summary.description, fallback: _insightText(summary.observation, fallback: 'More meal logs will help this observation become clearer.')),
      foodName: foodName,
      imageUrl: imageUrl,
      isPersonalized: true,
      insightSummary: summary,
    );
  }

  final pattern = patterns.where((item) => _hasDynamicValue(item.trigger) || item.involvedFoods.any(_hasDynamicValue)).firstOrNull;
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

  final highlight = [data.validTopTrigger, data.topTrigger, data.topHealing].whereType<TopHighlight>().where((item) => _hasDynamicValue(item.food)).firstOrNull;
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
    title: 'Building your\nbaseline',
    description: 'We’re learning from your food logs. As you add meals, your personal trends will become clearer.',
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
  return normalized != null && normalized.isNotEmpty && !const {'string', 'null', 'undefined', 'nan', 'infinity', 'n/a', 'not available', '—'}.contains(normalized);
}

String _insightText(String? value, {required String fallback}) => _hasDynamicValue(value) ? value!.trim() : fallback;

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

  return InsightSummary(title: observation.title, description: observation.description, type: 'observation', involvedFoods: observation.foodName == null ? const [] : [observation.foodName!]);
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
