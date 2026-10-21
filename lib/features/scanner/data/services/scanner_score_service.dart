import 'package:gutgood/core/ai/protocol/ai_constants.dart';
import 'package:gutgood/core/data/additive_concern_db.dart';
import 'package:gutgood/core/models/scans/scan_result.dart';
import 'package:gutgood/core/utils/model_utils.dart';
import 'package:gutgood/core/utils/yuka_score.dart';

/// Optional diagnostic sink supplied by the infrastructure caller.
///
/// Scoring remains deterministic and free of logging dependencies; the
/// repository can continue sending the same diagnostics to `AppLogger`.
typedef ScannerDiagnosticLogger = void Function(Object? message);

/// Applies the deterministic scanner score and sensitivity overlays.
///
/// This is deliberately separate from [ScannerRepositoryImpl]'s orchestration
/// of Open Food Facts, AI, Firestore, analytics, and persistence. It has no
/// network, Firebase, Flutter, or storage dependencies and can be tested with
/// plain scan fixtures.
class ScannerScoreService {
  const ScannerScoreService();

  int? _existingMealScore(ScanResult scan) {
    if (scan.category != 'meal' && scan.category != 'food') return null;
    final raw = scan.rawData;
    final nestedScan = raw?['scan'];
    final meal = nestedScan is Map && nestedScan['meal'] is Map
        ? ModelUtils.parseMap(nestedScan['meal'])
        : ModelUtils.parseMap(raw?['meal']);
    final balance = ModelUtils.parseMap(meal['balance']);
    final levels =
        scan.nutrientLevels?.toMap() ??
        ModelUtils.parseMap(
          nestedScan is Map ? nestedScan['nutrientLevels'] : null,
        );
    const informativeValues = {'high', 'moderate', 'low', 'good', 'poor'};
    final hasBalanceEvidence = ['protein', 'fiber'].any(
      (key) =>
          informativeValues.contains(balance[key]?.toString().toLowerCase()),
    );
    final hasLevelEvidence = levels.values.any(
      (value) => informativeValues.contains(value?.toString().toLowerCase()),
    );
    final nova = int.tryParse(scan.novaGroup ?? '');
    final hasEvidence =
        nova != null ||
        hasBalanceEvidence ||
        hasLevelEvidence ||
        scan.isOrganic != null;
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
  List<String> reflagWithSensitivities(
    ScanResult scan,
    List<String> sensitivities,
  ) {
    final flags = <String>{...scan.flaggedIngredients};
    if (sensitivities.isEmpty) return flags.toList();

    final haystacks = [
      ...scan.ingredients.map((ingredient) => ingredient.name),
      ...scan.additiveItems,
      if (scan.allergens != null) scan.allergens!,
    ].map((value) => value.toLowerCase()).toList();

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
    bool? isOrganic,
    bool deferToModelWhenNoData = false,
    bool refreshExplanation = false,
    List<String>? miscTags,
    ScannerDiagnosticLogger? onDiagnostic,
  }) {
    final isFoodPhoto = scan.source?.toUpperCase() == ImageMode.food;
    final isPackagedFoodSource = {
      ImageMode.productBarcode,
      ImageMode.packagedProduct,
      ImageMode.ingredientsLabel,
      ImageMode.nutritionLabel,
    }.contains(scan.source?.toUpperCase());
    final isMealAnalysis =
        scan.category?.toLowerCase() == 'meal' ||
        (scan.category?.toLowerCase() == 'food' &&
            !scan.isBarcodeScan &&
            !isPackagedFoodSource);

    // Meal analyses use the existing meal estimate rules: their nutrient
    // values may be per pictured portion or typical serving, so the
    // packaged-food Nutri-Score engine's per-100 g thresholds do not apply.
    // A real model score is preserved; missing/default zero scores can be
    // recovered only from actual meal signals, otherwise they stay unavailable.
    if (isFoodPhoto || isMealAnalysis) {
      if (scan.scoreAvailable) {
        onDiagnostic?.call(
          'ScannerRepository: preserving food-photo model score ${scan.score}',
        );
        return scan;
      }
      final mealScore = _existingMealScore(scan);
      if (mealScore != null) {
        onDiagnostic?.call(
          'ScannerRepository: recovered missing food-photo score from meal evidence: $mealScore',
        );
        return scan.copyWith(
          score: mealScore,
          scoreAvailable: true,
          impact:
              'Estimated from the identified meal and its available processing, balance, and nutrient signals; recipe and portion details may add uncertainty.',
        );
      }
      return scan.copyWith(
        scoreAvailable: false,
        impact:
            'Score unavailable: there is not enough reliable food or nutrition evidence to calculate one.',
      );
    }

    final resolvedAdditives = <String>{
      ...?additiveItems,
      ...scan.additiveItems,
    };
    final additiveConcerns = AdditiveConcernDb.resolveAll(resolvedAdditives);
    final resolvedEnergy = energyKcal ?? scan.nutrients?.calories;
    final resolvedSugar = sugarG ?? scan.nutrients?.sugars;

    final breakdown = YukaScore.evaluate(
      nutriscore: nutriscore ?? scan.nutriscore,
      nutriscoreScore: nutriscoreScore ?? scan.nutriscoreScore,
      energyKcal: energyKcal ?? scan.nutrients?.calories,
      fiberG: fiberG ?? scan.nutrients?.fiber,
      proteinG: proteinG ?? scan.nutrients?.proteins,
      sugarG: sugarG ?? scan.nutrients?.sugars,
      saltG: saltG ?? scan.nutrients?.salt,
      saturatedFatG: saturatedFatG ?? scan.nutrients?.saturatedFat,
      additiveConcerns: additiveConcerns,
      isOrganic: isOrganic ?? scan.isOrganic,
      novaGroup: novaGroup ?? int.tryParse(scan.novaGroup ?? ''),
      isBeverage: YukaScore.isBeverageCategory(scan.category),
      isWater: YukaScore.isPlainWater(
        productName: scan.productName,
        category: scan.category,
        energyKcal: resolvedEnergy,
        sugarG: resolvedSugar,
      ),
      areAdditivesUnreliable:
          miscTags?.any(
            (tag) => tag.toLowerCase().contains('ingredients-to-be-completed'),
          ) ??
          false,
    );

    // If no deterministic inputs exist, keep a valid model estimate. Missing
    // or malformed scores remain unavailable; never turn them into 0 or a
    // neutral 50. This also preserves a real model score of exactly zero.
    if (!breakdown.hasData) {
      if (scan.scoreAvailable) {
        onDiagnostic?.call(
          'ScannerRepository: engine had no usable inputs — keeping model score ${scan.score}',
        );
        if (deferToModelWhenNoData) {
          return scan.copyWith(
            impact:
                'Provisional visual score: there is not enough nutrition data to explain exact point deductions.',
          );
        }
        return scan;
      }
      final reason = ModelUtils.unscorableReason(miscTags);
      return scan.copyWith(
        scoreAvailable: false,
        impact:
            reason ??
            'Score unavailable: there is not enough reliable nutrition information to calculate one.',
      );
    }

    final score = breakdown.score;
    onDiagnostic?.call(
      'ScannerRepository: engine score $score (nutrition ${breakdown.nutritionSubscore}, additives ${breakdown.additiveSubscore}, organic ${breakdown.organicSubscore})',
    );

    return scan.copyWith(
      score: score,
      scoreAvailable: true,
      impact: refreshExplanation || scan.impact.isEmpty
          ? breakdown.explanation
          : scan.impact,
    );
  }
}
