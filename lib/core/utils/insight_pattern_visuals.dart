import 'package:gutgood/core/constants/app_assets.dart';
import 'package:material_ui/material_ui.dart';

typedef InsightPatternVisual = ({Color accent, Color background, String iconAsset});

/// Resolves artwork and colors shared by insight pattern cards
/// and symptom rows.
///
/// Colors are matched to the GutGood pattern illustration palette.
InsightPatternVisual insightPatternVisual(String kind) {
  final value = kind.trim().toLowerCase().replaceAll(RegExp(r'[_\-]+'), ' ');

  // Food patterns — Green
  if (value.contains('food pattern')) {
    return (accent: const Color(0xFF68A94E), background: const Color(0xFFEAF5DF), iconAsset: AppAssets.patternFood);
  }

  // Bloating — Green
  if (value.contains('bloat')) {
    return (accent: const Color(0xFF79B957), background: const Color(0xFFEAF5DF), iconAsset: AppAssets.patternBloating);
  }

  // Fullness — Peach
  if (value.contains('full') || value.contains('satiet') || value.contains('satisf')) {
    return (accent: const Color(0xFFE98158), background: const Color(0xFFFFEADD), iconAsset: AppAssets.patternFullness);
  }

  // Digestion — Blue
  if (value.contains('digest')) {
    return (accent: const Color(0xFF36A9D5), background: const Color(0xFFE2F4FB), iconAsset: AppAssets.patternStomach);
  }

  // Energy — Yellow
  if (value.contains('energetic') || value.contains('energy') || value.contains('positive') || value.contains('support') || value.contains('fatigue')) {
    return (accent: const Color(0xFFF5B91F), background: const Color(0xFFFFF5D6), iconAsset: AppAssets.patternEnergy);
  }

  // Headache — Coral
  if (value.contains('head') || value.contains('migraine') || value.contains('pain')) {
    return (accent: const Color(0xFFF16F60), background: const Color(0xFFFDE8E4), iconAsset: AppAssets.patternHeadache);
  }

  // Sleep — Purple
  if (value.contains('sleep')) {
    return (accent: const Color(0xFF9479DC), background: const Color(0xFFF0E9FF), iconAsset: AppAssets.patternSleep);
  }

  // Default Gut Pattern — Green
  return (accent: const Color(0xFF79B957), background: const Color(0xFFEAF5DF), iconAsset: AppAssets.patternGut);
}
