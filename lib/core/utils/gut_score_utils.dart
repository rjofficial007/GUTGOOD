import 'package:material_ui/material_ui.dart';

/// Single source of truth for GutGood score band classifications.
/// Recommended GutGood scoring scale:
/// • 80–100: Excellent (High nutritional quality)
/// • 60–79:  Good (Provides meaningful nutritional benefits)
/// • 50–59:  Moderate (Mixed nutritional quality)
/// • 25–49:  Limited (Less nutritious, occasional choices)
/// • 0–24:   Very limited (Minimal nutritional value)
enum GutScoreBand {
  excellent(
    minScore: 80,
    maxScore: 100,
    label: 'Excellent',
    description: 'High nutritional quality',
    color: Color(0xFF10B981),
  ),
  good(
    minScore: 60,
    maxScore: 79,
    label: 'Good',
    description: 'Provides meaningful nutritional benefits',
    color: Color(0xFF84CC16),
  ),
  moderate(
    minScore: 50,
    maxScore: 59,
    label: 'Moderate',
    description: 'Mixed nutritional quality',
    color: Color(0xFFEAB308),
  ),
  limited(
    minScore: 25,
    maxScore: 49,
    label: 'Limited',
    description: 'Less nutritious, occasional choices',
    color: Color(0xFFF97316),
  ),
  veryLimited(
    minScore: 0,
    maxScore: 24,
    label: 'Very limited',
    description: 'Minimal nutritional value',
    color: Color(0xFFEF4444),
  );

  const GutScoreBand({
    required this.minScore,
    required this.maxScore,
    required this.label,
    required this.description,
    required this.color,
  });

  final int minScore;
  final int maxScore;
  final String label;
  final String description;
  final Color color;

  // Backward compatibility aliases for legacy callers
  static const GutScoreBand great = good;
  static const GutScoreBand fair = limited;
  static const GutScoreBand bad = veryLimited;

  static GutScoreBand fromScore(int score) {
    final clamped = score.clamp(0, 100);
    if (clamped >= 80) return GutScoreBand.excellent;
    if (clamped >= 60) return GutScoreBand.good;
    if (clamped >= 50) return GutScoreBand.moderate;
    if (clamped >= 25) return GutScoreBand.limited;
    return GutScoreBand.veryLimited;
  }
}

class GutScoreUtils {
  // Product scoring lives in `yuka_score.dart` (Yuka-style 60/30/10).
  // This file keeps only the band/label helpers.

  static String getStatus(int score) => GutScoreBand.fromScore(score).label;

  static String getDescription(int score) => GutScoreBand.fromScore(score).description;

  static Color getScoreColor(int score) => GutScoreBand.fromScore(score).color;

  static String getStatusColor(int score) {
    final band = GutScoreBand.fromScore(score);
    if (band == GutScoreBand.excellent || band == GutScoreBand.good) return 'green';
    if (band == GutScoreBand.moderate || band == GutScoreBand.limited) return 'orange';
    return 'red';
  }
}
