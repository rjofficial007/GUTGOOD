import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/utils/gut_score_utils.dart';
import 'package:gutgood/core/utils/image_utils.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/core/widgets/gut_app_bar.dart';
import 'package:gutgood/features/history/presentation/providers/history_notifier.dart';
import 'package:gutgood/features/insights/presentation/widgets/score_data_resolver.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

class ScoreBreakdownScreen extends StatelessWidget {
  const ScoreBreakdownScreen({super.key, this.insight});

  final AIInsight? insight;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final data = insight ?? AIInsight(gutScore: 0, hasGutScore: false, updatedAt: DateTime.now(), status: AIInsight.statusInsufficientData);
    final historyNotifier = _tryGetHistoryNotifier(context);
    final scoreRecord = ScoreDataResolver.resolveRecord(context);
    final score = ScoreDataResolver.resolveScore(context, data);
    final hasScore = ScoreDataResolver.hasScore(context, data);
    final scoredFoods = _scoredFoods(historyNotifier: historyNotifier, scoreRecord: scoreRecord);
    final helping = scoredFoods.where((food) => food.score >= GutScoreBand.good.minScore).toList()..sort((a, b) => b.score.compareTo(a.score));
    final watch = scoredFoods.where((food) => food.score < GutScoreBand.good.minScore).toList()..sort((a, b) => a.score.compareTo(b.score));
    final loadedFoodScanCount = scoredFoods.fold<int>(0, (count, food) => count + food.scanCount);
    final expectedFoodScanCount = scoreRecord?.scansCount;
    final hasCompleteFoodHistory = expectedFoodScanCount == null || loadedFoodScanCount >= expectedFoodScanCount;
    final sampleSizes = data.evidence?.sampleSizes;

    final scoredDays = scoreRecord?.scoredDayCount ?? 0;
    final scans = scoreRecord?.scansCount ?? sampleSizes?.scans ?? 0;
    final meals = scoreRecord?.mealsCount ?? sampleSizes?.meals ?? 0;
    final symptoms = scoreRecord?.symptomsCount ?? sampleSizes?.symptoms ?? 0;

    return Scaffold(
      backgroundColor: context.appColorScheme.cardBackground,
      appBar: const GutAppBar(title: '', automaticallyImplyLeading: true, actions: []),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(16.w, 8.w, 16.w, 32.w),
          children: [
            // Header Eyebrow & Headline Motion
            _GenzStaggeredEntrance(
              index: 0,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'SCORE BREAKDOWN · OVERVIEW',
                    style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold, letterSpacing: 1.2).copyWith(color: context.appColorScheme.textMuted),
                  ),
                  Gap.h6,
                  RichText(
                    text: TextSpan(
                      style: AppTextStyles.genzHeroTitle.copyWith(color: context.appColorScheme.textPrimary),
                      children: [
                        const TextSpan(text: "here's the "),
                        WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: Transform.rotate(
                            angle: -0.026,
                            child: Container(
                              padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.w),
                              decoration: BoxDecoration(
                                color: const Color(0xFFC9FF3B), // GenZ Lime
                                borderRadius: BorderRadius.circular(10.w),
                              ),
                              child: Text('receipts', style: AppTextStyles.genzHeroTitle.copyWith(color: const Color(0xFF0B0B12), height: 1.0)),
                            ),
                          ),
                        ),
                        const TextSpan(text: ' behind your score'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Gap.h16,

            // 1. Hero Gut Score Card Motion
            _GenzStaggeredEntrance(
              index: 1,
              child: _GenzHeroScoreCard(score: score, hasScore: hasScore, scoredDays: scoredDays, data: data),
            ),
            Gap.h12,
            _GenzStaggeredEntrance(
              index: 2,
              child: _GenzScoreMetricsRow(scans: scans, meals: meals, symptoms: symptoms),
            ),
            if (!hasCompleteFoodHistory) ...[
              Gap.h8,
              _GenzStaggeredEntrance(
                index: 3,
                child: Text(
                  'Showing $loadedFoodScanCount of $expectedFoodScanCount confirmed food scans from this score period.',
                  style: AppTextStyles.resolve(AppTextRole.caption).copyWith(color: context.appColorScheme.textMuted),
                ),
              ),
            ],
            Gap.h20,

            // 2. What's Helping Section Motion
            _GenzStaggeredEntrance(
              index: 4,
              child: _GenzFoodSignalSection(
                title: "what's helping",
                subtitle: 'top confirmed food scans rated Good or higher · food score out of 100',
                items: helping,
                isPositive: true,
                emptyCopy: scoreRecord == null ? 'food scores for this snapshot are not available.' : 'no confirmed food scans rated Good or higher in this score period.',
              ),
            ),
            Gap.h20,

            // 3. What to Watch Section Motion
            _GenzStaggeredEntrance(
              index: 5,
              child: _GenzFoodSignalSection(
                title: 'what to watch',
                subtitle: 'lowest confirmed food scans rated Fair or Trigger · food score out of 100',
                items: watch,
                isPositive: false,
                emptyCopy: scoreRecord == null ? 'food scores for this snapshot are not available.' : 'no confirmed food scans rated Fair or Trigger in this score period.',
              ),
            ),
            Gap.h20,

            // 4. Calculation Explanation Card Motion
            const _GenzStaggeredEntrance(index: 6, child: _GenzCalculationCard()),
            Gap.h24,

            // Footnote Motion
            _GenzStaggeredEntrance(
              index: 7,
              child: Center(
                child: Text(
                  'just vibes from your logs. not medical advice.',
                  style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold).copyWith(color: isDark ? Colors.white.withValues(alpha: 0.45) : const Color(0xFF6C6C7C)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Motion Helper: Staggered entrance animation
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

class _GenzArt extends StatelessWidget {
  const _GenzArt({required this.asset, required this.width, required this.height});

  final String asset;
  final double width;
  final double height;

  Widget _tinted(Color color) => ColorFiltered(
    colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
    child: Image.asset(asset, fit: BoxFit.contain, package: 'genz_insights'),
  );

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    height: height,
    child: Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: Transform.translate(
            offset: const Offset(2, 12),
            child: ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14), child: _tinted(Colors.black.withValues(alpha: 0.28))),
          ),
        ),
        for (final offset in const [Offset(2, 0), Offset(-2, 0), Offset(0, 2), Offset(0, -2)])
          Positioned.fill(
            child: Transform.translate(offset: offset, child: _tinted(Colors.white)),
          ),
        Positioned.fill(
          child: Image.asset(asset, fit: BoxFit.contain, package: 'genz_insights'),
        ),
      ],
    ),
  );
}

class _GenzSticker extends StatelessWidget {
  const _GenzSticker({required this.text, this.tone = GenzTone.lime, this.angle = -0.05});

  final String text;
  final GenzTone tone;
  final double angle;

  @override
  Widget build(BuildContext context) {
    var bg = const Color(0xFFC9FF3B); // GenZ Lime
    var fg = const Color(0xFF0B0B12);
    var shadow = const Color(0xFF0B0B12);

    if (tone == GenzTone.ink) {
      bg = const Color(0xFF0B0B12);
      fg = const Color(0xFFC9FF3B);
      shadow = Colors.white.withValues(alpha: 0.25);
    } else if (tone == GenzTone.blue) {
      bg = Colors.white;
      fg = const Color(0xFF0B0B12);
      shadow = const Color(0xFF0B0B12);
    }

    return Transform.rotate(
      angle: angle,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 11.w, vertical: 6.w),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(11.w),
          boxShadow: [BoxShadow(color: shadow, offset: Offset(0, 3.w))],
        ),
        child: Text(text, style: AppTextStyles.genzSticker.copyWith(color: fg)),
      ),
    );
  }
}

class _GenzHeroScoreCard extends StatelessWidget {
  const _GenzHeroScoreCard({required this.score, required this.hasScore, required this.scoredDays, required this.data});

  final int score;
  final bool hasScore;
  final int scoredDays;
  final AIInsight data;

  @override
  Widget build(BuildContext context) {
    final scoreRecord = ScoreDataResolver.resolveRecord(context);
    final tagResult = ScoreDataResolver.resolveTag(hasScore: hasScore, scoreRecord: scoreRecord, scoreDiff: data.scoreDiff);

    final message = hasScore ? 'from confirmed food scan ratings, symptom check-ins, and logging consistency.' : 'your score will update automatically as you log confirmed food scans.';

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF4F6BFF), // GenZ Blue Tile
        borderRadius: BorderRadius.circular(30.w),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 20.w, offset: Offset(0, 10.w))],
      ),
      clipBehavior: Clip.hardEdge,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(center: Alignment.topRight, radius: 1.2, colors: [Colors.white.withValues(alpha: 0.3), Colors.transparent], stops: const [0.0, 0.58]),
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // Calendar Art Top-Right with 3D White Outline & Blur Shadow
            Positioned(
              right: -8.w,
              top: 8.w,
              child: Transform.rotate(
                angle: 0.14,
                child: _GenzArt(asset: 'assets/images/a-calendar.webp', width: 120.w, height: 120.w),
              ),
            ),
            Padding(
              padding: EdgeInsets.all(22.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'GUTGOOD SCORE',
                    style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold, letterSpacing: 1.2).copyWith(color: Colors.white.withValues(alpha: 0.78)),
                  ),
                  Gap.h10,

                  // Big Score Typography
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(hasScore ? '$score' : '0', style: AppTextStyles.genzMetricScoreSecondary.copyWith(color: Colors.white)),
                      Gap.w4,
                      Padding(
                        padding: EdgeInsets.only(bottom: 6.w),
                        child: Text('/100', style: AppTextStyles.genzMetricDenominator.copyWith(color: Colors.white.withValues(alpha: 0.78))),
                      ),
                    ],
                  ),
                  Gap.h14,

                  // Rotated Sticker Badge
                  _GenzSticker(text: tagResult.text, tone: tagResult.tone, angle: -0.04),
                  Gap.h14,

                  // Subtitle Message
                  Text(message, style: AppTextStyles.genzCardDescription.copyWith(color: Colors.white.withValues(alpha: 0.88))),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GenzScoreMetricsRow extends StatelessWidget {
  const _GenzScoreMetricsRow({required this.scans, required this.meals, required this.symptoms});

  final int scans;
  final int meals;
  final int symptoms;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: _GenzScoreMetricCard(value: scans, label: 'scans', icon: LucideIcons.qrCode, color: const Color(0xFFC9FF3B)),
      ),
      Gap.w8,
      Expanded(
        child: _GenzScoreMetricCard(value: meals, label: 'meals', icon: LucideIcons.utensils, color: const Color(0xFFFF5FA8)),
      ),
      Gap.w8,
      Expanded(
        child: _GenzScoreMetricCard(value: symptoms, label: 'symptoms', icon: LucideIcons.activity, color: const Color(0xFF4F6BFF)),
      ),
    ],
  );
}

class _GenzScoreMetricCard extends StatelessWidget {
  const _GenzScoreMetricCard({required this.value, required this.label, required this.icon, required this.color});

  final int value;
  final String label;
  final IconData icon;
  final Color color;

  bool get isBlue => color == const Color(0xFF4F6BFF);

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: '$value ${value == 1 ? label.substring(0, label.length - 1) : label}',
    child: ExcludeSemantics(
      child: AspectRatio(
        aspectRatio: 1,
        child: Container(
          padding: EdgeInsets.all(12.w),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(26.w),
            boxShadow: [BoxShadow(color: const Color(0xFF0B0B12).withValues(alpha: 0.18), offset: Offset(0, 5.w))],
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 5.w),
                  decoration: BoxDecoration(color: const Color(0xFF0B0B12), borderRadius: BorderRadius.circular(100.w)),
                  child: Text(
                    label.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.genzButtonLabelSmall.copyWith(color: Colors.white, fontSize: 9, letterSpacing: 0.5),
                  ),
                ),
                Gap.h10,
                Icon(icon, color: isBlue ? Colors.white : const Color(0xFF0B0B12), size: 20.w),
                Gap.h4,
                Text(
                  '$value',
                  style: AppTextStyles.genzMetricScoreSecondary.copyWith(
                    color: isBlue ? Colors.white : const Color(0xFF0B0B12),
                    fontSize: 38,
                    height: 1.0,
                    fontFeatures: const [ui.FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _GenzFoodSignalSection extends StatelessWidget {
  const _GenzFoodSignalSection({required this.title, required this.subtitle, required this.items, required this.isPositive, required this.emptyCopy});

  final String title;
  final String subtitle;
  final List<_FoodSignal> items;
  final bool isPositive;
  final String emptyCopy;

  @override
  Widget build(BuildContext context) {
    final tileColor = isPositive ? const Color(0xFFC9FF3B) : const Color(0xFFFF5FA8);
    const ink = Color(0xFF0B0B12);
    const stickerTone = GenzTone.ink;
    final artAsset = isPositive ? 'assets/images/a-sprout.webp' : 'assets/images/a-alert.webp';

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: tileColor,
        borderRadius: BorderRadius.circular(30.w),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 18.w, offset: Offset(0, 8.w))],
      ),
      clipBehavior: Clip.hardEdge,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(center: Alignment.topRight, radius: 1.2, colors: [Colors.white.withValues(alpha: 0.35), Colors.transparent], stops: const [0.0, 0.58]),
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // Decorative 3D Artwork
            Positioned(
              right: -6.w,
              top: 8.w,
              child: _GenzArt(asset: artAsset, width: 84.w, height: 84.w),
            ),
            Padding(
              padding: EdgeInsets.all(20.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _GenzSticker(text: title, tone: stickerTone, angle: -0.04),
                  Gap.h10,
                  Padding(
                    padding: const EdgeInsets.only(right: 50),
                    child: Text(
                      subtitle,
                      style: AppTextStyles.genzCardDescription.copyWith(color: ink.withValues(alpha: 0.72), fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
                  Gap.h16,
                  if (items.isEmpty)
                    Container(
                      padding: EdgeInsets.all(14.w),
                      decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(18.w)),
                      child: Text(emptyCopy, style: AppTextStyles.genzCardDescription.copyWith(color: ink, fontSize: 12.5)),
                    )
                  else
                    for (var index = 0; index < items.length && index < 3; index++) ...[if (index > 0) Gap.h12, _GenzFoodSignalRow(item: items[index], isPositive: isPositive)],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GenzFoodSignalRow extends StatelessWidget {
  const _GenzFoodSignalRow({required this.item, required this.isPositive});

  final _FoodSignal item;
  final bool isPositive;

  @override
  Widget build(BuildContext context) {
    const fgColor = Color(0xFF0B0B12);

    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(color: isPositive ? Colors.black.withValues(alpha: 0.14) : Colors.white.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(20.w)),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14.w),
            child: SizedBox(
              width: 52.w,
              height: 52.w,
              child: DynamicFoodImage(
                keyword: item.name,
                imageUrl: item.imageUrl,
                fit: BoxFit.cover,
                placeholder: Container(color: Colors.black12),
                errorWidget: Container(
                  color: Colors.black12,
                  alignment: Alignment.center,
                  child: Icon(LucideIcons.utensils, size: 20.w, color: fgColor),
                ),
              ),
            ),
          ),
          Gap.w12,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.genzSubheading.copyWith(color: fgColor),
                ),
                Gap.h2,
                Text(
                  item.description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.genzCardDescription.copyWith(color: fgColor.withValues(alpha: 0.8), fontSize: 11.5),
                ),
                Gap.h8,
                ClipRRect(
                  borderRadius: BorderRadius.circular(100.w),
                  child: LinearProgressIndicator(
                    value: item.score.clamp(0, 100) / 100,
                    minHeight: 5.w,
                    backgroundColor: Colors.black12,
                    valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF0B0B12)),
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

class _GenzCalculationCard extends StatelessWidget {
  const _GenzCalculationCard();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF1A1A27) : const Color(0xFF0B0B12);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(30.w),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 18.w, offset: Offset(0, 8.w))],
      ),
      clipBehavior: Clip.hardEdge,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(center: Alignment.topRight, radius: 1.2, colors: [Colors.white.withValues(alpha: 0.2), Colors.transparent], stops: const [0.0, 0.58]),
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // Bulb Artwork in Top-Right with 3D White Outline & Blur Shadow
            Positioned(
              right: -4.w,
              top: 10.w,
              child: Transform.rotate(
                angle: 0.17, // 10 deg
                child: const _GenzArt(asset: 'assets/images/a-bulb.webp', width: 112, height: 112),
              ),
            ),
            Padding(
              padding: EdgeInsets.all(20.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Sticker Badge
                  const _GenzSticker(text: 'how it works', tone: GenzTone.lime, angle: -0.05),
                  Gap.h16,

                  // Title
                  Text('the secret sauce', style: AppTextStyles.genzHeroTitle.copyWith(color: Colors.white, fontSize: 30)),
                  Gap.h12,

                  // Description
                  Padding(
                    padding: const EdgeInsets.only(right: 50),
                    child: Text(
                      'We look at ingredients, nutrition, additives, whole foods, fiber, protein, and how your foods fit together over time.',
                      style: AppTextStyles.genzCardDescription.copyWith(color: Colors.white.withValues(alpha: 0.66), fontSize: 13.5),
                    ),
                  ),
                  Gap.h20,

                  // Dynamic Status Row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'algorithm breakdown',
                        style: AppTextStyles.genzButtonLabelSmall.copyWith(color: Colors.white, fontWeight: FontWeight.w900),
                      ),
                      Text(
                        'AI + deterministic',
                        style: AppTextStyles.genzButtonLabelSmall.copyWith(color: Colors.white.withValues(alpha: 0.66), fontWeight: FontWeight.w900),
                      ),
                    ],
                  ),
                  Gap.h8,

                  // 4 Confidence Dots Row
                  Row(children: List.generate(4, (index) => _buildDot(true, isLast: index == 3))),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDot(bool isOn, {bool isLast = false}) => Expanded(
    child: Container(
      height: 10.w,
      margin: EdgeInsets.only(right: isLast ? 0 : 6.w),
      decoration: BoxDecoration(color: isOn ? const Color(0xFFC9FF3B) : Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(100.w)),
    ),
  );
}

class _FoodSignal {
  const _FoodSignal({required this.name, required this.description, required this.imageUrl, required this.score, required this.scanCount});

  final String name;
  final String description;
  final String? imageUrl;
  final int score;
  final int scanCount;
}

List<_FoodSignal> _scoredFoods({required HistoryNotifier? historyNotifier, required GutScoreRecord? scoreRecord}) {
  if (historyNotifier == null || scoreRecord == null) return const [];

  final now = DateTime.now();
  final periodStart = scoreRecord.periodFrom;
  final periodEnd = scoreRecord.createdAt.isAfter(now) ? now : scoreRecord.createdAt;
  if (periodEnd.isBefore(periodStart)) return const [];

  final confirmedScans = confirmedFoodScans(meals: historyNotifier.meals, scans: historyNotifier.scans).where((scan) => !scan.createdAt.isBefore(periodStart) && !scan.createdAt.isAfter(periodEnd));
  final scansByFood = <String, List<ScanResult>>{};
  for (final scan in confirmedScans) {
    if (!_hasDynamicText(scan.productName)) continue;
    final name = _cleanFoodTitle(scan.productName);
    if (!_hasDynamicText(name)) continue;
    scansByFood.putIfAbsent(name.toLowerCase(), () => []).add(scan);
  }

  return [
    for (final entry in scansByFood.entries)
      _FoodSignal(
        name: _cleanFoodTitle(entry.value.first.productName),
        description: _resolveFoodDescription(entry.value),
        imageUrl: entry.value.map((scan) => scan.displayImageUrl).whereType<String>().firstOrNull,
        score: (entry.value.fold<int>(0, (total, scan) => total + scan.score) / entry.value.length).round().clamp(0, 100),
        scanCount: entry.value.length,
      ),
  ];
}

HistoryNotifier? _tryGetHistoryNotifier(BuildContext context) {
  try {
    return context.watch<HistoryNotifier>();
  } on ProviderNotFoundException {
    return null;
  }
}

String _cleanFoodTitle(String raw) {
  final name = raw.trim();
  if (name.isEmpty) return '';
  if (name.length > 1) {
    return name[0].toUpperCase() + name.substring(1);
  }
  return name;
}

String _resolveFoodDescription(List<ScanResult> scans) {
  for (final scan in scans) {
    for (final candidate in [scan.impact, scan.summary]) {
      final description = (candidate ?? '').trim();
      if (_hasDynamicText(description)) {
        return description[0].toUpperCase() + description.substring(1);
      }
    }
  }
  return 'Confirmed food scan included in the score average.';
}

bool _hasDynamicText(String value) {
  final normalized = value.trim().toLowerCase();
  return normalized.isNotEmpty && !const {'string', 'null', 'undefined', 'nan', 'infinity', 'n/a', 'not available', '—'}.contains(normalized);
}
