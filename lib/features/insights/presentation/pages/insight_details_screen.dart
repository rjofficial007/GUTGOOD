import 'dart:ui' as ui;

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
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

enum GenzTone { lime, ink, blue, pink, lilac }

/// Focused detail view for the personalized observation shown on Insights in GenZ style.
class InsightDetailsScreen extends StatelessWidget {
  const InsightDetailsScreen({super.key, required this.insight});

  final InsightSummary insight;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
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
      appBar: const GutAppBar(
        title: '',
        automaticallyImplyLeading: true,
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(16.w, 8.w, 16.w, 32.w),
          children: [
            // 1. Header Eyebrow & Headline Motion
            _GenzStaggeredEntrance(
              index: 0,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'OBSERVATION · DETAILS',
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
                        const TextSpan(text: 'see the '),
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
                        const TextSpan(text: ' behind this trend'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Gap.h16,

            // 2. Hero Insight Card Motion
            _GenzStaggeredEntrance(
              index: 1,
              child: _GenzHeroInsightCard(
                insight: insight,
                observationCount: observationCount,
                foodKeyword: leadingFood?.name ?? insight.involvedFoods.firstOrNull ?? insight.title,
                imageUrl: heroImageUrl,
              ),
            ),
            Gap.h20,

            // 3. Evidence Notice Card Motion
            _GenzStaggeredEntrance(
              index: 2,
              child: _GenzObservationEvidenceCard(
                observationCount: observationCount,
                trigger: _observationTrigger(insight, relatedPattern),
                symptom: symptom,
                isEarlyTrend: _isEarlyTrend(insight, observationCount),
              ),
            ),
            Gap.h20,

            // 4. Linked Foods Card Motion
            if (foods.isNotEmpty) ...[
              _GenzStaggeredEntrance(
                index: 3,
                child: _GenzFoodsInInsightCard(foods: foods),
              ),
              Gap.h20,
            ],

            // 5. Keep Logging CTA Motion
            _GenzStaggeredEntrance(
              index: 4,
              child: _GenzPressScale(
                onTap: () => context.go(AppRoutes.chat),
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
                      Text(
                        'keep logging to learn more',
                        style: TextStyle(
                          color: const Color(0xFF0B0B12),
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.3,
                          fontFamily: 'SF Pro Rounded',
                        ),
                      ),
                      Gap.w8,
                      Icon(
                        LucideIcons.arrowRight,
                        color: const Color(0xFF0B0B12),
                        size: 20.w,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Gap.h24,

            // Footnote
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

/// Hero Observation Card in GenZ Dark Ink Style without background image collisions
class _GenzHeroInsightCard extends StatelessWidget {
  const _GenzHeroInsightCard({
    required this.insight,
    required this.observationCount,
    required this.foodKeyword,
    required this.imageUrl,
  });

  final InsightSummary insight;
  final int? observationCount;
  final String foodKeyword;
  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF1A1A27) : const Color(0xFF0B0B12);

    final title = InsightValues.text(insight.title, fallback: 'Your food and symptom snapshot');
    final description = InsightValues.text(insight.description, fallback: insight.observation ?? 'A personal observation from your food and symptom logs.');
    final countLabel = observationCount == null
        ? 'pattern noticed'
        : '$observationCount ${observationCount == 1 ? 'observation' : 'observations'}';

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
        child: Padding(
          padding: EdgeInsets.all(20.w),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _GenzSticker(
                text: countLabel,
                tone: GenzTone.lime,
                angle: -0.04,
              ),
              Gap.h14,
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontFamily: 'SF Pro Rounded',
                            fontSize: 26.sp,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -1.2,
                            height: 1.05,
                            color: Colors.white,
                          ),
                        ),
                        if (description.trim().isNotEmpty) ...[
                          Gap.h8,
                          Text(
                            description,
                            style: TextStyle(
                              fontFamily: 'SF Pro Rounded',
                              fontSize: 14.sp,
                              fontWeight: FontWeight.w600,
                              color: Colors.white.withValues(alpha: 0.68),
                              height: 1.35,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Gap.w12,
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18.w),
                    child: SizedBox(
                      width: 88.w,
                      height: 88.w,
                      child: DynamicFoodImage(
                        keyword: foodKeyword,
                        imageUrl: imageUrl,
                        fit: BoxFit.cover,
                        placeholder: const ColoredBox(color: Colors.white12),
                        errorWidget: Container(
                          color: Colors.white12,
                          alignment: Alignment.center,
                          child: Icon(LucideIcons.utensils, color: const Color(0xFFC9FF3B), size: 24.w),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What We're Noticing Evidence Card
class _GenzObservationEvidenceCard extends StatelessWidget {
  const _GenzObservationEvidenceCard({
    required this.observationCount,
    required this.trigger,
    required this.symptom,
    required this.isEarlyTrend,
  });

  final int? observationCount;
  final String? trigger;
  final String? symptom;
  final bool isEarlyTrend;

  @override
  Widget build(BuildContext context) {
    // GenZ Pink tile for watch/early trend, GenZ Blue tile for confirmed trend
    final tileColor = isEarlyTrend ? const Color(0xFFFF5FA8) : const Color(0xFF4F6BFF);
    final fgColor = isEarlyTrend ? const Color(0xFF0B0B12) : Colors.white;
    final muColor = isEarlyTrend
        ? const Color(0xFF0B0B12).withValues(alpha: 0.72)
        : Colors.white.withValues(alpha: 0.8);
    final artAsset = isEarlyTrend ? 'assets/images/a-alert.webp' : 'assets/images/a-sprout.webp';

    final countCopy = observationCount == null
        ? 'Matched observations recorded in your logs.'
        : '$observationCount matched ${observationCount == 1 ? 'observation' : 'observations'} recorded.';
    final explanation = isEarlyTrend
        ? 'This is an early pattern, not a confirmed trigger. Keep logging to see if it repeats.'
        : 'This observation has repeated in your logs. Keep tracking to see how it changes over time.';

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
                    text: isEarlyTrend ? 'early trend' : 'trend noticed',
                    tone: isEarlyTrend ? GenzTone.ink : GenzTone.lime,
                    angle: -0.04,
                  ),
                  Gap.h14,
                  Text(
                    "what we're noticing",
                    style: TextStyle(
                      fontFamily: 'SF Pro Rounded',
                      fontSize: 26.sp,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -1.2,
                      height: 1.05,
                      color: fgColor,
                    ),
                  ),
                  Gap.h6,
                  Text(
                    countCopy,
                    style: TextStyle(
                      fontFamily: 'SF Pro Rounded',
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w800,
                      color: fgColor,
                    ),
                  ),
                  Gap.h4,
                  Text(
                    explanation,
                    style: TextStyle(
                      fontFamily: 'SF Pro Rounded',
                      fontSize: 13.sp,
                      fontWeight: FontWeight.w600,
                      color: muColor,
                      height: 1.35,
                    ),
                  ),
                  if (observationCount != null || trigger != null || symptom != null) ...[
                    Gap.h14,
                    Container(
                      padding: EdgeInsets.all(12.w),
                      decoration: BoxDecoration(
                        color: isEarlyTrend
                            ? Colors.white.withValues(alpha: 0.22)
                            : Colors.black.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(20.w),
                      ),
                      child: Column(
                        children: [
                          if (observationCount != null)
                            _GenzEvidenceRow(
                              icon: LucideIcons.calendar,
                              title: '$observationCount ${observationCount == 1 ? 'time' : 'times'} logged',
                              subtitle: trigger == null ? 'Matched in your food and symptom records' : 'Observed after $trigger meals',
                              isDarkCard: !isEarlyTrend,
                            ),
                          if (observationCount != null && symptom != null) Gap.h10,
                          if (symptom != null)
                            _GenzEvidenceRow(
                              icon: LucideIcons.activity,
                              title: 'Symptom reported',
                              subtitle: symptom!,
                              isDarkCard: !isEarlyTrend,
                            ),
                        ],
                      ),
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

/// Foods Linked Card in GenZ Lilac
class _GenzFoodsInInsightCard extends StatelessWidget {
  const _GenzFoodsInInsightCard({required this.foods});

  final List<_InsightFood> foods;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: const Color(0xFFB9A2FF), // GenZ Lilac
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
          child: Padding(
            padding: EdgeInsets.all(20.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _GenzSticker(
                  text: 'linked foods',
                  tone: GenzTone.lime,
                  angle: -0.03,
                ),
                Gap.h12,
                Text(
                  'foods in this insight',
                  style: TextStyle(
                    fontFamily: 'SF Pro Rounded',
                    fontSize: 22.sp,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.8,
                    color: const Color(0xFF0B0B12),
                  ),
                ),
                Gap.h4,
                Text(
                  'Meals you logged that were linked to this observation.',
                  style: TextStyle(
                    fontFamily: 'SF Pro Rounded',
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF0B0B12).withValues(alpha: 0.72),
                  ),
                ),
                Gap.h14,
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var index = 0; index < foods.length; index++) ...[
                      if (index > 0) Gap.w8,
                      Expanded(child: _GenzFoodInsightTile(food: foods[index])),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      );
}

class _GenzFoodInsightTile extends StatelessWidget {
  const _GenzFoodInsightTile({required this.food});

  final _InsightFood food;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 1.0,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16.w),
              child: DynamicFoodImage(
                keyword: food.name,
                imageUrl: food.imageUrl,
                fit: BoxFit.cover,
                placeholder: Container(color: Colors.black12),
                errorWidget: Container(
                  color: Colors.black12,
                  alignment: Alignment.center,
                  child: Icon(LucideIcons.utensils, size: 20.w, color: const Color(0xFF0B0B12)),
                ),
              ),
            ),
          ),
          Gap.h6,
          Text(
            food.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'SF Pro Rounded',
              fontSize: 14.sp,
              fontWeight: FontWeight.w900,
              color: const Color(0xFF0B0B12),
            ),
          ),
          Gap.h2,
          Text(
            food.observationCount == null ? 'In insight' : '${food.observationCount} ${food.observationCount == 1 ? 'receipt' : 'receipts'}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'SF Pro Rounded',
              fontSize: 11.5.sp,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF0B0B12).withValues(alpha: 0.7),
            ),
          ),
        ],
      );
}

class _GenzEvidenceRow extends StatelessWidget {
  const _GenzEvidenceRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.isDarkCard = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool isDarkCard;

  @override
  Widget build(BuildContext context) {
    final fgColor = isDarkCard ? Colors.white : const Color(0xFF0B0B12);
    final muColor = isDarkCard ? Colors.white.withValues(alpha: 0.8) : const Color(0xFF0B0B12).withValues(alpha: 0.72);
    final badgeBg = isDarkCard ? Colors.white.withValues(alpha: 0.16) : const Color(0xFF0B0B12);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 38.w,
          height: 38.w,
          decoration: BoxDecoration(
            color: badgeBg,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Icon(icon, size: 18.w, color: const Color(0xFFC9FF3B)),
        ),
        Gap.w10,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'SF Pro Rounded',
                  fontSize: 14.5.sp,
                  fontWeight: FontWeight.w900,
                  color: fgColor,
                ),
              ),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'SF Pro Rounded',
                  fontSize: 12.5.sp,
                  fontWeight: FontWeight.w600,
                  color: muColor,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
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

/// Motion Helper: Micro press scale effect for interactive buttons
class _GenzPressScale extends StatefulWidget {
  const _GenzPressScale({
    required this.child,
    this.onTap,
  });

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
        child: AnimatedScale(
          scale: _isPressed ? 0.98 : 1.0,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOutCubic,
          child: widget.child,
        ),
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

String _normalize(String value) => value.trim().toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), ' ').trim();

bool _hasText(String? value) {
  final normalized = value?.trim().toLowerCase();
  return normalized != null && normalized.isNotEmpty && !const {'null', 'undefined', 'n/a', 'not available', '—'}.contains(normalized);
}
