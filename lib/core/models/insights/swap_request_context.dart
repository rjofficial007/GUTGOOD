import 'package:equatable/equatable.dart';
import 'package:gutgood/core/utils/model_utils.dart';

/// Strongly-typed context for food swap generation and Firestore caching.
class SwapRequestContext extends Equatable {
  const SwapRequestContext({
    required this.sourceFood,
    this.alternativeFood,
    this.category,
    this.swapReason,
    this.whyBetterOption,
    this.benefitTags = const [],
    this.nutritionBasis,
    this.personalization,
  });

  factory SwapRequestContext.fromMap(Map<String, dynamic> map) => SwapRequestContext(
    sourceFood: (map['source_food'] ?? map['sourceFood'] ?? '').toString().trim(),
    alternativeFood: (map['alternative_food'] ?? map['alternativeFood'])?.toString().trim(),
    category: map['category']?.toString().trim(),
    swapReason: (map['swap_reason'] ?? map['swapReason'])?.toString().trim(),
    whyBetterOption: (map['why_better_option'] ?? map['whyBetterOption'])?.toString().trim(),
    benefitTags: ModelUtils.parseList<String>(map['benefit_tags'] ?? map['benefitTags']),
    nutritionBasis: (map['nutrition_basis'] ?? map['nutritionBasis'])?.toString().trim(),
    personalization: map['personalization'] is Map ? Map<String, Object?>.from(map['personalization'] as Map) : null,
  );

  factory SwapRequestContext.fromJson(Map<String, dynamic> json) => SwapRequestContext.fromMap(json);

  final String sourceFood;
  final String? alternativeFood;
  final String? category;
  final String? swapReason;
  final String? whyBetterOption;
  final List<String> benefitTags;
  final String? nutritionBasis;
  final Map<String, Object?>? personalization;

  Map<String, Object?> toMap() => {
    'source_food': sourceFood,
    if (alternativeFood != null) 'alternative_food': alternativeFood,
    if (category != null) 'category': category,
    if (swapReason != null) 'swap_reason': swapReason,
    if (whyBetterOption != null) 'why_better_option': whyBetterOption,
    if (benefitTags.isNotEmpty) 'benefit_tags': benefitTags,
    if (nutritionBasis != null) 'nutrition_basis': nutritionBasis,
    if (personalization != null) 'personalization': personalization,
  };

  Map<String, Object?> toJson() => toMap();

  /// Returns prompt payload with 'personalization' omitted if present.
  Map<String, Object?> toPromptMap() => toMap()..remove('personalization');

  SwapRequestContext copyWith({
    String? sourceFood,
    String? alternativeFood,
    String? category,
    String? swapReason,
    String? whyBetterOption,
    List<String>? benefitTags,
    String? nutritionBasis,
    Map<String, Object?>? personalization,
  }) => SwapRequestContext(
    sourceFood: sourceFood ?? this.sourceFood,
    alternativeFood: alternativeFood ?? this.alternativeFood,
    category: category ?? this.category,
    swapReason: swapReason ?? this.swapReason,
    whyBetterOption: whyBetterOption ?? this.whyBetterOption,
    benefitTags: benefitTags ?? this.benefitTags,
    nutritionBasis: nutritionBasis ?? this.nutritionBasis,
    personalization: personalization ?? this.personalization,
  );

  @override
  List<Object?> get props => [sourceFood, alternativeFood, category, swapReason, whyBetterOption, benefitTags, nutritionBasis, personalization];
}
