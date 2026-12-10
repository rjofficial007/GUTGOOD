import 'package:equatable/equatable.dart';

/// Strongly-typed metadata model for AI analysis turns.
class AiAnalysisMetadata extends Equatable {
  const AiAnalysisMetadata({
    this.confidence,
    this.intentConfidence,
    this.requiresPersistence,
    this.discardedSwapCount,
    this.sensitivityFilteredSwapCount,
    this.discardedSwapNames,
    this.swapSourceFoodName,
    this.rawMap = const {},
  });

  factory AiAnalysisMetadata.fromMap(Map<String, dynamic> map) {
    final rawDiscardedNames = map['discardedSwapNames'];
    final discardedNamesList = rawDiscardedNames is List
        ? rawDiscardedNames.map((e) => e.toString()).toList()
        : null;

    return AiAnalysisMetadata(
      confidence: (map['confidence'] as num?)?.toDouble(),
      intentConfidence: (map['intentConfidence'] as num?)?.toDouble(),
      requiresPersistence: map['requiresPersistence'] as bool?,
      discardedSwapCount: (map['discardedSwapCount'] as num?)?.toInt(),
      sensitivityFilteredSwapCount: (map['sensitivityFilteredSwapCount'] as num?)?.toInt(),
      discardedSwapNames: discardedNamesList,
      swapSourceFoodName: map['swapSourceFoodName']?.toString(),
      rawMap: Map<String, dynamic>.unmodifiable(map),
    );
  }

  factory AiAnalysisMetadata.fromJson(Map<String, dynamic> json) => AiAnalysisMetadata.fromMap(json);

  final double? confidence;
  final double? intentConfidence;
  final bool? requiresPersistence;
  final int? discardedSwapCount;
  final int? sensitivityFilteredSwapCount;
  final List<String>? discardedSwapNames;
  final String? swapSourceFoodName;
  final Map<String, dynamic> rawMap;

  bool get isEmpty => rawMap.isEmpty && confidence == null && intentConfidence == null && requiresPersistence == null;
  bool get isNotEmpty => !isEmpty;

  /// Dynamic map accessor for full backward compatibility with raw map accessors.
  dynamic operator [](String key) {
    switch (key) {
      case 'confidence':
        return confidence;
      case 'intentConfidence':
        return intentConfidence;
      case 'requiresPersistence':
        return requiresPersistence;
      case 'discardedSwapCount':
        return discardedSwapCount;
      case 'sensitivityFilteredSwapCount':
        return sensitivityFilteredSwapCount;
      case 'discardedSwapNames':
        return discardedSwapNames;
      case 'swapSourceFoodName':
        return swapSourceFoodName;
      default:
        return rawMap[key];
    }
  }

  Map<String, dynamic> toMap() => rawMap.isNotEmpty
      ? (Map<String, dynamic>.from(rawMap)
          ..addAll({
            if (confidence != null) 'confidence': confidence,
            if (intentConfidence != null) 'intentConfidence': intentConfidence,
            if (requiresPersistence != null) 'requiresPersistence': requiresPersistence,
            if (discardedSwapCount != null) 'discardedSwapCount': discardedSwapCount,
            if (sensitivityFilteredSwapCount != null) 'sensitivityFilteredSwapCount': sensitivityFilteredSwapCount,
            if (discardedSwapNames != null) 'discardedSwapNames': discardedSwapNames,
            if (swapSourceFoodName != null) 'swapSourceFoodName': swapSourceFoodName,
          }))
      : {
          if (confidence != null) 'confidence': confidence,
          if (intentConfidence != null) 'intentConfidence': intentConfidence,
          if (requiresPersistence != null) 'requiresPersistence': requiresPersistence,
          if (discardedSwapCount != null) 'discardedSwapCount': discardedSwapCount,
          if (sensitivityFilteredSwapCount != null) 'sensitivityFilteredSwapCount': sensitivityFilteredSwapCount,
          if (discardedSwapNames != null) 'discardedSwapNames': discardedSwapNames,
          if (swapSourceFoodName != null) 'swapSourceFoodName': swapSourceFoodName,
        };

  Map<String, dynamic> toJson() => toMap();

  AiAnalysisMetadata copyWith({
    double? confidence,
    double? intentConfidence,
    bool? requiresPersistence,
    int? discardedSwapCount,
    int? sensitivityFilteredSwapCount,
    List<String>? discardedSwapNames,
    String? swapSourceFoodName,
    Map<String, dynamic>? rawMap,
  }) {
    final updatedRaw = Map<String, dynamic>.from(rawMap ?? this.rawMap);
    if (confidence != null) updatedRaw['confidence'] = confidence;
    if (intentConfidence != null) updatedRaw['intentConfidence'] = intentConfidence;
    if (requiresPersistence != null) updatedRaw['requiresPersistence'] = requiresPersistence;
    if (discardedSwapCount != null) updatedRaw['discardedSwapCount'] = discardedSwapCount;
    if (sensitivityFilteredSwapCount != null) updatedRaw['sensitivityFilteredSwapCount'] = sensitivityFilteredSwapCount;
    if (discardedSwapNames != null) updatedRaw['discardedSwapNames'] = discardedSwapNames;
    if (swapSourceFoodName != null) updatedRaw['swapSourceFoodName'] = swapSourceFoodName;

    return AiAnalysisMetadata(
      confidence: confidence ?? this.confidence,
      intentConfidence: intentConfidence ?? this.intentConfidence,
      requiresPersistence: requiresPersistence ?? this.requiresPersistence,
      discardedSwapCount: discardedSwapCount ?? this.discardedSwapCount,
      sensitivityFilteredSwapCount: sensitivityFilteredSwapCount ?? this.sensitivityFilteredSwapCount,
      discardedSwapNames: discardedSwapNames ?? this.discardedSwapNames,
      swapSourceFoodName: swapSourceFoodName ?? this.swapSourceFoodName,
      rawMap: Map<String, dynamic>.unmodifiable(updatedRaw),
    );
  }

  @override
  List<Object?> get props => [
        confidence,
        intentConfidence,
        requiresPersistence,
        discardedSwapCount,
        sensitivityFilteredSwapCount,
        discardedSwapNames,
        swapSourceFoodName,
        rawMap,
      ];
}
