import 'package:flutter/material.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/features/insights/old_insight/presentation/widgets/pattern_grid.dart';

/// Pattern presentation helpers used only by the archived Arc and Bento cards.
Color patternAccent(String type) => PatternCardStyle.forType(type).accentColor;
Color patternTone(String type) => PatternCardStyle.forType(type).cardBg;
IconData patternIcon(String type) => PatternCardStyle.forType(type).icon;

List<double> patternSeries(BodyPattern pattern) {
  final dates = <DateTime>[];
  for (final occurrence in pattern.occurrences) {
    final date = DateTime.tryParse(occurrence.date);
    if (date != null) dates.add(DateTime(date.year, date.month, date.day));
  }
  if (dates.length < 2) return const [];

  dates.sort();
  final start = dates.last.subtract(const Duration(days: 6));
  final buckets = List<double>.filled(7, 0);
  for (final date in dates) {
    final index = date.difference(start).inDays;
    if (index >= 0 && index < 7) buckets[index] += 1;
  }
  return buckets;
}
