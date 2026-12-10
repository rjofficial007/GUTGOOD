import 'package:gutgood/core/utils/responsive.dart';
import 'package:material_ui/material_ui.dart';

export 'package:gutgood/core/utils/insight_pattern_visuals.dart';

/// Canonical display title for a pattern category supported by the detector.
/// Returns null for non-pattern or unsupported categories.
String? insightPatternCategoryTitle(String type) {
  final normalized = type.trim().toLowerCase().replaceAll(RegExp('[_-]+'), ' ').replaceAll(RegExp(r'\s+'), ' ');
  if (normalized.isEmpty) return null;
  return switch (normalized) {
    'bloating' || 'bloat' => 'Bloating',
    'energy' || 'energetic' => 'Energy',
    'headache' || 'headaches' => 'Headaches',
    'digestion' || 'digestive' => 'Digestion',
    'fullness' || 'satiety' => 'Fullness',
    'sleep' => 'Sleep',
    'acne' || 'breakout' || 'skin' => 'Acne',
    'cramps' || 'cramp' || 'period cramps' => 'Period Cramps',
    'pms' || 'premenstrual' => 'PMS',
    'constipation' => 'Constipation',
    'nausea' || 'vomiting' => 'Nausea',
    'gas' || 'flatulence' => 'Gas',
    'diarrhea' || 'diarrhoea' => 'Diarrhea',
    'acid reflux' || 'reflux' || 'heartburn' => 'Acid Reflux',
    'brain fog' || 'foggy' => 'Brain Fog',
    'food cravings' || 'cravings' || 'craving' => 'Food Cravings',
    _ => normalized.split(' ').map((word) => word.isEmpty ? word : '${word[0].toUpperCase()}${word.substring(1)}').join(' '),
  };
}

/// A short, user-facing name for a detected response, shared by the feed and
/// its detail page so the selected observation keeps one consistent title.
String insightPatternTitle({required String type, String? reaction}) {
  final response = (reaction ?? '').trim().toLowerCase().replaceAll(RegExp('[_-]+'), ' ').replaceAll(RegExp(r'\s+'), ' ');

  final knownResponse = switch (response) {
    'satiety' => 'Feeling satisfied',
    'hunger' => 'Hunger',
    'high energy' => 'Higher energy',
    'energy drop' => 'Energy dip',
    'digestive discomfort' => 'Digestive discomfort',
    'interrupted sleep' => 'Interrupted sleep',
    'poor sleep' => 'Poor sleep',
    'good sleep' || 'better sleep' => 'Better sleep',
    'bloating' => 'Bloating',
    'headache' => 'Headache',
    'migraine' => 'Migraine',
    _ => null,
  };
  if (knownResponse != null) return knownResponse;

  if (response.isNotEmpty) {
    return response.split(' ').map((word) => word.isEmpty ? word : '${word[0].toUpperCase()}${word.substring(1)}').join(' ');
  }

  final normalizedType = type.trim().toLowerCase().replaceAll(RegExp('[_-]+'), ' ');
  return switch (normalizedType) {
    'digestion' || 'digestive' => 'Digestive discomfort',
    'bloating' || 'bloat' => 'Bloating',
    'energy' => 'Energy changes',
    'headache' || 'headaches' => 'Headache',
    'fullness' || 'satiety' => 'Fullness',
    'sleep' => 'Sleep changes',
    '' => 'Food observation',
    _ => normalizedType.split(' ').map((word) => word.isEmpty ? word : '${word[0].toUpperCase()}${word.substring(1)}').join(' '),
  };
}

/// Shared color and surface tokens used by the active score and observation cards.
abstract final class PatternSurface {
  static bool isDark(BuildContext context) => Theme.of(context).brightness == Brightness.dark;

  static Color ink(BuildContext context) => isDark(context) ? const Color(0xFFF5F7FA) : const Color(0xFF181A2C);

  static Color faint(BuildContext context) => isDark(context) ? const Color(0xFF8D96A5) : const Color(0xFF8A8E9E);

  static Color card(BuildContext context) => isDark(context) ? const Color(0xFF121316) : Colors.white;

  static List<BoxShadow> softShadow(BuildContext context) =>
      isDark(context) ? const [] : [BoxShadow(color: const Color(0xFF141828).withValues(alpha: 0.07), blurRadius: 26.w, offset: Offset(0, 10.w))];
}
