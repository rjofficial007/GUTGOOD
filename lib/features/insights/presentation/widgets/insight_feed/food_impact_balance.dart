part of 'insights_feed.dart';

/// Distribution of logged foods and the responses users recorded afterward.
class _FoodImpactBalanceHeroCard extends StatelessWidget {
  const _FoodImpactBalanceHeroCard({this.balance, this.foodImpacts = const []});

  final FoodImpactBalance? balance;
  final List<FoodImpact> foodImpacts;

  static const _positive = Color(0xFF16A765);
  static const _neutral = Color(0xFFF5A623);
  static const _negative = Color(0xFFEF5350);
  static const _unknown = Color(0xFFCBD5E1);

  @override
  Widget build(BuildContext context) {
    final counts = <String, int>{'positive': 0, 'neutral': 0, 'negative': 0, 'unknown': 0};
    for (final impact in foodImpacts) {
      if (impact.food.trim().isEmpty) continue;
      final type = switch (impact.impactType.toLowerCase().trim()) {
        'positive' || 'healing' || 'good' || 'supportive' => 'positive',
        'neutral' => 'neutral',
        'negative' || 'trigger' || 'bad' || 'watch' => 'negative',
        _ => 'unknown',
      };
      counts[type] = counts[type]! + 1;
    }

    final observations = counts.values.fold<int>(0, (sum, value) => sum + value);
    final hasObservationCounts = observations > 0;
    final storedTotal = (balance?.positivePercent ?? 0) + (balance?.neutralPercent ?? 0) + (balance?.negativePercent ?? 0);
    int percent(String key, int fallback) => observations > 0 ? (counts[key]! * 100 / observations).round() : fallback.clamp(0, 100).toInt();
    final positive = percent('positive', balance?.positivePercent ?? 0);
    final neutral = percent('neutral', balance?.neutralPercent ?? 0);
    final negative = percent('negative', balance?.negativePercent ?? 0);
    final unknown = percent('unknown', 0);
    final chartTotal = observations > 0 ? observations : storedTotal;
    double ratio(String key, int fallback) => chartTotal == 0 ? 0 : (observations > 0 ? counts[key]! : fallback) / chartTotal;
    final secondary = context.insightColor(const Color(0xFF64748B));

    final foreground = context.insightTheme.textPrimary;
    final separator = context.insightTheme.borderSubtle;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: context.insightTheme.card,
        borderRadius: BorderRadius.circular(18.w),
        border: Border.all(color: separator),
        boxShadow: [
          BoxShadow(
            color: context.insightColor(const Color(0xFF0F172A)).withValues(alpha: 0.035),
            blurRadius: 14.w,
            offset: Offset(0, 4.w),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const FoodImpactSectionHeader(title: 'Food Impact So Far', subtitle: 'Based on your logged meals and how you felt afterward.'),
          Gap.h12,
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                flex: 5,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final size = math.min(constraints.maxWidth, 128.w);
                    return SizedBox(
                      width: size,
                      height: size,
                      child: Semantics(
                        label: hasObservationCounts
                            ? '$observations food impact observations'
                            : 'Food impact counts are not available yet',
                        excludeSemantics: true,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            CustomPaint(
                              size: Size.square(size),
                              painter: _FoodImpactDonutPainter(
                                positiveRatio: ratio('positive', balance?.positivePercent ?? 0),
                                neutralRatio: ratio('neutral', balance?.neutralPercent ?? 0),
                                negativeRatio: ratio('negative', balance?.negativePercent ?? 0),
                                unknownRatio: ratio('unknown', 0),
                                positiveColor: _positive,
                                neutralColor: _neutral,
                                negativeColor: _negative,
                                unknownColor: _unknown,
                              ),
                            ),
                            SizedBox(
                              width: size * 0.62,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    hasObservationCounts ? '$observations' : '—',
                                    style: AppTextStyles.resolve(
                                      AppTextRole.title2,
                                      display: true,
                                      weight: AppTextWeight.bold,
                                    ).copyWith(color: foreground),
                                  ),
                                  Text(
                                    hasObservationCounts
                                        ? 'total\nobservations'
                                        : 'Log meals to see counts',
                                    textAlign: TextAlign.center,
                                    style: AppTextStyles.resolve(
                                      AppTextRole.caption2,
                                      display: false,
                                      height: 1.15,
                                    ).copyWith(color: secondary),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              Gap.w12,
              Expanded(
                flex: 7,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _ImpactBalanceLegend(
                      color: _positive,
                      label: 'Positive Impact',
                      value: positive,
                      observations: counts['positive']!,
                      hasObservationCounts: hasObservationCounts,
                    ),
                    _impactBalanceDivider(separator),
                    _ImpactBalanceLegend(
                      color: _neutral,
                      label: 'Neutral Impact',
                      value: neutral,
                      observations: counts['neutral']!,
                      hasObservationCounts: hasObservationCounts,
                    ),
                    _impactBalanceDivider(separator),
                    _ImpactBalanceLegend(
                      color: _negative,
                      label: 'Negative Impact',
                      value: negative,
                      observations: counts['negative']!,
                      hasObservationCounts: hasObservationCounts,
                    ),
                    _impactBalanceDivider(separator),
                    _ImpactBalanceLegend(
                      color: _unknown,
                      label: 'Not Enough Data',
                      value: unknown,
                      observations: counts['unknown']!,
                      hasObservationCounts: hasObservationCounts,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _impactBalanceDivider(Color color) => Padding(
        padding: EdgeInsets.symmetric(vertical: 4.w),
        child: Divider(height: 1, thickness: 1, color: color),
      );
}

class _ImpactBalanceLegend extends StatelessWidget {
  const _ImpactBalanceLegend({
    required this.color,
    required this.label,
    required this.value,
    required this.observations,
    required this.hasObservationCounts,
  });

  final Color color;
  final String label;
  final int value;
  final int observations;
  final bool hasObservationCounts;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      Container(
        width: 9.w,
        height: 9.w,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      Gap.w6,
      Expanded(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.resolve(
                    AppTextRole.caption2,
                    display: false,
                    weight: AppTextWeight.bold,
                  )
                  .copyWith(
                    color: context.insightColor(const Color(0xFF64748B)),
                  ),
            ),
            Text(
              hasObservationCounts
                  ? '$observations observation${observations == 1 ? '' : 's'}'
                  : 'Count unavailable',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.resolve(
                AppTextRole.caption2,
                display: false,
              ).copyWith(color: context.insightColor(const Color(0xFF64748B))),
            ),
          ],
        ),
      ),
      Gap.w4,
      Text(
        '$value%',
        textAlign: TextAlign.end,
        style: AppTextStyles.resolve(
          AppTextRole.compactLabel,
          display: false,
          weight: AppTextWeight.bold,
        ).copyWith(color: context.insightTheme.textPrimary),
      ),
    ],
  );
}

class _FoodImpactDonutPainter extends CustomPainter {
  _FoodImpactDonutPainter({
    required this.positiveRatio,
    required this.neutralRatio,
    required this.negativeRatio,
    required this.unknownRatio,
    required this.positiveColor,
    required this.neutralColor,
    required this.negativeColor,
    required this.unknownColor,
  });

  final double positiveRatio;
  final double neutralRatio;
  final double negativeRatio;
  final double unknownRatio;
  final Color positiveColor;
  final Color neutralColor;
  final Color negativeColor;
  final Color unknownColor;

  @override
  void paint(Canvas canvas, Size size) {
    final strokeWidth = size.width * 0.15;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;
    final total = positiveRatio + neutralRatio + negativeRatio + unknownRatio;
    if (total <= 0) {
      paint.color = unknownColor;
      canvas.drawArc(rect, 0, 2 * math.pi, false, paint);
      return;
    }

    var start = -math.pi / 2;
    void segment(double ratio, Color color) {
      if (ratio <= 0) return;
      paint.color = color;
      final sweep = 2 * math.pi * ratio / total;
      canvas.drawArc(rect, start, sweep, false, paint);
      start += sweep;
    }

    segment(positiveRatio, positiveColor);
    segment(neutralRatio, neutralColor);
    segment(negativeRatio, negativeColor);
    segment(unknownRatio, unknownColor);
  }

  @override
  bool shouldRepaint(covariant _FoodImpactDonutPainter old) =>
      old.positiveRatio != positiveRatio || old.neutralRatio != neutralRatio || old.negativeRatio != negativeRatio || old.unknownRatio != unknownRatio;
}
