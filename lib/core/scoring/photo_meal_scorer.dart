import 'package:gutgood/core/ai/protocol/ai_constants.dart';
import 'package:gutgood/core/constants/app_config_data.dart';
import 'package:gutgood/core/data/additive_concern_db.dart';
import 'package:gutgood/core/models/scans/scan_result.dart';
import 'package:gutgood/core/scoring/barcode_product_scorer.dart';
import 'package:gutgood/core/utils/model_utils.dart';

/// Optional diagnostic sink supplied by the infrastructure caller.
///
/// Scoring remains deterministic and free of logging dependencies; the
/// repository can continue sending the same diagnostics to `AppLogger`.
typedef ScannerDiagnosticLogger = void Function(Object? message);

/// Applies the deterministic scanner score and sensitivity overlays to food photo scans.
///
/// This is deliberately separate from [ScannerRepositoryImpl]'s orchestration
/// of Open Food Facts, AI, Firestore, analytics, and persistence. It has no
/// network, Firebase, Flutter, or storage dependencies and can be tested with
/// plain scan fixtures.
class ScannerScoreService {
  const ScannerScoreService();

  int? _existingMealScore(ScanResult scan) {
    final cat = scan.category?.toLowerCase();
    final isFoodOrMeal = cat == 'meal' || cat == 'food' || scan.source?.toUpperCase() == 'FOOD';
    if (!isFoodOrMeal) return null;
    final raw = scan.rawData;
    final nestedScan = raw?['scan'];
    final meal = nestedScan is Map && nestedScan['meal'] is Map ? ModelUtils.parseMap(nestedScan['meal']) : ModelUtils.parseMap(raw?['meal']);
    final balance = ModelUtils.parseMap(meal['balance']);
    final levels = scan.nutrientLevels?.toMap() ?? ModelUtils.parseMap(nestedScan is Map ? nestedScan['nutrientLevels'] : null);
    const informativeValues = {'high', 'moderate', 'low', 'good', 'poor'};
    final hasBalanceEvidence = ['protein', 'fiber'].any((key) => informativeValues.contains(balance[key]?.toString().toLowerCase()));
    final hasLevelEvidence = levels.values.any((value) => informativeValues.contains(value?.toString().toLowerCase()));
    final nova = int.tryParse(scan.novaGroup ?? '');
    final hasEvidence = nova != null || hasBalanceEvidence || hasLevelEvidence || scan.isOrganic != null;
    if (!hasEvidence) return null;

    return ModelUtils.computeMealScore(
      novaGroup: nova,
      balance: hasBalanceEvidence ? balance : null,
      nutrientLevels: hasLevelEvidence ? levels : null,
      impactType: scan.impactType.name,
      isOrganic: scan.isOrganic,
    );
  }

  /// Adds current sensitivity matches without removing the model's existing
  /// flags. Union semantics preserve warnings the model may have inferred
  /// through synonyms while allowing newly configured sensitivities to appear
  /// on a cached scan.
  List<String> reflagWithSensitivities(ScanResult scan, List<String> sensitivities) {
    final flags = <String>{...scan.flaggedIngredients};
    if (sensitivities.isEmpty) return flags.toList();

    final haystacks = [...scan.ingredients.map((ingredient) => ingredient.name), ...scan.additiveItems, if (scan.allergens != null) scan.allergens!].map((value) => value.toLowerCase()).toList();

    for (final term in sensitivities) {
      final needle = term.toLowerCase().trim();
      if (needle.isEmpty) continue;
      if (haystacks.any((haystack) => haystack.contains(needle))) {
        flags.add(term);
      }
    }
    return flags.toList();
  }

  /// Applies the deterministic scoring engine whenever score inputs exist.
  /// Food photos and product scans follow the same calculation when their
  /// structured nutrition/ingredient evidence is sufficient.
  ///
  /// When trusted [nutriscore], [novaGroup], or nutrient values are supplied,
  /// they take precedence over values already present on [scan].
  ScanResult applyEngineScore(
    ScanResult scan, {
    String? nutriscore,
    int? nutriscoreScore,
    int? novaGroup,
    num? energyKcal,
    num? fiberG,
    num? proteinG,
    num? sugarG,
    num? saltG,
    num? saturatedFatG,
    List<String>? additiveItems,
    bool? additiveDataReliable,
    bool? isOrganic,
    bool? hasPackagedProductEvidence,
    bool useOnlyProvidedProductData = false,
    bool deferToModelWhenNoData = false,
    bool refreshExplanation = false,
    List<String>? miscTags,
    ScannerDiagnosticLogger? onDiagnostic,
  }) {
    final isFoodPhoto = scan.source?.toUpperCase() == ImageMode.food;
    final isPackagedFoodSource = {ImageMode.productBarcode, ImageMode.packagedProduct, ImageMode.ingredientsLabel, ImageMode.nutritionLabel}.contains(scan.source?.toUpperCase());
    final isMealAnalysis = scan.category?.toLowerCase() == 'meal' || (scan.category?.toLowerCase() == 'food' && !scan.isBarcodeScan && !isPackagedFoodSource);

    // Meal analyses use the existing meal estimate rules: their nutrient
    // values may be per pictured portion or typical serving, so the
    // packaged-food Nutri-Score engine's per-100 g thresholds do not apply.
    // A real model score is preserved; missing/default zero scores can be
    // recovered only from actual meal signals, otherwise they stay unavailable.
    if (isFoodPhoto || isMealAnalysis) {
      if (scan.scoreAvailable) {
        var effectiveScore = scan.score;

        // Sensitivity score penalties disabled/commented out for now
        /*
        final hasSensitivityConflict = scan.flaggedIngredients.isNotEmpty;

        if (hasSensitivityConflict) {
          if (AppConfigData.penalizeScoreForSensitivities) {
            // Apply 20 pt penalty if score was not already penalized below 50
            if (effectiveScore >= 60) {
              effectiveScore = (effectiveScore - 20).clamp(1, 100);
            }
          } else {
            // If penalty is disabled, recover pure intrinsic score
            if (effectiveScore < 60) {
              effectiveScore = (effectiveScore + 20).clamp(1, 100);
            }
          }
        }
        */

        onDiagnostic?.call('ScannerRepository: food-photo score $effectiveScore (penalizeSensitivities: ${AppConfigData.penalizeScoreForSensitivities})');
        return scan.copyWith(score: effectiveScore);
      }
      final mealScore = _existingMealScore(scan);
      if (mealScore != null) {
        onDiagnostic?.call('ScannerRepository: recovered missing food-photo score from meal evidence: $mealScore');
        return scan.copyWith(
          score: mealScore,
          scoreAvailable: true,
          impact: 'Estimated from the identified meal and its available processing, balance, and nutrient signals; recipe and portion details may add uncertainty.',
        );
      }
      return scan.copyWith(score: 0, scoreAvailable: false, scoreEstimated: false, impact: 'Score unavailable: there is not enough reliable food or nutrition evidence to calculate one.');
    }

    final resolvedAdditives = useOnlyProvidedProductData ? <String>{...?additiveItems} : <String>{...?additiveItems, ...scan.additiveItems};
    final additiveConcerns = AdditiveConcernDb.resolveAll(resolvedAdditives);
    final resolvedEnergy = useOnlyProvidedProductData ? energyKcal : energyKcal ?? scan.nutrients?.calories;
    final resolvedSugar = useOnlyProvidedProductData ? sugarG : sugarG ?? scan.nutrients?.sugars;
    final hasIncompleteIngredientTag = miscTags?.any((tag) => tag.toLowerCase().contains('ingredients-to-be-completed')) ?? false;
    final storedAdditiveDataReliability = additiveDataReliable ?? (useOnlyProvidedProductData ? null : scan.additiveDataReliable);
    final hasStoredIngredientEvidence = scan.ingredients.any((ingredient) => ingredient.name.trim().isNotEmpty);
    final resolvedAdditiveDataReliability = storedAdditiveDataReliability ?? (scan.isBarcodeScan && hasStoredIngredientEvidence ? true : null);
    final additivesUnreliable = hasIncompleteIngredientTag || resolvedAdditiveDataReliability == false || (resolvedAdditiveDataReliability == null && scan.isBarcodeScan);
    final resolvedNutriscore = useOnlyProvidedProductData ? nutriscore : nutriscore ?? scan.nutriscore;
    final resolvedNutriscoreScore = useOnlyProvidedProductData ? nutriscoreScore : nutriscoreScore ?? scan.nutriscoreScore;
    final resolvedFiber = useOnlyProvidedProductData ? fiberG : fiberG ?? scan.nutrients?.fiber;
    final resolvedProtein = useOnlyProvidedProductData ? proteinG : proteinG ?? scan.nutrients?.proteins;
    final resolvedSalt = useOnlyProvidedProductData ? saltG : saltG ?? scan.nutrients?.salt;
    final resolvedSaturatedFat = useOnlyProvidedProductData ? saturatedFatG : saturatedFatG ?? scan.nutrients?.saturatedFat;
    final resolvedOrganic = useOnlyProvidedProductData ? isOrganic : isOrganic ?? scan.isOrganic;
    final resolvedNovaGroup = useOnlyProvidedProductData ? novaGroup : novaGroup ?? int.tryParse(scan.novaGroup ?? '');

    final breakdown = YukaScore.evaluate(
      nutriscore: resolvedNutriscore,
      nutriscoreScore: resolvedNutriscoreScore,
      energyKcal: resolvedEnergy,
      fiberG: resolvedFiber,
      proteinG: resolvedProtein,
      sugarG: resolvedSugar,
      saltG: resolvedSalt,
      saturatedFatG: resolvedSaturatedFat,
      additiveConcerns: additiveConcerns,
      isOrganic: resolvedOrganic,
      novaGroup: resolvedNovaGroup,
      isBeverage: YukaScore.isBeverageCategory('${scan.foodType} ${scan.category ?? ''}'),
      isWater: YukaScore.isPlainWater(productName: scan.productName, category: '${scan.foodType} ${scan.category ?? ''}', energyKcal: resolvedEnergy, sugarG: resolvedSugar),
      areAdditivesUnreliable: additivesUnreliable,
    );

    // Packaged-food scores require nutrition evidence for the weighted
    // nutrition component. If a record has partial facts (e.g. calories,
    // NOVA, or additives), don't award neutral nutrition points or preserve a
    // model score as though the label were complete.
    if (!breakdown.scoreAvailable) {
      final hasPackagedEvidence = hasPackagedProductEvidence ?? breakdown.hasData;
      if ((isPackagedFoodSource || scan.isBarcodeScan) && hasPackagedEvidence) {
        final reason = ModelUtils.unscorableReason(miscTags) ?? breakdown.explanation;
        onDiagnostic?.call('ScannerRepository: packaged-food score unavailable because required nutrition evidence is missing');
        return scan.copyWith(score: 0, scoreAvailable: false, scoreEstimated: false, impact: reason);
      }

      // With no structured product facts at all, retain an existing model
      // estimate as before. This also preserves a genuine score of zero.
      if (scan.scoreAvailable) {
        onDiagnostic?.call('ScannerRepository: engine had no usable inputs — keeping model score ${scan.score}');
        if (deferToModelWhenNoData) {
          return scan.copyWith(impact: 'Provisional visual score: there is not enough nutrition data to explain exact point deductions.');
        }
        return scan;
      }
      final reason = ModelUtils.unscorableReason(miscTags);
      return scan.copyWith(
        score: 0,
        scoreAvailable: false,
        scoreEstimated: false,
        impact: reason ?? (breakdown.explanation.isNotEmpty ? breakdown.explanation : 'Score unavailable: there is not enough reliable nutrition information to calculate one.'),
      );
    }

    final score = breakdown.score;
    onDiagnostic?.call('ScannerRepository: engine score $score (nutrition ${breakdown.nutritionSubscore}, additives ${breakdown.additiveSubscore}, organic ${breakdown.organicSubscore})');

    return scan.copyWith(score: score, scoreAvailable: true, scoreEstimated: breakdown.scoreEstimated, impact: refreshExplanation || scan.impact.isEmpty ? breakdown.explanation : scan.impact);
  }
}
