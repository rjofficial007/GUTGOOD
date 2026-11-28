import 'package:equatable/equatable.dart';
import 'package:gutgood/core/utils/model_utils.dart';

/// Strongly-typed model representing the structured AI insight section
/// returned in the unified AI data block.
class StructuredInsight extends Equatable {
  const StructuredInsight({this.summary, this.positives = const [], this.concerns = const [], this.nutritionInsights = const [], this.personalizedInsights = const [], this.warnings = const []});

  factory StructuredInsight.fromMap(Map<String, dynamic> map) => StructuredInsight(
    summary: ModelUtils.parseString(map['summary']),
    positives: ModelUtils.parseModelList<InsightPositive>(map['positives'], InsightPositive.fromMap),
    concerns: ModelUtils.parseModelList<InsightConcern>(map['concerns'], InsightConcern.fromMap),
    nutritionInsights: ModelUtils.parseModelList<NutritionInsightItem>(map['nutritionInsights'] ?? map['nutrition_insights'], NutritionInsightItem.fromMap),
    personalizedInsights: ModelUtils.parseModelList<PersonalizedInsightItem>(map['personalizedInsights'] ?? map['personalized_insights'], PersonalizedInsightItem.fromMap),
    warnings: ModelUtils.parseList<String>(map['warnings']),
  );

  final String? summary;
  final List<InsightPositive> positives;
  final List<InsightConcern> concerns;
  final List<NutritionInsightItem> nutritionInsights;
  final List<PersonalizedInsightItem> personalizedInsights;
  final List<String> warnings;

  bool get isEmpty => (summary == null || summary!.isEmpty) && positives.isEmpty && concerns.isEmpty && nutritionInsights.isEmpty && personalizedInsights.isEmpty && warnings.isEmpty;

  bool get isNotEmpty => !isEmpty;

  Map<String, dynamic> toMap() => {
    if (summary != null) 'summary': summary,
    'positives': positives.map((e) => e.toMap()).toList(),
    'concerns': concerns.map((e) => e.toMap()).toList(),
    'nutritionInsights': nutritionInsights.map((e) => e.toMap()).toList(),
    'personalizedInsights': personalizedInsights.map((e) => e.toMap()).toList(),
    'warnings': warnings,
  };

  StructuredInsight copyWith({
    String? summary,
    List<InsightPositive>? positives,
    List<InsightConcern>? concerns,
    List<NutritionInsightItem>? nutritionInsights,
    List<PersonalizedInsightItem>? personalizedInsights,
    List<String>? warnings,
  }) => StructuredInsight(
    summary: summary ?? this.summary,
    positives: positives ?? this.positives,
    concerns: concerns ?? this.concerns,
    nutritionInsights: nutritionInsights ?? this.nutritionInsights,
    personalizedInsights: personalizedInsights ?? this.personalizedInsights,
    warnings: warnings ?? this.warnings,
  );

  @override
  List<Object?> get props => [summary, positives, concerns, nutritionInsights, personalizedInsights, warnings];
}

/// A positive highlight extracted by AI for a food or scan.
class InsightPositive extends Equatable {
  const InsightPositive({required this.title, required this.detail});

  factory InsightPositive.fromMap(Map<String, dynamic> map) => InsightPositive(title: ModelUtils.parseString(map['title']) ?? '', detail: ModelUtils.parseString(map['detail']) ?? '');

  final String title;
  final String detail;

  Map<String, dynamic> toMap() => {'title': title, 'detail': detail};

  @override
  List<Object?> get props => [title, detail];
}

/// A concern highlight extracted by AI for a food or scan.
class InsightConcern extends Equatable {
  const InsightConcern({required this.title, required this.detail, this.severity});

  factory InsightConcern.fromMap(Map<String, dynamic> map) =>
      InsightConcern(title: ModelUtils.parseString(map['title']) ?? '', detail: ModelUtils.parseString(map['detail']) ?? '', severity: ModelUtils.parseString(map['severity']));

  final String title;
  final String detail;
  final String? severity;

  Map<String, dynamic> toMap() => {'title': title, 'detail': detail, if (severity != null) 'severity': severity};

  @override
  List<Object?> get props => [title, detail, severity];
}

/// A nutrient-specific insight item.
class NutritionInsightItem extends Equatable {
  const NutritionInsightItem({required this.nutrient, required this.observation, required this.whyItMatters});

  factory NutritionInsightItem.fromMap(Map<String, dynamic> map) => NutritionInsightItem(
    nutrient: ModelUtils.parseString(map['nutrient']) ?? '',
    observation: ModelUtils.parseString(map['observation']) ?? '',
    whyItMatters: ModelUtils.parseString(map['whyItMatters'] ?? map['why_it_matters']) ?? '',
  );

  final String nutrient;
  final String observation;
  final String whyItMatters;

  Map<String, dynamic> toMap() => {'nutrient': nutrient, 'observation': observation, 'whyItMatters': whyItMatters};

  @override
  List<Object?> get props => [nutrient, observation, whyItMatters];
}

/// A personalized insight item based on user profile facts or past logs.
class PersonalizedInsightItem extends Equatable {
  const PersonalizedInsightItem({required this.observation, this.basedOn});

  factory PersonalizedInsightItem.fromMap(Map<String, dynamic> map) =>
      PersonalizedInsightItem(observation: ModelUtils.parseString(map['observation']) ?? '', basedOn: ModelUtils.parseString(map['basedOn'] ?? map['based_on']));

  final String observation;
  final String? basedOn;

  Map<String, dynamic> toMap() => {'observation': observation, if (basedOn != null) 'basedOn': basedOn};

  @override
  List<Object?> get props => [observation, basedOn];
}
