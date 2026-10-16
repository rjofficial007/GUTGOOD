import 'package:flutter/material.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';

/// Static skeletons respect reduced motion and avoid an endless shimmer.
enum InsightLoadingVariant { forYou, patterns, foodImpact, weeklyRecap }

class InsightLoadingState extends StatelessWidget {
  const InsightLoadingState({super.key, this.label = 'Loading insights', this.variant = InsightLoadingVariant.forYou});

  final String label;
  final InsightLoadingVariant variant;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final card = isDark ? const Color(0xFF171717) : Colors.white;
    final skeleton = isDark ? const Color(0xFF303030) : const Color(0xFFEAEAEA);
    final border = isDark ? const Color(0xFF303030) : const Color(0xFFE8E8E8);

    return Semantics(
      label: label,
      liveRegion: true,
      child: ExcludeSemantics(
        child: _buildVariant(context, card: card, skeleton: skeleton, border: border),
      ),
    );
  }

  Widget _buildVariant(BuildContext context, {required Color card, required Color skeleton, required Color border}) => switch (variant) {
    InsightLoadingVariant.forYou => _buildForYou(context, card: card, skeleton: skeleton, border: border),
    InsightLoadingVariant.patterns => _buildPatterns(context, card: card, skeleton: skeleton, border: border),
    InsightLoadingVariant.foodImpact => _buildFoodImpact(context, card: card, skeleton: skeleton, border: border),
    InsightLoadingVariant.weeklyRecap => _buildWeeklyRecap(context, card: card, skeleton: skeleton, border: border),
  };

  Widget _buildForYou(BuildContext context, {required Color card, required Color skeleton, required Color border}) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _card(
        card: card,
        border: border,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _line(context, 220, 20, color: skeleton),
            const SizedBox(height: 10),
            _line(context, double.infinity, 12, color: skeleton),
            const SizedBox(height: 8),
            _line(context, 190, 12, color: skeleton),
            const SizedBox(height: 22),
            _chartBars(skeleton),
          ],
        ),
      ),
      const SizedBox(height: 14),
      for (var i = 0; i < 2; i++) ...[_summaryRow(context, card: card, skeleton: skeleton, border: border), if (i == 0) const SizedBox(height: 12)],
    ],
  );

  Widget _buildPatterns(BuildContext context, {required Color card, required Color skeleton, required Color border}) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var i = 0; i < 3; i++) ...[
        _card(
          card: card,
          border: border,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(width: 20, height: 2, color: skeleton),
                  const SizedBox(width: 8),
                  _line(context, 110, 11, color: skeleton),
                ],
              ),
              const SizedBox(height: 16),
              _line(context, 190, 18, color: skeleton),
              const SizedBox(height: 8),
              _line(context, double.infinity, 11, color: skeleton),
              const SizedBox(height: 7),
              _line(context, 220, 11, color: skeleton),
              const SizedBox(height: 16),
              Row(children: [_pill(skeleton, width: 82), const SizedBox(width: 8), _pill(skeleton, width: 64)]),
            ],
          ),
        ),
        if (i < 2) const SizedBox(height: 12),
      ],
    ],
  );

  Widget _buildFoodImpact(BuildContext context, {required Color card, required Color skeleton, required Color border}) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _card(
        card: card,
        border: border,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _line(context, 170, 16, color: skeleton),
            const SizedBox(height: 8),
            _line(context, double.infinity, 10, color: skeleton),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  width: 110,
                  height: 110,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: skeleton, width: 14),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    children: [
                      for (var i = 0; i < 4; i++) ...[
                        Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(color: skeleton, shape: BoxShape.circle),
                            ),
                            const SizedBox(width: 6),
                            Expanded(child: _line(context, double.infinity, 9, color: skeleton)),
                          ],
                        ),
                        const SizedBox(height: 8),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      for (var i = 0; i < 2; i++) ...[_summaryRow(context, card: card, skeleton: skeleton, border: border), if (i == 0) const SizedBox(height: 12)],
      const SizedBox(height: 12),
      _summaryRow(context, card: card, skeleton: skeleton, border: border),
    ],
  );

  Widget _buildWeeklyRecap(BuildContext context, {required Color card, required Color skeleton, required Color border}) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _card(
        card: card,
        border: border,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(child: _pill(skeleton, width: 100)),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(color: skeleton, shape: BoxShape.circle),
                ),
                const SizedBox(width: 10),
                Expanded(child: _line(context, 150, 12, color: skeleton)),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                for (var i = 0; i < 3; i++) ...[Expanded(child: _summaryMetric(context, skeleton)), if (i < 2) const SizedBox(width: 8)],
              ],
            ),
            const SizedBox(height: 18),
            _chartBars(skeleton),
          ],
        ),
      ),
      const SizedBox(height: 14),
      for (var i = 0; i < 3; i++) ...[_summaryRow(context, card: card, skeleton: skeleton, border: border), if (i < 2) const SizedBox(height: 12)],
    ],
  );

  Widget _summaryRow(BuildContext context, {required Color card, required Color skeleton, required Color border}) => _card(
    card: card,
    border: border,
    padding: const EdgeInsets.all(18),
    child: Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(color: skeleton, borderRadius: BorderRadius.circular(14)),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _line(context, 130, 12, color: skeleton),
              const SizedBox(height: 9),
              _line(context, double.infinity, 10, color: skeleton),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _summaryMetric(BuildContext context, Color skeleton) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(color: skeleton.withAlpha(55), borderRadius: BorderRadius.circular(12)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _line(context, 44, 16, color: skeleton),
        const SizedBox(height: 8),
        _line(context, double.infinity, 9, color: skeleton),
      ],
    ),
  );

  Widget _chartBars(Color skeleton) => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      for (final height in [24.0, 36.0, 29.0, 48.0, 40.0, 58.0, 46.0])
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: Container(
              height: height,
              decoration: BoxDecoration(color: skeleton, borderRadius: BorderRadius.circular(6)),
            ),
          ),
        ),
    ],
  );

  Widget _pill(Color color, {required double width}) => Container(
    width: width,
    height: 22,
    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(100)),
  );

  Widget _card({required Color card, required Color border, required EdgeInsets padding, required Widget child}) => Container(
    width: double.infinity,
    padding: padding,
    decoration: BoxDecoration(
      color: card,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: border),
    ),
    child: child,
  );

  Widget _line(BuildContext context, double width, double height, {required Color color}) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8)),
  );
}

class InsightTrendBadge extends StatelessWidget {
  const InsightTrendBadge({super.key, required this.delta});
  final int? delta;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final value = delta;
    final positive = value != null && value > 0;
    final negative = value != null && value < 0;
    final color = negative
        ? colors.error
        : positive
        ? colors.primary
        : colors.onSurfaceVariant;
    final label = value == null
        ? 'No comparison yet'
        : value == 0
        ? 'No change'
        : '${positive ? '+' : ''}$value pts';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: color.withValues(alpha: .10), borderRadius: BorderRadius.circular(12)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            positive
                ? Icons.trending_up
                : negative
                ? Icons.trending_down
                : Icons.remove,
            size: 18,
            color: color,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(color: color, fontWeight: AppTextWeight.semibold.fontWeight),
            ),
          ),
        ],
      ),
    );
  }
}
