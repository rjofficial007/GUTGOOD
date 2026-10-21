import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/router/app_routes.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/utils/image_utils.dart';
import 'package:gutgood/core/utils/insight_values.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/features/insights/presentation/widgets/score_data_resolver.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// The Insights page feed built with full GenZ UI/UX cards and smooth motion effects.
class InsightsHomeFeed extends StatelessWidget {
  const InsightsHomeFeed({super.key, required this.data, required this.patterns, required this.series, this.isLoading = false, this.swapRecommendations = const [], this.isLoadingSwaps = false});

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
    final swapPairs = _resolveSwapPairs(data, patterns, recommendations: swapRecommendations);

    final dateStr = DateFormat('EEE, MMM d').format(DateTime.now()).toUpperCase();

    return SliverPadding(
      padding: EdgeInsets.fromLTRB(16.w, 6.w, 16.w, 28.w),
      sliver: SliverList(
        delegate: SliverChildListDelegate([
          // 1. Header Eyebrow & Headline Motion
          _GenzStaggeredEntrance(
            index: 0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'TODAY · $dateStr',
                  style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold, letterSpacing: 1.2).copyWith(color: context.appColorScheme.textMuted),
                ),
                Gap.h6,
                RichText(
                  text: TextSpan(
                    style: AppTextStyles.genzHeroTitle.copyWith(color: context.appColorScheme.textPrimary),
                    children: [
                      const TextSpan(text: "your gut's having a "),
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
                            child: Text('main character', style: AppTextStyles.genzHeroTitle.copyWith(color: const Color(0xFF0B0B12), height: 1.0)),
                          ),
                        ),
                      ),
                      const TextSpan(text: ' week'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Gap.h16,

          // 2. GenZ Gut Score Card Motion
          _GenzStaggeredEntrance(
            index: 1,
            child: _GenzGutScoreCard(
              score: score,
              hasScore: hasScore,
              scoredDayCount: scoredDayCount,
              scoreRecord: scoreRecord,
              series: series,
              onWhyTap: () => context.push(AppRoutes.scoreBreakdown, extra: data),
            ),
          ),
          Gap.h20,

          // 3. GenZ Right Now Focus Card Motion
          _GenzStaggeredEntrance(
            index: 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('right now', style: AppTextStyles.genzSectionTitle.copyWith(color: context.appColorScheme.textPrimary)),
                Gap.h10,
                _GenzFocusCard(observation: observation, isLoading: isLoading, onTap: observation.isPersonalized ? () => _openObservationDetails(context, observation) : null),
              ],
            ),
          ),
          Gap.h20,

          // 4. Food Swaps Section Motion
          _GenzStaggeredEntrance(
            index: 3,
            child: _BetterSwapsSection(pairs: swapPairs, isLoading: isLoading || isLoadingSwaps),
          ),
          Gap.h20,

          // 5. Footnote Motion
          _GenzStaggeredEntrance(
            index: 4,
            child: Center(
              child: Text(
                'just vibes from your logs. not medical advice.',
                style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold).copyWith(color: context.appColorScheme.textMuted),
              ),
            ),
          ),
        ]),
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
    } else if (tone == GenzTone.pink) {
      bg = const Color(0xFFFF5E8C);
      fg = Colors.white;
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

class _GenzGutScoreCard extends StatelessWidget {
  const _GenzGutScoreCard({required this.score, required this.hasScore, required this.scoredDayCount, required this.scoreRecord, required this.series, required this.onWhyTap});

  final int score;
  final bool hasScore;
  final int scoredDayCount;
  final GutScoreRecord? scoreRecord;
  final List<double> series;
  final VoidCallback onWhyTap;

  @override
  Widget build(BuildContext context) {
    final chartValues = scoreRecord?.dailyScores.isNotEmpty == true ? scoreRecord!.dailyScores.map((v) => v.toDouble()).toList() : series;

    final tagResult = ScoreDataResolver.resolveTag(hasScore: hasScore, scoreRecord: scoreRecord, series: series);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF4F6BFF), // GenZ Blue Tile (Recap Card Theme)
        borderRadius: BorderRadius.circular(30.w),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 18.w, offset: Offset(0, 8.w))],
      ),
      clipBehavior: Clip.hardEdge,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(center: Alignment.topRight, radius: 1.2, colors: [Colors.white.withValues(alpha: 0.3), Colors.transparent], stops: const [0.0, 0.58]),
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // Calendar Art with 3D White Outline & Blur Shadow
            Positioned(
              right: -8.w,
              top: 8.w,
              child: Transform.rotate(
                angle: 0.14,
                child: _GenzArt(asset: 'assets/images/a-calendar.webp', width: 120.w, height: 120.w),
              ),
            ),
            Padding(
              padding: EdgeInsets.all(20.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'GUTGOOD SCORE',
                    style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold, letterSpacing: 1.2).copyWith(color: Colors.white.withValues(alpha: 0.78)),
                  ),
                  Gap.h10,

                  // Big Score Number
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

                  // Sticker Badge with 3D drop shadow
                  _GenzSticker(text: tagResult.text, tone: tagResult.tone, angle: -0.05),
                  Gap.h20,

                  // Animated Equalizer 7-day Bar Chart
                  _buildEqualizer(chartValues),
                  Gap.h16,

                  // Action Buttons Row (Why this score + Share)
                  Row(
                    children: [
                      _GenzPressScale(
                        onTap: onWhyTap,
                        child: Container(
                          height: 36.w,
                          padding: EdgeInsets.symmetric(horizontal: 13.w),
                          decoration: BoxDecoration(
                            color: const Color(0xFFC9FF3B), // Lime button
                            borderRadius: BorderRadius.circular(100.w),
                          ),
                          child: Row(
                            children: [
                              Icon(LucideIcons.arrowUpRight, size: 16.w, color: const Color(0xFF0B0B12)),
                              Gap.w6,
                              Text('why this score', style: AppTextStyles.genzButtonLabelSmall.copyWith(color: const Color(0xFF0B0B12))),
                            ],
                          ),
                        ),
                      ),
                      Gap.w8,
                      _GenzPressScale(
                        onTap: () async {
                          await Clipboard.setData(ClipboardData(text: 'Gut score $score/100 (${tagResult.text})'));
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Gut score copied to clipboard!')));
                          }
                        },
                        child: Container(
                          height: 36.w,
                          padding: EdgeInsets.symmetric(horizontal: 13.w),
                          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(100.w)),
                          child: Row(
                            children: [
                              Icon(LucideIcons.upload, size: 16.w, color: Colors.white),
                              Gap.w6,
                              Text('share', style: AppTextStyles.genzButtonLabelSmall.copyWith(color: Colors.white)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEqualizer(List<double> values) {
    const days = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];
    final normalized = List.generate(7, (i) {
      if (i < values.length && values[i] > 0) {
        return (values[i] / 100 * 75).clamp(14.0, 76.0);
      }
      return 10.0;
    });

    double maxVal = 0;
    var maxIdx = -1;
    for (var i = 0; i < normalized.length; i++) {
      if (normalized[i] > maxVal) {
        maxVal = normalized[i];
        maxIdx = i;
      }
    }

    return SizedBox(
      height: 98.w,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: List.generate(7, (index) {
          final h = normalized[index];
          final isHi = index == maxIdx && maxVal > 10.0;
          return Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: index == 6 ? 0 : 7.w),
              child: SizedBox(
                height: 98.w,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 20.w,
                      child: TweenAnimationBuilder<double>(
                        tween: Tween<double>(begin: 0.0, end: h.w),
                        duration: Duration(milliseconds: 650 + (index * 70)),
                        curve: Curves.easeOutBack,
                        builder: (context, animatedHeight, _) => Container(
                          height: animatedHeight,
                          decoration: BoxDecoration(
                            color: isHi
                                ? const Color(0xFFC9FF3B) // GenZ Lime peak
                                : Colors.white.withValues(alpha: 0.28),
                            borderRadius: BorderRadius.circular(100.w),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: 13.w,
                      child: Center(
                        child: Text(
                          days[index],
                          style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold).copyWith(fontSize: 10, color: Colors.white.withValues(alpha: 0.75)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _GenzFocusCard extends StatelessWidget {
  const _GenzFocusCard({required this.observation, required this.isLoading, this.onTap});

  final _Observation observation;
  final bool isLoading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF1A1A27) : const Color(0xFF0B0B12);

    var activeDots = 1;
    var confidenceLabel = 'learning baseline';

    final pattern = observation.pattern;
    final frequency = pattern?.frequency ?? observation.insightSummary?.frequency ?? InsightValues.integer(observation.highlight?.frequency) ?? 1;
    final strength = (pattern?.confidence ?? observation.insightSummary?.strength ?? '').toLowerCase();

    if (strength.contains('high') || frequency >= 4) {
      activeDots = 4;
      confidenceLabel = 'high confidence';
    } else if (strength.contains('medium') || frequency >= 3) {
      activeDots = 3;
      confidenceLabel = 'medium confidence';
    } else if (frequency >= 2) {
      activeDots = 2;
      confidenceLabel = 'early trend';
    }

    final focusSticker = observation.isPersonalized ? "today's focus" : 'getting started';
    final tagLabel = observation.isPersonalized ? '${observation.tag} · $frequency ${frequency == 1 ? 'log' : 'logs'}' : 'new learner';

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
                child: _GenzArt(asset: 'assets/images/a-bulb.webp', width: 112.w, height: 112.w),
              ),
            ),
            Padding(
              padding: EdgeInsets.all(20.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Sticker Badge
                  _GenzSticker(text: focusSticker, tone: GenzTone.lime, angle: -0.05),
                  Gap.h16,

                  // Title
                  Text(observation.title, style: AppTextStyles.genzHeroTitle.copyWith(fontSize: 30, color: Colors.white)),
                  Gap.h12,

                  // Description
                  Text(observation.description, style: AppTextStyles.genzCardDescription.copyWith(fontSize: 13.5, color: Colors.white.withValues(alpha: 0.66))),
                  Gap.h20,

                  // Dynamic Status Row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        tagLabel,
                        style: AppTextStyles.genzButtonLabelSmall.copyWith(color: Colors.white, fontWeight: FontWeight.w900),
                      ),
                      Text(
                        confidenceLabel,
                        style: AppTextStyles.genzButtonLabelSmall.copyWith(color: Colors.white.withValues(alpha: 0.66), fontWeight: FontWeight.w900),
                      ),
                    ],
                  ),
                  Gap.h8,

                  // Dynamic 4-Dot Row
                  Row(children: List.generate(4, (index) => _buildDot(index < activeDots, isLast: index == 3))),
                  Gap.h18,

                  // See The Receipts Action Button
                  if (onTap != null)
                    _GenzPressScale(
                      onTap: onTap,
                      child: Container(
                        height: 54.w,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: const Color(0xFFC9FF3B), // GenZ Lime
                          borderRadius: BorderRadius.circular(100.w),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text('see the receipts', style: AppTextStyles.genzButtonLabel.copyWith(color: const Color(0xFF0B0B12))),
                            Gap.w8,
                            Icon(LucideIcons.arrowRight, color: const Color(0xFF0B0B12), size: 20.w),
                          ],
                        ),
                      ),
                    )
                  else
                    Container(
                      height: 48.w,
                      width: double.infinity,
                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(100.w)),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(LucideIcons.lock, color: Colors.white.withValues(alpha: 0.44), size: 16.w),
                          Gap.w8,
                          Text('keep logging to unlock receipts', style: AppTextStyles.genzButtonLabelSmall.copyWith(color: Colors.white.withValues(alpha: 0.50))),
                        ],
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
      decoration: BoxDecoration(color: isOn ? const Color(0xFFC9FF3B) : Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(100.w)),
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
  const _FoodSwapPair({required this.trigger, required this.swap});

  final String trigger;
  final FoodSwap swap;
}

List<_FoodSwapPair> _resolveSwapPairs(AIInsight data, List<BodyPattern> patterns, {required List<FoodSwap> recommendations}) {
  final rawList = recommendations.isNotEmpty ? recommendations : data.foodSwaps;
  final pairs = <_FoodSwapPair>[];
  final seenSources = <String>{};
  final seenTargets = <String>{};

  for (final swap in rawList) {
    final cleanSource = _cleanFoodName(swap.source.name).toLowerCase();
    final alt = swap.alternatives.firstOrNull;
    final cleanTarget = _cleanFoodName(alt?.name ?? '').toLowerCase();

    if (cleanSource.isEmpty || cleanTarget.isEmpty) continue;
    if (seenSources.contains(cleanSource) || seenTargets.contains(cleanTarget)) continue;

    seenSources.add(cleanSource);
    seenTargets.add(cleanTarget);
    pairs.add(_FoodSwapPair(trigger: swap.source.name, swap: swap));

    if (pairs.length >= 2) break;
  }
  return pairs;
}

class _BetterSwapsSection extends StatelessWidget {
  const _BetterSwapsSection({required this.pairs, required this.isLoading});

  final List<_FoodSwapPair> pairs;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (isLoading && pairs.isEmpty) {
      return Container(
        padding: EdgeInsets.all(18.w),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF171722) : Colors.white,
          borderRadius: BorderRadius.circular(28.w),
          border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.08)),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 20.w,
              height: 20.w,
              child: CircularProgressIndicator(strokeWidth: 2.5.w, color: const Color(0xFFC9FF3B)),
            ),
            Gap.w12,
            Text(
              'finding better swaps for you…',
              style: AppTextStyles.genzCardDescription.copyWith(fontWeight: FontWeight.w700, color: isDark ? Colors.white.withValues(alpha: 0.8) : const Color(0xFF0B0B12)),
            ),
          ],
        ),
      );
    }

    if (pairs.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('better food options', style: AppTextStyles.genzSectionTitle.copyWith(color: context.appColorScheme.textPrimary)),
        Gap.h10,
        for (var i = 0; i < pairs.length; i++) ...[_FoodSwapPairCard(pair: pairs[i], isTopPick: i == 0), if (i < pairs.length - 1) Gap.h12],
      ],
    );
  }
}

class _FoodSwapPairCard extends StatelessWidget {
  const _FoodSwapPairCard({required this.pair, this.isTopPick = false});

  final _FoodSwapPair pair;
  final bool isTopPick;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final swap = pair.swap;
    final alt = swap.alternatives.firstOrNull;

    final sourceName = _cleanFoodName(swap.source.name);
    final targetName = _cleanFoodName(alt?.name ?? 'Better Option');
    final targetKeyword = alt?.imageKeyword?.isNotEmpty == true ? alt!.imageKeyword! : targetName;
    final reasonText = alt?.reason?.trim().isNotEmpty == true ? alt!.reason!.trim() : 'a lighter vibe with zero post-meal slump';

    // Top Pick Hero Card (GenZ Lilac Tile)
    if (isTopPick) {
      return Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: const Color(0xFFB9A2FF), // GenZ Lilac
          borderRadius: BorderRadius.circular(30.w),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 18.w, offset: Offset(0, 8.w))],
        ),
        clipBehavior: Clip.hardEdge,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(center: Alignment.topRight, radius: 1.2, colors: [Colors.white.withValues(alpha: 0.4), Colors.transparent], stops: const [0.0, 0.58]),
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Padding(
                padding: EdgeInsets.all(20.w),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _GenzSticker(text: 'top pick', tone: GenzTone.lime, angle: -0.04),
                    Gap.h14,

                    // Dual Food Comparison Frame (Square Images)
                    Container(
                      padding: EdgeInsets.all(10.w),
                      decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(22.w)),
                      child: Row(
                        children: [
                          // 1. Source Food Image (Old - Square)
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(16.w),
                              child: AspectRatio(
                                aspectRatio: 1.0,
                                child: DynamicFoodImage(keyword: sourceName, imageUrl: swap.source.imageUrl, fit: BoxFit.cover),
                              ),
                            ),
                          ),
                          Gap.w10,

                          // 2. Center Swap Arrow Indicator
                          Container(
                            padding: EdgeInsets.all(8.w),
                            decoration: const BoxDecoration(color: Color(0xFF0B0B12), shape: BoxShape.circle),
                            child: Icon(LucideIcons.arrowRight, color: const Color(0xFFC9FF3B), size: 16.w),
                          ),
                          Gap.w10,

                          // 3. Alternative Food Image (New - Square)
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(16.w),
                              child: AspectRatio(
                                aspectRatio: 1.0,
                                child: DynamicFoodImage(keyword: targetKeyword, imageUrl: alt?.imageUrl, fit: BoxFit.cover),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Gap.h14,

                    Text('$targetName for $sourceName', style: AppTextStyles.genzSubheading.copyWith(color: const Color(0xFF0B0B12))),
                    Gap.h6,
                    Text(reasonText, style: AppTextStyles.genzCardDescription.copyWith(color: const Color(0xFF0B0B12).withValues(alpha: 0.75), fontSize: 12.5)),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Standard Swap Card ("Good Option")
    final cardBg = isDark ? const Color(0xFF171722) : Colors.white;
    final fgColor = isDark ? Colors.white : const Color(0xFF0B0B12);
    final muColor = isDark ? const Color(0xFF9B9BB0) : const Color(0xFF6C6C7C);
    final borderColor = isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.06);

    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(28.w),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.05),
            blurRadius: 14.w,
            offset: Offset(0, 4.w),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row: Sticker + Action Circle
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const _GenzSticker(text: 'good option', tone: GenzTone.lime, angle: -0.03),
              Container(
                width: 36.w,
                height: 36.w,
                decoration: const BoxDecoration(
                  color: Color(0xFFC9FF3B), // GenZ Lime
                  shape: BoxShape.circle,
                ),
                child: Icon(LucideIcons.arrowUpRight, color: const Color(0xFF0B0B12), size: 16.w),
              ),
            ],
          ),
          Gap.h12,

          // Side-by-Side Dual Food Comparison Frame (Square Images)
          Container(
            padding: EdgeInsets.all(10.w),
            decoration: BoxDecoration(color: isDark ? const Color(0xFF0B0B12).withValues(alpha: 0.6) : const Color(0xFFF3F1EC), borderRadius: BorderRadius.circular(20.w)),
            child: Row(
              children: [
                // 1. Source Food Image (Old - Square)
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14.w),
                    child: AspectRatio(
                      aspectRatio: 1.0,
                      child: DynamicFoodImage(keyword: sourceName, imageUrl: swap.source.imageUrl, fit: BoxFit.cover),
                    ),
                  ),
                ),
                Gap.w10,

                // 2. Swap Arrow Badge
                Container(
                  padding: EdgeInsets.all(7.w),
                  decoration: const BoxDecoration(color: Color(0xFF0B0B12), shape: BoxShape.circle),
                  child: Icon(LucideIcons.arrowRight, color: const Color(0xFFC9FF3B), size: 14.w),
                ),
                Gap.w10,

                // 3. Alternative Food Image (New - Square)
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14.w),
                    child: AspectRatio(
                      aspectRatio: 1.0,
                      child: DynamicFoodImage(keyword: targetKeyword, imageUrl: alt?.imageUrl, fit: BoxFit.cover),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Gap.h12,

          // Text Explanation
          Text('$targetName for $sourceName', style: AppTextStyles.genzSubheading.copyWith(color: fgColor)),
          Gap.h6,
          Text(reasonText, style: AppTextStyles.genzCardDescription.copyWith(color: muColor, fontSize: 12.5)),
        ],
      ),
    );
  }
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
