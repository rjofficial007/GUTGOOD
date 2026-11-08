part of 'symptom_detail_screen.dart';

/// Symptom metrics presentation components.

class _SymptomMetricsRow extends StatelessWidget {
  const _SymptomMetricsRow({required this.symptom});
  final SymptomLog symptom;

  @override
  Widget build(BuildContext context) {
    final metrics = <Widget>[];
    final accent = insightPatternVisual(symptom.symptom).accent;
    if (symptom.energyLevel != null) {
      metrics.add(_MetricCard(icon: AppIcons.zap, color: accent, value: '${symptom.energyLevel}/10', label: 'Energy'));
    }
    if (symptom.mood != null && symptom.mood!.isNotEmpty) {
      metrics.add(_MetricCard(icon: AppIcons.smile, color: accent, value: symptom.mood!, label: 'Mood'));
    }
    if (symptom.sleep != null && symptom.sleep!.isNotEmpty) {
      metrics.add(_MetricCard(icon: AppIcons.moon, color: accent, value: symptom.sleep!, label: 'Sleep'));
    }
    if (metrics.isEmpty) return const SizedBox.shrink();

    return Row(
      children: [
        for (var i = 0; i < metrics.length; i++) ...[
          if (i > 0) Gap.w8,
          Expanded(child: metrics[i]),
        ],
      ],
    );
  }
}
