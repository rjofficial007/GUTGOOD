import 'package:equatable/equatable.dart';
import 'package:gutgood/core/utils/date_time_utils.dart';

/// Cached AI copy layered onto one deterministic body-pattern observation.
class PatternDetailExplanation extends Equatable {
  const PatternDetailExplanation({
    required this.patternKey,
    required this.evidenceFingerprint,
    required this.whyItMatters,
    required this.tipsForYou,
    required this.foodsToTryInstead,
    required this.generatedAt,
    required this.promptVersion,
    this.model,
    this.personalizationFingerprint,
  });

  factory PatternDetailExplanation.fromMap(Map<String, dynamic> map) =>
      PatternDetailExplanation(
        patternKey: map['patternKey']?.toString() ?? '',
        evidenceFingerprint: map['evidenceFingerprint']?.toString() ?? '',
        whyItMatters: map['whyItMatters']?.toString() ?? '',
        tipsForYou: _parseItems(map['tipsForYou'], PatternTip.fromMap),
        foodsToTryInstead: _parseItems(
          map['foodsToTryInstead'],
          FoodToTryInstead.fromMap,
        ),
        generatedAt: DateTimeUtils.parse(map['generatedAt']),
        promptVersion: (map['promptVersion'] as num?)?.toInt() ?? 0,
        model: map['model']?.toString(),
        personalizationFingerprint: map['personalizationFingerprint']?.toString(),
      );

  final String patternKey;
  final String evidenceFingerprint;
  final String whyItMatters;
  final List<PatternTip> tipsForYou;
  final List<FoodToTryInstead> foodsToTryInstead;
  final DateTime generatedAt;
  final int promptVersion;
  final String? model;
  final String? personalizationFingerprint;

  Map<String, dynamic> toMap() => {
    'patternKey': patternKey,
    'evidenceFingerprint': evidenceFingerprint,
    'whyItMatters': whyItMatters,
    'tipsForYou': tipsForYou.map((item) => item.toMap()).toList(),
    'foodsToTryInstead': foodsToTryInstead
        .map((item) => item.toMap())
        .toList(),
    'generatedAt': DateTimeUtils.toTimestamp(generatedAt),
    'promptVersion': promptVersion,
    'model': model,
    if (personalizationFingerprint != null)
      'personalizationFingerprint': personalizationFingerprint,
  };

  @override
  List<Object?> get props => [
    patternKey,
    evidenceFingerprint,
    whyItMatters,
    tipsForYou,
    foodsToTryInstead,
    generatedAt,
    promptVersion,
    model,
    personalizationFingerprint,
  ];
}

class PatternTip extends Equatable {
  const PatternTip({required this.title, required this.description});

  factory PatternTip.fromMap(Map<String, dynamic> map) => PatternTip(
    title: map['title']?.toString() ?? '',
    description: map['description']?.toString() ?? '',
  );

  final String title;
  final String description;

  Map<String, dynamic> toMap() => {'title': title, 'description': description};

  @override
  List<Object?> get props => [title, description];
}

class FoodToTryInstead extends Equatable {
  const FoodToTryInstead({required this.name, required this.description});

  factory FoodToTryInstead.fromMap(Map<String, dynamic> map) =>
      FoodToTryInstead(
        name: map['name']?.toString() ?? '',
        description: map['description']?.toString() ?? '',
      );

  final String name;
  final String description;

  Map<String, dynamic> toMap() => {'name': name, 'description': description};

  @override
  List<Object?> get props => [name, description];
}

List<T> _parseItems<T>(
  Object? value,
  T Function(Map<String, dynamic>) fromMap,
) {
  if (value is! List) return const [];
  return value
      .whereType<Map>()
      .map((item) => fromMap(Map<String, dynamic>.from(item)))
      .toList(growable: false);
}
