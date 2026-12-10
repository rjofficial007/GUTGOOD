import 'package:equatable/equatable.dart';
import 'package:gutgood/core/utils/model_utils.dart';

class SwapSource extends Equatable {
  const SwapSource({required this.foodId, required this.name, this.imageUrl, this.isComponent = false});

  factory SwapSource.fromMap(Map<String, dynamic> map) => SwapSource(
    foodId: (map['foodId'] ?? map['id'] ?? '').toString(),
    name: (map['name'] ?? map['food'] ?? '').toString(),
    imageUrl: map['imageUrl']?.toString(),
    isComponent: map['isComponent'] == true,
  );

  final String foodId;
  final String name;
  final String? imageUrl;
  final bool isComponent;

  String? get effectiveImageUrl => isComponent ? null : imageUrl;

  Map<String, dynamic> toMap() => {'foodId': foodId, 'name': name, 'imageUrl': imageUrl, if (isComponent) 'isComponent': isComponent};

  @override
  List<Object?> get props => [foodId, name, imageUrl, isComponent];
}

class SwapBenefit extends Equatable {
  const SwapBenefit({required this.title, required this.description, required this.icon});

  factory SwapBenefit.fromMap(Map<String, dynamic> map) =>
      SwapBenefit(title: (map['title'] ?? '').toString(), description: (map['description'] ?? '').toString(), icon: (map['icon'] ?? 'leaf').toString());

  final String title;
  final String description;
  final String icon;

  Map<String, dynamic> toMap() => {'title': title, 'description': description, 'icon': icon};

  @override
  List<Object?> get props => [title, description, icon];
}

class SwapNutrition extends Equatable {
  const SwapNutrition({this.calories, this.protein, this.totalFat, this.carbohydrates, this.servingSize, this.basis, this.rawMap = const {}});

  factory SwapNutrition.fromMap(Map<String, dynamic> map) => SwapNutrition(
    calories: map['calories'] is num ? (map['calories'] as num).toInt() : int.tryParse(map['calories']?.toString() ?? ''),
    protein: map['protein']?.toString(),
    totalFat: (map['totalFat'] ?? map['total_fat'])?.toString(),
    carbohydrates: (map['carbohydrates'] ?? map['carbs'] ?? map['totalCarbohydrate'])?.toString(),
    servingSize: (map['servingSize'] ?? map['serving_size'])?.toString(),
    basis: map['basis']?.toString(),
    rawMap: Map<String, dynamic>.unmodifiable(map),
  );

  factory SwapNutrition.fromJson(Map<String, dynamic> json) => SwapNutrition.fromMap(json);

  final int? calories;
  final String? protein;
  final String? totalFat;
  final String? carbohydrates;
  final String? servingSize;
  final String? basis;
  final Map<String, dynamic> rawMap;

  bool get hasData => rawMap.isNotEmpty || [protein, totalFat, carbohydrates, servingSize].any((value) => value?.trim().isNotEmpty == true) || calories != null;

  Map<String, dynamic> toMap() {
    final map = Map<String, dynamic>.from(rawMap);
    if (calories != null) map['calories'] = calories;
    if (protein != null) map['protein'] = protein;
    if (totalFat != null) map['totalFat'] = totalFat;
    if (carbohydrates != null) map['carbohydrates'] = carbohydrates;
    if (servingSize != null) map['servingSize'] = servingSize;
    if (basis != null) map['basis'] = basis;
    return map;
  }

  Map<String, dynamic> toJson() => toMap();

  SwapNutrition copyWith({
    int? calories,
    String? protein,
    String? totalFat,
    String? carbohydrates,
    String? servingSize,
    String? basis,
    Map<String, dynamic>? rawMap,
  }) {
    final updatedRaw = Map<String, dynamic>.from(rawMap ?? this.rawMap);
    if (calories != null) updatedRaw['calories'] = calories;
    if (protein != null) updatedRaw['protein'] = protein;
    if (totalFat != null) updatedRaw['totalFat'] = totalFat;
    if (carbohydrates != null) updatedRaw['carbohydrates'] = carbohydrates;
    if (servingSize != null) updatedRaw['servingSize'] = servingSize;
    if (basis != null) updatedRaw['basis'] = basis;

    return SwapNutrition(
      calories: calories ?? this.calories,
      protein: protein ?? this.protein,
      totalFat: totalFat ?? this.totalFat,
      carbohydrates: carbohydrates ?? this.carbohydrates,
      servingSize: servingSize ?? this.servingSize,
      basis: basis ?? this.basis,
      rawMap: Map<String, dynamic>.unmodifiable(updatedRaw),
    );
  }

  @override
  List<Object?> get props => [calories, protein, totalFat, carbohydrates, servingSize, basis, rawMap];
}

class SwapIngredient extends Equatable {
  const SwapIngredient({required this.name, this.description = '', this.imageKeyword});

  factory SwapIngredient.fromMap(Map<String, dynamic> map) =>
      SwapIngredient(name: (map['name'] ?? '').toString().trim(), description: (map['description'] ?? map['benefit'] ?? '').toString().trim(), imageKeyword: map['imageKeyword']?.toString().trim());

  final String name;
  final String description;
  final String? imageKeyword;

  Map<String, dynamic> toMap() => {'name': name, 'description': description, 'imageKeyword': imageKeyword};

  @override
  List<Object?> get props => [name, description, imageKeyword];
}

/// AI-enriched benefits, ingredients, nutrition, and a contextual tip cached
/// separately from the lightweight swap-card recommendation.
class SwapDetailEnrichment extends Equatable {
  const SwapDetailEnrichment({this.benefits = const [], this.ingredients = const [], this.nutrition = const SwapNutrition(), this.gutGoodTip = ''});

  factory SwapDetailEnrichment.fromMap(Map<String, dynamic> map) => SwapDetailEnrichment(
    benefits: ModelUtils.parseModelList<SwapBenefit>(
      map['benefits'] ?? map['structuredBenefits'],
      SwapBenefit.fromMap,
    ).where((benefit) => benefit.title.trim().isNotEmpty && benefit.description.trim().isNotEmpty).take(3).toList(),
    ingredients: _parseIngredients(map['ingredients']),
    nutrition: map['nutrition'] is Map ? SwapNutrition.fromMap(ModelUtils.parseMap(map['nutrition'])) : const SwapNutrition(),
    gutGoodTip: (map['gutGoodTip'] ?? map['tip'] ?? '').toString().trim(),
  );

  static List<SwapIngredient> _parseIngredients(Object? value) {
    if (value is! List) return const [];
    return value.whereType<Map>().map((item) => SwapIngredient.fromMap(Map<String, dynamic>.from(item))).where((ingredient) => ingredient.name.isNotEmpty).take(6).toList();
  }

  final List<SwapBenefit> benefits;
  final List<SwapIngredient> ingredients;
  final SwapNutrition nutrition;
  final String gutGoodTip;

  bool get hasIngredients => ingredients.isNotEmpty;
  bool get hasBenefits => benefits.length >= 3;
  bool get hasGutGoodTip => gutGoodTip.trim().isNotEmpty;

  Map<String, dynamic> toMap() => {
    'benefits': benefits.map((benefit) => benefit.toMap()).toList(),
    'ingredients': ingredients.map((ingredient) => ingredient.toMap()).toList(),
    'nutrition': nutrition.toMap(),
    'gutGoodTip': gutGoodTip,
  };

  @override
  List<Object?> get props => [benefits, ingredients, nutrition, gutGoodTip];
}

class SwapAlternative extends Equatable {
  const SwapAlternative({
    required this.foodId,
    required this.name,
    this.imageUrl,
    this.imageKeyword,
    this.reason,
    this.tag,
    this.badge,
    this.isBlackBadge = false,
    this.barcode,
    this.nutriscore,
    this.impactLevel = 'unknown',
    this.category = '',
    this.benefitTags = const [],
    this.benefits = const [],
    this.replaces,
    this.whyBetterOption,
    this.nutrition = const SwapNutrition(),
  });

  factory SwapAlternative.fromMap(Map<String, dynamic> map) {
    final rawBenefitTags = ModelUtils.parseList<String>(map['benefitTags'] ?? map['benefits'] ?? []);
    final rawTag = map['tag']?.toString();
    final tag = (rawTag != null && rawTag.isNotEmpty) ? rawTag : (rawBenefitTags.isNotEmpty ? rawBenefitTags.first : 'TRY THIS');

    return SwapAlternative(
      foodId: (map['foodId'] ?? map['id'] ?? map['barcode'] ?? map['name'] ?? map['title'] ?? '').toString(),
      name: (map['name'] ?? map['food'] ?? map['title'] ?? '').toString(),
      imageUrl: map['imageUrl']?.toString(),
      imageKeyword: map['imageKeyword']?.toString(),
      reason: (map['reason'] ?? map['subtitle'])?.toString(),
      tag: tag,
      badge: map['badge']?.toString(),
      isBlackBadge: ModelUtils.parseBool(map['isBlackBadge']),
      barcode: map['barcode']?.toString(),
      nutriscore: map['nutriscore']?.toString(),
      impactLevel: map['impactLevel']?.toString() ?? 'unknown',
      category: (map['category'] ?? map['badge'])?.toString() ?? '',
      benefitTags: rawBenefitTags,
      benefits: ModelUtils.parseModelList<SwapBenefit>(map['structuredBenefits'] ?? map['whyItWorks'], SwapBenefit.fromMap),
      replaces: map['replaces']?.toString(),
      whyBetterOption: map['whyBetterOption']?.toString() ?? map['whyBetter']?.toString(),
      nutrition: map['nutrition'] is Map ? SwapNutrition.fromMap(ModelUtils.parseMap(map['nutrition'])) : const SwapNutrition(),
    );
  }

  final String foodId;
  final String name;
  final String? imageUrl;
  final String? imageKeyword;
  final String? reason;
  final String? tag;
  final String? badge;
  final bool isBlackBadge;
  final String? barcode;
  final String? nutriscore;
  final String impactLevel;
  final String category;
  final List<String> benefitTags;
  final List<SwapBenefit> benefits;
  final String? replaces;
  final String? whyBetterOption;
  final SwapNutrition nutrition;

  /// Compact representation persisted with chat/scan swap cards. Detail-only
  /// data belongs in [SwapDetailEnrichment] and is loaded on demand.
  Map<String, dynamic> toCardMap() => {
    'foodId': foodId,
    'name': name,
    'title': name,
    'imageUrl': imageUrl,
    'imageKeyword': imageKeyword,
    'reason': reason,
    'subtitle': reason,
    if (tag != null) 'tag': tag,
    'badge': badge,
    'isBlackBadge': isBlackBadge,
    'barcode': barcode,
    'nutriscore': nutriscore,
    'impactLevel': impactLevel,
    'category': category,
    'benefitTags': benefitTags,
    if (replaces?.trim().isNotEmpty == true) 'replaces': replaces,
    if (whyBetterOption != null) 'whyBetterOption': whyBetterOption,
  };

  Map<String, dynamic> toMap() => {
    ...toCardMap(),
    if (benefits.isNotEmpty) 'structuredBenefits': benefits.map((b) => b.toMap()).toList(),
    if (nutrition.toMap().isNotEmpty) 'nutrition': nutrition.toMap(),
  };

  @override
  List<Object?> get props => [
    foodId,
    name,
    imageUrl,
    imageKeyword,
    reason,
    tag,
    badge,
    isBlackBadge,
    barcode,
    nutriscore,
    impactLevel,
    category,
    benefitTags,
    benefits,
    replaces,
    whyBetterOption,
    nutrition,
  ];
}

class FoodSwap extends Equatable {
  const FoodSwap({required this.id, required this.source, this.alternatives = const [], this.relatedPatternId});

  factory FoodSwap.fromMap(Map<String, dynamic> map) {
    final parsedAlternatives = ModelUtils.parseModelList<SwapAlternative>(map['alternatives'], SwapAlternative.fromMap);

    return FoodSwap(
      id: (map['id'] ?? '').toString(),
      source: map['source'] is Map<String, dynamic> ? SwapSource.fromMap(map['source'] as Map<String, dynamic>) : SwapSource(foodId: '', name: map['source']?.toString() ?? ''),
      alternatives: parsedAlternatives,
      relatedPatternId: map['relatedPatternId']?.toString(),
    );
  }

  final String id;
  final SwapSource source;
  final List<SwapAlternative> alternatives;
  final String? relatedPatternId;

  Map<String, dynamic> toMap() => {'id': id, 'source': source.toMap(), 'alternatives': alternatives.map((e) => e.toMap()).toList(), 'relatedPatternId': relatedPatternId};

  @override
  List<Object?> get props => [id, source, alternatives, relatedPatternId];
}
