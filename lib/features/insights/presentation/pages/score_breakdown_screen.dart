import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/utils/image_utils.dart';
import 'package:gutgood/core/utils/insight_values.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/core/widgets/gut_app_bar.dart';
import 'package:gutgood/features/insights/presentation/widgets/score_data_resolver.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

enum GenzTone { lime, ink, blue, pink, lilac }

class ScoreBreakdownScreen extends StatelessWidget {
  const ScoreBreakdownScreen({super.key, this.insight});

  final AIInsight? insight;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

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

    final scoredDays = scoreRecord?.scoredDayCount ?? 0;
    final scans = scoreRecord?.scansCount ?? sampleSizes?.scans ?? 0;
    final meals = scoreRecord?.mealsCount ?? sampleSizes?.meals ?? 0;
    final symptoms = scoreRecord?.symptomsCount ?? sampleSizes?.symptoms ?? 0;

    return Scaffold(
      backgroundColor: context.appColorScheme.cardBackground,
      appBar: GutAppBar(
        title: '',
        automaticallyImplyLeading: true,
        actions: [
          IconButton(
            tooltip: 'Share',
            icon: Icon(
              LucideIcons.upload,
              color: context.appColorScheme.textPrimary,
              size: 20.w,
            ),
            onPressed: () async {
              await Clipboard.setData(
                ClipboardData(
                  text: 'My GutGood score: $score/100 ($scoredDays days logged)',
                ),
              );
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Score details copied to clipboard!'),
                  ),
                );
              }
            },
          ),
          Gap.w8,
        ],
      ),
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
                    style: AppTextStyles.resolve(
                      AppTextRole.caption,
                      weight: AppTextWeight.bold,
                      letterSpacing: 1.2,
                    ).copyWith(color: context.appColorScheme.textMuted),
                  ),
                  Gap.h6,
                  RichText(
                    text: TextSpan(
                      style: TextStyle(
                        fontFamily: 'SF Pro Rounded',
                        fontSize: 32.sp,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -1.4,
                        height: 1.05,
                        color: context.appColorScheme.textPrimary,
                      ),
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
                              child: Text(
                                'receipts',
                                style: TextStyle(
                                  color: const Color(0xFF0B0B12),
                                  fontFamily: 'SF Pro Rounded',
                                  fontSize: 32.sp,
                                  fontWeight: FontWeight.w900,
                                  height: 1.0,
                                  letterSpacing: -1.4,
                                ),
                              ),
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
              child: _GenzHeroScoreCard(
                score: score,
                hasScore: hasScore,
                scoredDays: scoredDays,
                scans: scans,
                meals: meals,
                symptoms: symptoms,
                data: data,
              ),
            ),
            Gap.h20,

            // 2. What's Helping Section Motion
            _GenzStaggeredEntrance(
              index: 2,
              child: _GenzFoodSignalSection(
                title: "what's helping",
                subtitle: 'foods associated with positive gut comfort',
                items: helping,
                isPositive: true,
                emptyCopy: 'log more meals and symptoms to spot supportive foods.',
              ),
            ),
            Gap.h20,

            // 3. What to Watch Section Motion
            _GenzStaggeredEntrance(
              index: 3,
              child: _GenzFoodSignalSection(
                title: 'what to watch',
                subtitle: 'foods that appeared alongside reported symptoms',
                items: watch,
                isPositive: false,
                emptyCopy: 'no clear food symptom triggers detected yet.',
              ),
            ),
            Gap.h20,

            // 4. Calculation Explanation Card Motion
            const _GenzStaggeredEntrance(
              index: 4,
              child: _GenzCalculationCard(),
            ),
            Gap.h24,

            // Footnote Motion
            _GenzStaggeredEntrance(
              index: 5,
              child: Center(
                child: Text(
                  'just vibes from your logs. not medical advice.',
                  style: TextStyle(
                    color: isDark ? Colors.white.withValues(alpha: 0.45) : const Color(0xFF6C6C7C),
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'SF Pro Rounded',
                  ),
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
  const _GenzStaggeredEntrance({
    required this.index,
    required this.child,
  });

  final int index;
  final Widget child;
  static const int delayMs = 80;

  @override
  State<_GenzStaggeredEntrance> createState() => _GenzStaggeredEntranceState();
}

class _GenzStaggeredEntranceState extends State<_GenzStaggeredEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeAnimation;
  late final Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );

    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0.0, 0.08),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    ));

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
        child: SlideTransition(
          position: _slideAnimation,
          child: widget.child,
        ),
      );
}

class _GenzArt extends StatelessWidget {
  const _GenzArt({
    required this.asset,
    required this.width,
    required this.height,
  });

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
                child: ImageFiltered(
                  imageFilter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                  child: _tinted(Colors.black.withValues(alpha: 0.28)),
                ),
              ),
            ),
            for (final offset in const [
              Offset(2, 0),
              Offset(-2, 0),
              Offset(0, 2),
              Offset(0, -2)
            ])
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
  const _GenzSticker({
    required this.text,
    this.tone = GenzTone.lime,
    this.angle = -0.05,
  });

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
          boxShadow: [
            BoxShadow(
              color: shadow,
              offset: Offset(0, 3.w),
            ),
          ],
        ),
        child: Text(
          text,
          style: TextStyle(
            fontFamily: 'SF Pro Rounded',
            color: fg,
            fontSize: 12.5.sp,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.1,
          ),
        ),
      ),
    );
  }
}

class _GenzHeroScoreCard extends StatelessWidget {
  const _GenzHeroScoreCard({
    required this.score,
    required this.hasScore,
    required this.scoredDays,
    required this.scans,
    required this.meals,
    required this.symptoms,
    required this.data,
  });

  final int score;
  final bool hasScore;
  final int scoredDays;
  final int scans;
  final int meals;
  final int symptoms;
  final AIInsight data;

  @override
  Widget build(BuildContext context) {
    final diff = data.scoreDiff?.trim();
    final badgeText = !hasScore
        ? 'starting baseline'
        : (diff != null && diff.isNotEmpty)
            ? '$diff vs last score'
            : (scoredDays <= 1 ? '1 day logged' : '$scoredDays days logged');

    final message = hasScore
        ? 'calculated from your confirmed food scans and symptom logs.'
        : 'your score will update automatically as you log confirmed food scans.';

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF4F6BFF), // GenZ Blue Tile
        borderRadius: BorderRadius.circular(30.w),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 20.w,
            offset: Offset(0, 10.w),
          ),
        ],
      ),
      clipBehavior: Clip.hardEdge,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment.topRight,
            radius: 1.2,
            colors: [Colors.white.withValues(alpha: 0.3), Colors.transparent],
            stops: const [0.0, 0.58],
          ),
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
                child: _GenzArt(
                  asset: 'assets/images/a-calendar.webp',
                  width: 120.w,
                  height: 120.w,
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.all(22.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'GUTGOOD SCORE',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.78),
                      fontFamily: 'SF Pro Rounded',
                      fontSize: 11.5.sp,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                    ),
                  ),
                  Gap.h10,

                  // Big Score Typography
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        hasScore ? '$score' : '—',
                        style: TextStyle(
                          fontSize: 98.sp,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -5,
                          height: 0.85,
                          fontFamily: 'SF Pro Rounded',
                          color: Colors.white,
                        ),
                      ),
                      Gap.w4,
                      Padding(
                        padding: EdgeInsets.only(bottom: 6.w),
                        child: Text(
                          '/100',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.78),
                            fontSize: 24.sp,
                            fontWeight: FontWeight.w900,
                            fontFamily: 'SF Pro Rounded',
                          ),
                        ),
                      ),
                    ],
                  ),
                  Gap.h14,

                  // Rotated Sticker Badge
                  _GenzSticker(
                    text: badgeText,
                    tone: GenzTone.lime,
                    angle: -0.04,
                  ),
                  Gap.h14,

                  // Subtitle Message
                  Text(
                    message,
                    style: TextStyle(
                      fontFamily: 'SF Pro Rounded',
                      fontSize: 13.5.sp,
                      fontWeight: FontWeight.w600,
                      color: Colors.white.withValues(alpha: 0.88),
                      height: 1.35,
                    ),
                  ),
                  if (scans > 0 || meals > 0 || symptoms > 0) ...[
                    Gap.h16,

                    // Embedded Log Evidence Chips Directly inside Score Card
                    Wrap(
                      spacing: 8.w,
                      runSpacing: 8.w,
                      children: [
                        if (scans > 0) _GenzScoreCardChip(label: '$scans ${scans == 1 ? 'scan' : 'scans'}', icon: LucideIcons.qrCode),
                        if (meals > 0) _GenzScoreCardChip(label: '$meals ${meals == 1 ? 'meal' : 'meals'}', icon: LucideIcons.utensils),
                        if (symptoms > 0) _GenzScoreCardChip(label: '$symptoms ${symptoms == 1 ? 'symptom' : 'symptoms'}', icon: LucideIcons.activity),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GenzScoreCardChip extends StatelessWidget {
  const _GenzScoreCardChip({required this.label, required this.icon});

  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.symmetric(horizontal: 11.w, vertical: 6.w),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(100.w),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: const Color(0xFFC9FF3B), size: 13.w),
            Gap.w6,
            Text(
              label,
              style: TextStyle(
                color: Colors.white,
                fontSize: 12.sp,
                fontWeight: FontWeight.w800,
                fontFamily: 'SF Pro Rounded',
              ),
            ),
          ],
        ),
      );
}

class _GenzFoodSignalSection extends StatelessWidget {
  const _GenzFoodSignalSection({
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
    final tileColor = isPositive ? const Color(0xFF4F6BFF) : const Color(0xFFFF5FA8);
    final stickerTone = isPositive ? GenzTone.lime : GenzTone.ink;
    final artAsset = isPositive ? 'assets/images/a-sprout.webp' : 'assets/images/a-alert.webp';

    final maxObservationCount = items.take(3).fold<int>(0, (maxCount, item) {
      final count = item.observationCount ?? 0;
      return count > maxCount ? count : maxCount;
    });

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: tileColor,
        borderRadius: BorderRadius.circular(30.w),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 18.w,
            offset: Offset(0, 8.w),
          ),
        ],
      ),
      clipBehavior: Clip.hardEdge,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment.topRight,
            radius: 1.2,
            colors: [Colors.white.withValues(alpha: 0.35), Colors.transparent],
            stops: const [0.0, 0.58],
          ),
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // Decorative 3D Artwork
            Positioned(
              right: -6.w,
              top: 8.w,
              child: _GenzArt(
                asset: artAsset,
                width: 84.w,
                height: 84.w,
              ),
            ),
            Padding(
              padding: EdgeInsets.all(20.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _GenzSticker(
                    text: title,
                    tone: stickerTone,
                    angle: -0.04,
                  ),
                  Gap.h10,
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontFamily: 'SF Pro Rounded',
                      fontSize: 13.sp,
                      fontWeight: FontWeight.w700,
                      color: isPositive
                          ? Colors.white.withValues(alpha: 0.82)
                          : const Color(0xFF0B0B12).withValues(alpha: 0.7),
                    ),
                  ),
                  Gap.h16,
                  if (items.isEmpty)
                    Container(
                      padding: EdgeInsets.all(14.w),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(18.w),
                      ),
                      child: Text(
                        emptyCopy,
                        style: TextStyle(
                          fontFamily: 'SF Pro Rounded',
                          fontSize: 13.5.sp,
                          fontWeight: FontWeight.w600,
                          color: isPositive ? Colors.white : const Color(0xFF0B0B12),
                        ),
                      ),
                    )
                  else
                    for (var index = 0; index < items.length && index < 3; index++) ...[
                      if (index > 0) Gap.h12,
                      _GenzFoodSignalRow(
                        item: items[index],
                        isPositive: isPositive,
                        maxObservationCount: maxObservationCount,
                      ),
                    ],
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
  const _GenzFoodSignalRow({
    required this.item,
    required this.isPositive,
    required this.maxObservationCount,
  });

  final _FoodSignal item;
  final bool isPositive;
  final int maxObservationCount;

  @override
  Widget build(BuildContext context) {
    final fgColor = isPositive ? Colors.white : const Color(0xFF0B0B12);
    final barBg = isPositive ? Colors.white24 : const Color(0x330B0B12);
    final barFill = isPositive ? const Color(0xFFC9FF3B) : const Color(0xFF0B0B12);

    final count = item.observationCount ?? 1;
    final factor = maxObservationCount > 0
        ? (count / maxObservationCount).clamp(0.15, 1.0)
        : 0.5;

    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: isPositive
            ? Colors.black.withValues(alpha: 0.14)
            : Colors.white.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(20.w),
      ),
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
                placeholder: Container(color: isPositive ? Colors.white24 : Colors.black12),
                errorWidget: Container(
                  color: isPositive ? Colors.white24 : Colors.black12,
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
                  style: TextStyle(
                    fontFamily: 'SF Pro Rounded',
                    fontSize: 17.sp,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.4,
                    color: fgColor,
                  ),
                ),
                Gap.h2,
                Text(
                  item.description?.isNotEmpty == true
                      ? item.description!
                      : 'Logged in food records $count ${count == 1 ? 'time' : 'times'}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'SF Pro Rounded',
                    fontSize: 12.5.sp,
                    fontWeight: FontWeight.w600,
                    color: fgColor.withValues(alpha: 0.8),
                  ),
                ),
                Gap.h8,
                ClipRRect(
                  borderRadius: BorderRadius.circular(100.w),
                  child: SizedBox(
                    height: 6.w,
                    width: double.infinity,
                    child: Stack(
                      children: [
                        Positioned.fill(child: ColoredBox(color: barBg)),
                        FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          heightFactor: 1,
                          widthFactor: factor,
                          child: ColoredBox(color: barFill),
                        ),
                      ],
                    ),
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
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 18.w,
            offset: Offset(0, 8.w),
          ),
        ],
      ),
      clipBehavior: Clip.hardEdge,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment.topRight,
            radius: 1.2,
            colors: [Colors.white.withValues(alpha: 0.2), Colors.transparent],
            stops: const [0.0, 0.58],
          ),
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
                child: const _GenzArt(
                  asset: 'assets/images/a-bulb.webp',
                  width: 112,
                  height: 112,
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.all(20.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Sticker Badge
                  const _GenzSticker(
                    text: 'how it works',
                    tone: GenzTone.lime,
                    angle: -0.05,
                  ),
                  Gap.h16,

                  // Title
                  Text(
                    'the secret sauce',
                    style: TextStyle(
                      fontFamily: 'SF Pro Rounded',
                      fontSize: 31.sp,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -1.3,
                      height: 1.0,
                      color: Colors.white,
                    ),
                  ),
                  Gap.h12,

                  // Description
                  Text(
                    'We analyze ingredients, additive risk, whole food ratios, fiber, protein, and symptom correlations over time to calculate your score.',
                    style: TextStyle(
                      fontFamily: 'SF Pro Rounded',
                      fontSize: 14.5.sp,
                      fontWeight: FontWeight.w600,
                      color: Colors.white.withValues(alpha: 0.66),
                      height: 1.35,
                    ),
                  ),
                  Gap.h20,

                  // Dynamic Status Row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'algorithm breakdown',
                        style: TextStyle(
                          fontSize: 13.sp,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          fontFamily: 'SF Pro Rounded',
                        ),
                      ),
                      Text(
                        'AI + deterministic',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.66),
                          fontSize: 13.sp,
                          fontWeight: FontWeight.w900,
                          fontFamily: 'SF Pro Rounded',
                        ),
                      ),
                    ],
                  ),
                  Gap.h8,

                  // 4 Confidence Dots Row
                  Row(
                    children: List.generate(
                      4,
                      (index) => _buildDot(true, isLast: index == 3),
                    ),
                  ),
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
          decoration: BoxDecoration(
            color: isOn ? const Color(0xFFC9FF3B) : Colors.white.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(100.w),
          ),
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
