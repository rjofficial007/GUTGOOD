import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/core/constants/app_assets.dart';
import 'package:gutgood/core/utils/insight_pattern_visuals.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('insightPatternVisual matches stomach hurt to purple gut theme', () {
    final visual = insightPatternVisual('stomach hurt');

    expect(visual.iconAsset, AppAssets.patternGut);
    expect(visual.accent, const Color(0xFF9479DC));
    expect(visual.background, const Color(0xFFF0E9FF));
  });

  test('insightPatternVisual matches headache to coral theme', () {
    final visual = insightPatternVisual('headache');

    expect(visual.iconAsset, AppAssets.patternHeadache);
    expect(visual.accent, const Color(0xFFF16F60));
    expect(visual.background, const Color(0xFFFDE8E4));
  });

  test('insightPatternVisual matches Gen Z symptom additions', () {
    expect(insightPatternVisual('acne').iconAsset, AppAssets.patternAcne);
    expect(insightPatternVisual('breakouts').iconAsset, AppAssets.patternAcne);

    expect(insightPatternVisual('period cramps').iconAsset, AppAssets.patternCramps);
    expect(insightPatternVisual('cramps').iconAsset, AppAssets.patternCramps);

    expect(insightPatternVisual('pms').iconAsset, AppAssets.patternPms);

    expect(insightPatternVisual('constipation').iconAsset, AppAssets.patternConstipation);

    expect(insightPatternVisual('nausea').iconAsset, AppAssets.patternNausea);

    expect(insightPatternVisual('gas').iconAsset, AppAssets.patternGas);

    expect(insightPatternVisual('diarrhea').iconAsset, AppAssets.patternDiarrhea);

    expect(insightPatternVisual('acid reflux').iconAsset, AppAssets.patternAcidReflux);
    expect(insightPatternVisual('heartburn').iconAsset, AppAssets.patternAcidReflux);

    expect(insightPatternVisual('brain fog').iconAsset, AppAssets.patternBrainFog);

    expect(insightPatternVisual('food cravings').iconAsset, AppAssets.patternFoodCravings);
  });

  test('insightPatternVisual matches sleep and energy categories including low energy and difficulty sleeping', () {
    expect(insightPatternVisual('fatigue').iconAsset, AppAssets.patternEnergy);
    expect(insightPatternVisual('low energy').iconAsset, AppAssets.patternEnergy);
    expect(insightPatternVisual('poor energy').iconAsset, AppAssets.patternEnergy);
    expect(insightPatternVisual('tired').iconAsset, AppAssets.patternEnergy);
    expect(insightPatternVisual('exhausted').iconAsset, AppAssets.patternEnergy);

    expect(insightPatternVisual('poor sleep').iconAsset, AppAssets.patternSleep);
    expect(insightPatternVisual('difficulty sleeping').iconAsset, AppAssets.patternSleep);
    expect(insightPatternVisual('trouble sleeping').iconAsset, AppAssets.patternSleep);
    expect(insightPatternVisual('bad sleep').iconAsset, AppAssets.patternSleep);
    expect(insightPatternVisual('insomnia').iconAsset, AppAssets.patternSleep);
  });
}
