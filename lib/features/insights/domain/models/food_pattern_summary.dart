import 'package:gutgood/core/models/insights/pattern_detail_explanation.dart';
import 'package:gutgood/core/models/journal/food_event_linking.dart';
import 'package:gutgood/core/models/journal/meal_log.dart';
import 'package:gutgood/core/models/scans/scan_result.dart';

/// A deterministic snapshot of what was present in a user's confirmed food
/// logs. It makes no symptom or health-cause claims.
class FoodPatternSummary {
  const FoodPatternSummary({this.meals = const []});

  factory FoodPatternSummary.fromLogs({required List<MealLog> meals, required List<ScanResult> scans, required DateTime now}) {
    final validMeals = meals.where((meal) => !meal.createdAt.isAfter(now) && !meal.eventTime.isAfter(now)).toList();
    final validScans = scans.where((scan) => !scan.createdAt.isAfter(now)).toList();
    final confirmedMeals = confirmedFoodMeals(meals: validMeals, scans: validScans);
    final entries = <FoodPatternMeal>[
      for (final meal in confirmedMeals) FoodPatternMeal.fromMeal(meal, scan: validScans.where((scan) => meal.representsScanId(scan.scanId)).firstOrNull),
      for (final scan in standaloneScanRecords(meals: confirmedMeals, scans: validScans)) FoodPatternMeal.fromScan(scan),
    ]..sort((a, b) => b.eventTime.compareTo(a.eventTime));

    return FoodPatternSummary(meals: entries.toList(growable: false));
  }

  static const domain = 'food_patterns';
  static const minimumMealCount = 3;

  final List<FoodPatternMeal> meals;

  bool get isReady => meals.length >= minimumMealCount;
  int get mealCount => meals.length;
  int get mealsWithProtein => meals.where((meal) => meal.includesProtein).length;
  int get mealsWithFiber => meals.where((meal) => meal.includesFiber).length;
  int get mealsWithIngredientData => meals.where((meal) => meal.hasIngredientData).length;
  int get mealsWithAddedSugarIngredients => meals.where((meal) => meal.addedSugarIngredients.isNotEmpty).length;

  String? get addedSugarObservation {
    final available = mealsWithIngredientData;
    if (available == 0) return null;
    final count = mealsWithAddedSugarIngredients;
    return 'Ingredient details listed added-sugar ingredients in $count of $available meals.';
  }

  /// Creates optional food ideas from the gaps in the logged meals, then
  /// filters them against the user's saved sensitivities. Goal labels only
  /// affect which gap is addressed first.
  List<FoodToTryInstead> suggestions({List<String> goals = const [], List<String> sensitivities = const [], bool shuffle = true}) {
    if (!isReady) return const [];

    final normalizedGoals = goals.map(_normalize).toSet();
    final normalizedSensitivities = sensitivities.map(_normalize).toSet();
    final proteinGap = mealsWithProtein < mealCount;
    final fiberGap = mealsWithFiber < mealCount;
    final proteinFirst = normalizedGoals.any((goal) => goal.contains('gym') || goal.contains('performance') || goal.contains('weight'));
    final fiberFirst = normalizedGoals.any((goal) => goal.contains('gut') || goal.contains('fiber') || goal.contains('fibre') || goal.contains('cleaner'));

    final categories = <String>[];
    if (proteinGap && (proteinFirst || !fiberFirst)) categories.add('protein');
    if (fiberGap && fiberFirst) categories.add('fiber');
    if (fiberGap && !categories.contains('fiber')) categories.add('fiber');
    if (proteinGap && !categories.contains('protein')) categories.add('protein');
    if (categories.isEmpty) categories.addAll(proteinFirst ? ['protein', 'fiber'] : ['fiber', 'protein']);

    final proteinFoods = <FoodToTryInstead>[
      const FoodToTryInstead(name: 'Lentils', description: 'Protein + fiber'),
      if (!normalizedSensitivities.contains('eggs')) const FoodToTryInstead(name: 'Eggs', description: 'Protein source'),
      if (!normalizedSensitivities.contains('soy')) const FoodToTryInstead(name: 'Tofu', description: 'Plant protein'),
      const FoodToTryInstead(name: 'Chicken', description: 'Protein source'),
      if (!normalizedSensitivities.contains('dairy')) const FoodToTryInstead(name: 'Plain yogurt', description: 'Protein source'),
      if (!normalizedSensitivities.contains('fish')) const FoodToTryInstead(name: 'Salmon', description: 'Protein + Omega-3'),
      if (!normalizedSensitivities.contains('soy')) const FoodToTryInstead(name: 'Edamame', description: 'Plant protein'),
      const FoodToTryInstead(name: 'Chickpeas', description: 'Protein + fiber'),
      const FoodToTryInstead(name: 'Turkey', description: 'Lean protein source'),
      if (!normalizedSensitivities.contains('dairy')) const FoodToTryInstead(name: 'Cottage cheese', description: 'Protein source'),
      if (!normalizedSensitivities.contains('soy')) const FoodToTryInstead(name: 'Tempeh', description: 'Fermented plant protein'),
      const FoodToTryInstead(name: 'Quinoa', description: 'Protein + fiber'),
    ];
    final fiberFoods = <FoodToTryInstead>[
      const FoodToTryInstead(name: 'Berries', description: 'Fiber source'),
      const FoodToTryInstead(name: 'Chia seeds', description: 'Fiber source'),
      const FoodToTryInstead(name: 'Broccoli', description: 'Fiber source'),
      const FoodToTryInstead(name: 'Black beans', description: 'Protein + fiber'),
      if (!normalizedSensitivities.contains('gluten')) const FoodToTryInstead(name: 'Oatmeal', description: 'Whole grains'),
      const FoodToTryInstead(name: 'Avocado', description: 'Fiber + healthy fats'),
      const FoodToTryInstead(name: 'Sweet potatoes', description: 'Fiber + antioxidants'),
      const FoodToTryInstead(name: 'Flaxseeds', description: 'Fiber + Omega-3'),
      const FoodToTryInstead(name: 'Spinach', description: 'Fiber + micronutrients'),
      const FoodToTryInstead(name: 'Asparagus', description: 'Prebiotic fiber'),
      const FoodToTryInstead(name: 'Apples', description: 'Fiber + pectin'),
      const FoodToTryInstead(name: 'Pears', description: 'Fiber source'),
    ];
    final candidates = <FoodToTryInstead>[];
    if (categories.contains('protein') && categories.contains('fiber')) {
      candidates
        ..add(proteinFoods.first)
        ..add(fiberFoods.first)
        ..addAll(proteinFirst ? [...proteinFoods.skip(1), ...fiberFoods.skip(1)] : [...fiberFoods.skip(1), ...proteinFoods.skip(1)]);
    } else if (categories.contains('protein')) {
      candidates.addAll(proteinFoods);
    } else {
      candidates.addAll(fiberFoods);
    }

    final loggedFoods = meals.expand((meal) => meal.foods).map(_normalize).where((food) => food.isNotEmpty).toList();
    final seen = <String>{};
    final validCandidates = <FoodToTryInstead>[];

    // Primary Pass: Un-logged foods matching categories
    for (final candidate in candidates) {
      final key = _normalize(candidate.name);
      if (seen.contains(key) || loggedFoods.any((food) => food.contains(key))) continue;
      if (_conflicts(candidate.name, normalizedSensitivities)) continue;
      seen.add(key);
      validCandidates.add(candidate);
    }

    // Fallback Pass 1: If user has logged most/all primary items, include safe candidate foods even if previously logged
    if (validCandidates.length < 3) {
      for (final candidate in candidates) {
        final key = _normalize(candidate.name);
        if (seen.contains(key)) continue;
        if (_conflicts(candidate.name, normalizedSensitivities)) continue;
        seen.add(key);
        validCandidates.add(candidate);
        if (validCandidates.length >= 3) break;
      }
    }

    // Fallback Pass 2: Additional safe gut-friendly staples if pool is still under 3
    if (validCandidates.length < 3) {
      final fallbackStaples = <FoodToTryInstead>[
        const FoodToTryInstead(name: 'Avocado', description: 'Fiber + healthy fats'),
        const FoodToTryInstead(name: 'Chia seeds', description: 'Fiber source'),
        const FoodToTryInstead(name: 'Lentils', description: 'Protein + fiber'),
        const FoodToTryInstead(name: 'Quinoa', description: 'Protein + fiber'),
        const FoodToTryInstead(name: 'Berries', description: 'Fiber source'),
        const FoodToTryInstead(name: 'Spinach', description: 'Fiber + micronutrients'),
        const FoodToTryInstead(name: 'Broccoli', description: 'Fiber source'),
        if (!normalizedSensitivities.contains('gluten')) const FoodToTryInstead(name: 'Oatmeal', description: 'Whole grains'),
        const FoodToTryInstead(name: 'Sweet potatoes', description: 'Fiber + antioxidants'),
      ];
      for (final staple in fallbackStaples) {
        final key = _normalize(staple.name);
        if (seen.contains(key)) continue;
        if (_conflicts(staple.name, normalizedSensitivities)) continue;
        seen.add(key);
        validCandidates.add(staple);
        if (validCandidates.length >= 3) break;
      }
    }

    if (shuffle) {
      validCandidates.shuffle();
    }

    return validCandidates.take(3).toList();
  }

  static bool _conflicts(String food, Set<String> sensitivities) {
    final value = _normalize(food);
    if (sensitivities.contains('sugar') && RegExp(r'\b(berries|banana|apple|pear|orange|fruit|honey|sugar|syrup)\b').hasMatch(value)) return true;
    if (sensitivities.contains('sesame') && RegExp(r'\b(seed|seeds|chia|flax)\b').hasMatch(value)) return true;
    if (sensitivities.contains('dairy') && RegExp(r'\b(yogurt|yoghurt|milk|cheese|cream)\b').hasMatch(value)) return true;
    if (sensitivities.contains('eggs') && RegExp(r'\beggs?\b').hasMatch(value)) return true;
    if (sensitivities.contains('soy') && RegExp(r'\b(tofu|soy|soya)\b').hasMatch(value)) return true;
    if (sensitivities.contains('gluten') && RegExp(r'\b(oats?|oatmeal|wheat|barley|rye)\b').hasMatch(value)) return true;
    if (sensitivities.contains('legumes') && RegExp(r'\b(lentils?|beans?)\b').hasMatch(value)) return true;
    if (sensitivities.contains('fish') && RegExp(r'\b(fish|salmon|tuna)\b').hasMatch(value)) return true;
    if (sensitivities.contains('shellfish') && RegExp(r'\b(shrimp|prawn|crab|lobster)\b').hasMatch(value)) return true;
    if ((sensitivities.contains('tree nuts') || sensitivities.contains('peanuts') || sensitivities.contains('nuts')) &&
        RegExp(r'\b(almond|almonds|walnut|walnuts|cashew|cashews|pecan|pecans|hazelnut|hazelnuts|pistachio|pistachios|peanut|peanuts|nut|nuts)\b').hasMatch(value)) {
      return true;
    }
    return false;
  }

  static String _normalize(String value) => value.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), ' ').trim();
}

class FoodPatternMeal {
  FoodPatternMeal._({required this.eventTime, required this.foods, required this.foodTags, required this.scan});

  factory FoodPatternMeal.fromMeal(MealLog meal, {ScanResult? scan}) => FoodPatternMeal._(
    eventTime: meal.eventTime,
    foods: _unique([...meal.items, if (scan != null && meal.items.isEmpty) scan.productName, ...?scan?.ingredients.map((ingredient) => ingredient.name)]),
    foodTags: meal.foodTags,
    scan: scan,
  );

  factory FoodPatternMeal.fromScan(ScanResult scan) =>
      FoodPatternMeal._(eventTime: scan.createdAt, foods: _unique([scan.productName, ...scan.ingredients.map((ingredient) => ingredient.name)]), foodTags: scan.foodTags, scan: scan);

  final DateTime eventTime;
  final List<String> foods;
  final List<String> foodTags;
  final ScanResult? scan;

  String? get imageUrl => scan?.userImageUrl ?? scan?.imageUrl;
  bool get hasIngredientData => scan?.ingredients.isNotEmpty == true;

  List<String> get addedSugarIngredients {
    if (scan == null) return const [];
    final matchedNames = scan!.ingredients
        .where((ingredient) => _addedSugarIngredient.hasMatch(ingredient.name) || _addedSugarIngredient.hasMatch(ingredient.impact))
        .map((ingredient) => ingredient.name.trim())
        .where((name) => name.isNotEmpty)
        .toSet()
        .toList(growable: false);
    if (matchedNames.isNotEmpty) return matchedNames;

    if (scan!.effectiveNutrientLevels.sugars == 'high' || _sweetFood.hasMatch(foods.join(' '))) {
      final sweetFoods = foods.where((f) => _sweetFood.hasMatch(f) || _addedSugarIngredient.hasMatch(f)).toList(growable: false);
      if (sweetFoods.isNotEmpty) return sweetFoods;
    }

    return const [];
  }

  bool get includesProtein {
    if (foodTags.map(FoodPatternSummary._normalize).any((tag) => tag == 'legumes' || tag == 'protein')) return true;
    final protein = scan?.nutrients?.proteins;
    if (scan?.nutritionEstimated == false && protein != null && protein > 0) return true;
    return _proteinFood.hasMatch(foods.join(' '));
  }

  bool get includesFiber {
    if (foodTags.map(FoodPatternSummary._normalize).any((tag) => tag == 'high fiber' || tag == 'whole grains' || tag == 'legumes')) return true;
    final fiber = scan?.nutrients?.fiber;
    if (scan?.nutritionEstimated == false && fiber != null && fiber > 0) return true;
    return _fiberFood.hasMatch(foods.join(' '));
  }

  static List<String> _unique(Iterable<String> values) {
    final seen = <String>{};
    return values.map((value) => value.trim()).where((value) => value.isNotEmpty && seen.add(FoodPatternSummary._normalize(value))).toList(growable: false);
  }
}

final _proteinFood = RegExp(
  r'\b(chicken|turkey|beef|pork|lamb|fish|salmon|tuna|shrimp|egg|eggs|tofu|tempeh|edamame|lentils?|beans?|chickpeas?|peas|yogurt|yoghurt|milk|cheese|paneer|quinoa|peanuts?|almonds?|walnuts?|cashews?|seeds?|protein)\b',
  caseSensitive: false,
);

final _fiberFood = RegExp(
  r'\b(oats?|oatmeal|chia|flax|lentils?|beans?|chickpeas?|peas|berries|strawberries|raspberries|blackberries|blueberries|apples?|pears?|oranges?|broccoli|spinach|kale|carrots?|sweet potatoes?|brown rice|quinoa|whole[- ]grain|vegetables?(?!\s+oil)|fiber|fibre)\b',
  caseSensitive: false,
);

final _addedSugarIngredient = RegExp(r'\b(added sugar|sugar|cane sugar|brown sugar|corn syrup|syrup|honey|agave|molasses|dextrose|glucose|fructose|maltose)\b', caseSensitive: false);

final _sweetFood = RegExp(r'\b(chocolate|cake|tart|dessert|candy|cookie|cookies|brownie|donut|doughnut|ice cream|pastry|curd|sweetened|sweet)\b', caseSensitive: false);
