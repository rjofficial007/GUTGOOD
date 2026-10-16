import 'package:gutgood/core/models/models.dart';

/// Small data derivations shared by personalized observation detail views.
abstract final class ObservationInsightData {
  static int? parseScoreDelta(String? raw) {
    if (raw == null) return null;
    final cleaned = raw.replaceAll(RegExp(r'[^0-9+\-]'), '');
    if (cleaned.isEmpty || cleaned == '+' || cleaned == '-') return null;
    return int.tryParse(cleaned);
  }

  static String reactionTime(AIInsight insight, BodyPattern? pattern) {
    final savedValue = insight.watch?.reactionTime;
    if (savedValue != null && savedValue.isNotEmpty && savedValue.toLowerCase() != 'n/a' && savedValue != '—') {
      return savedValue;
    }
    if (pattern == null || pattern.occurrences.isEmpty) return 'Still learning your patterns';

    final counts = <String, int>{};
    for (final occurrence in pattern.occurrences) {
      final value = occurrence.timeAfter.trim();
      if (value.isNotEmpty && value.toLowerCase() != 'n/a' && value != '—') {
        counts[value] = (counts[value] ?? 0) + 1;
      }
    }
    if (counts.isEmpty) return 'Still learning your patterns';
    return counts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
  }
}
