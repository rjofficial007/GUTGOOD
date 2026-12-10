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

  // Acne / Breakouts — Rose/Pink
  if (value.contains('acne') || value.contains('breakout') || value.contains('pimple') || value.contains('skin flare')) {
    return (accent: const Color(0xFFE96A8D), background: const Color(0xFFFDE8EE), iconAsset: AppAssets.patternAcne);
  }

  // Period Cramps / Cramps — Coral/Red
  if (value.contains('cramp')) {
    return (accent: const Color(0xFFE96B56), background: const Color(0xFFFDE8E4), iconAsset: AppAssets.patternCramps);
  }

  // PMS / Menstrual Symptoms — Warm Coral Rose (matches new pattern_pms.webp)
  if (value.contains('pms') || value.contains('premenstrual') || value.contains('menstrual')) {
    return (accent: const Color(0xFFE96150), background: const Color(0xFFFDE8E4), iconAsset: AppAssets.patternPms);
  }

  // Constipation — Terracotta / Warm Peach
  if (value.contains('constipat')) {
    return (accent: const Color(0xFFD97346), background: const Color(0xFFFFECE2), iconAsset: AppAssets.patternConstipation);
  }

  // Nausea — Green
  if (value.contains('nausea') || value.contains('nauseous') || value.contains('queasy') || value.contains('vomit')) {
    return (accent: const Color(0xFF68A94E), background: const Color(0xFFEAF5DF), iconAsset: AppAssets.patternNausea);
  }

  // Gas — Orange
  if (value.contains('gas') || value.contains('flatulence') || value.contains('gassy') || value.contains('burp') || value.contains('belch')) {
    return (accent: const Color(0xFFE98158), background: const Color(0xFFFFEADD), iconAsset: AppAssets.patternGas);
  }

  // Diarrhea — Blue
  if (value.contains('diarrhea') || value.contains('diarrhoea') || value.contains('loose stool') || value.contains('runny stool')) {
    return (accent: const Color(0xFF36A9D5), background: const Color(0xFFE2F4FB), iconAsset: AppAssets.patternDiarrhea);
  }

  // Acid Reflux / Heartburn — Gold/Amber
  if (value.contains('reflux') || value.contains('heartburn') || value.contains('acid')) {
    return (accent: const Color(0xFFE9A836), background: const Color(0xFFFFF5D6), iconAsset: AppAssets.patternAcidReflux);
  }

  // Brain Fog / Mental Clarity — Purple
  if (value.contains('brain fog') || value.contains('foggy') || value.contains('concentrat') || value.contains('cloudy head')) {
    return (accent: const Color(0xFF9479DC), background: const Color(0xFFF0E9FF), iconAsset: AppAssets.patternBrainFog);
  }

  // Food Cravings / Cravings — Rose Pink
  if (value.contains('craving') || value.contains('crav')) {
    return (accent: const Color(0xFFE95E8B), background: const Color(0xFFFDE8EE), iconAsset: AppAssets.patternFoodCravings);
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

  // Energy / Fatigue / Low Energy — Yellow
  if (value.contains('energetic') ||
      value.contains('energy') ||
      value.contains('positive') ||
      value.contains('support') ||
      value.contains('fatigue') ||
      value.contains('low energy') ||
      value.contains('poor energy') ||
      value.contains('tired') ||
      value.contains('exhausted') ||
      value.contains('sluggish') ||
      value.contains('drained') ||
      value.contains('no energy') ||
      value.contains('lack of energy')) {
    return (accent: const Color(0xFFF5B91F), background: const Color(0xFFFFF5D6), iconAsset: AppAssets.patternEnergy);
  }

  // Headache / Head Pain — Coral
  if (value.contains('head') || value.contains('migraine') || value.contains('headache')) {
    return (accent: const Color(0xFFF16F60), background: const Color(0xFFFDE8E4), iconAsset: AppAssets.patternHeadache);
  }

  // Sleep / Poor Sleep / Difficulty Sleeping — Purple
  if (value.contains('sleep') ||
      value.contains('poor sleep') ||
      value.contains('bad sleep') ||
      value.contains('difficulty sleeping') ||
      value.contains('trouble sleeping') ||
      value.contains('insomnia') ||
      value.contains('restless') ||
      value.contains('slept poorly')) {
    return (accent: const Color(0xFF9479DC), background: const Color(0xFFF0E9FF), iconAsset: AppAssets.patternSleep);
  }

  // Gut & Stomach Discomfort — Purple (matches pattern_gut.webp purple icon)
  if (value.contains('gut') || value.contains('stomach') || value.contains('abdominal') || value.contains('indigest') || value.contains('upset stomach') || value.contains('bowel')) {
    return (accent: const Color(0xFF9479DC), background: const Color(0xFFF0E9FF), iconAsset: AppAssets.patternGut);
  }

  // Default Custom / Body Signal Pattern — Lavender Purple
  return (accent: const Color(0xFF9479DC), background: const Color(0xFFF0E9FF), iconAsset: AppAssets.patternGut);
}
