import 'package:gutgood/core/data/additive_concern_db.dart';
import 'package:gutgood/core/models/scans/scan_result.dart';
import 'package:gutgood/core/scoring/yuka_score.dart';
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
    final isBarcodeScan = scan.isBarcodeScan;
    final hasOfficialProductGrade = (scan.nutriscore?.trim().isNotEmpty == true) || scan.nutriscoreScore != null || nutriscore?.trim().isNotEmpty == true || nutriscoreScore != null;
    final isVisualPhotoScan = !isBarcodeScan && !hasOfficialProductGrade;

    // Visual photo scans (meals, plated food, packaged product photos, etc.)
    // preserve the AI model's score so the scan card score matches the rating
    // written in AI chat prose. Official barcode database scans or scans with
    // explicit Nutri-Score label grades continue to use the Yuka engine.
    if (isVisualPhotoScan) {
      if (scan.scoreAvailable || scan.score > 0) {
        final effectiveScore = scan.score > 0 ? scan.score : (scan.scoreAvailable ? scan.score : 50);

        onDiagnostic?.call('ScannerRepository: food-photo intrinsic score $effectiveScore');
        return scan.copyWith(
          score: effectiveScore,
          scoreAvailable: true,
          scoreEstimated: scan.scoreEstimated,
          impact: scan.impact.trim().isNotEmpty ? scan.impact : 'Provisional visual score: based on food photo analysis.',
        );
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
      if (scan.scoreAvailable && scan.score > 0) {
        onDiagnostic?.call('ScannerRepository: engine had partial/no inputs — keeping model score ${scan.score}');
        return scan.copyWith(scoreAvailable: true, scoreEstimated: true);
      }
      final reason = ModelUtils.unscorableReason(miscTags) ?? breakdown.explanation;
      return scan.copyWith(
        score: 0,
        scoreAvailable: false,
        scoreEstimated: false,
        impact: reason.isNotEmpty ? reason : 'Score unavailable: there is not enough reliable nutrition information to calculate one.',
      );
    }

    final score = breakdown.score;
    onDiagnostic?.call('ScannerRepository: engine score $score (nutrition ${breakdown.nutritionSubscore}, additives ${breakdown.additiveSubscore}, organic ${breakdown.organicSubscore})');

    return scan.copyWith(score: score, scoreAvailable: true, scoreEstimated: breakdown.scoreEstimated, impact: refreshExplanation || scan.impact.isEmpty ? breakdown.explanation : scan.impact);
  }
}
