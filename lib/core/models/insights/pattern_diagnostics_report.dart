import 'package:equatable/equatable.dart';
import 'package:gutgood/core/models/insights/body_pattern.dart';
import 'package:gutgood/core/utils/date_time_utils.dart';
import 'package:gutgood/core/utils/model_utils.dart';

/// Strongly-typed diagnostic and debug report for pattern generation.
class PatternDiagnosticsReport extends Equatable {
  const PatternDiagnosticsReport({required this.recordedAt, this.patterns = const [], this.previousDiagnostics, this.additionalMetrics = const {}});

  factory PatternDiagnosticsReport.fromMap(Map<String, dynamic> map) {
    final rawRecordedAt = map['recordedAt'];
    final recordedAt = DateTimeUtils.tryParse(rawRecordedAt) ?? DateTime.now();

    final patterns = ModelUtils.parseModelList<BodyPattern>(map['patterns'], BodyPattern.fromMap);

    final rawPrevious = map['previousDetector'] ?? map['previous'];
    PatternDiagnosticsReport? previousDiagnostics;
    if (rawPrevious is Map<String, dynamic>) {
      previousDiagnostics = PatternDiagnosticsReport.fromMap(rawPrevious);
    }

    final additionalMetrics = <String, dynamic>{};
    map.forEach((key, value) {
      if (key != 'recordedAt' && key != 'patterns' && key != 'previousDetector' && key != 'previous') {
        additionalMetrics[key] = value;
      }
    });

    return PatternDiagnosticsReport(recordedAt: recordedAt, patterns: patterns, previousDiagnostics: previousDiagnostics, additionalMetrics: Map<String, dynamic>.unmodifiable(additionalMetrics));
  }

  factory PatternDiagnosticsReport.fromJson(Map<String, dynamic> json) => PatternDiagnosticsReport.fromMap(json);

  final DateTime recordedAt;
  final List<BodyPattern> patterns;
  final PatternDiagnosticsReport? previousDiagnostics;
  final Map<String, dynamic> additionalMetrics;

  Map<String, dynamic> toMap() => {
    'recordedAt': recordedAt.toIso8601String(),
    'patterns': patterns.map((p) => p.toMap()).toList(),
    if (previousDiagnostics != null) 'previousDetector': previousDiagnostics!.toMap(),
    ...additionalMetrics,
  };

  Map<String, dynamic> toJson() => toMap();

  PatternDiagnosticsReport copyWith({DateTime? recordedAt, List<BodyPattern>? patterns, PatternDiagnosticsReport? previousDiagnostics, Map<String, dynamic>? additionalMetrics}) =>
      PatternDiagnosticsReport(
        recordedAt: recordedAt ?? this.recordedAt,
        patterns: patterns ?? this.patterns,
        previousDiagnostics: previousDiagnostics ?? this.previousDiagnostics,
        additionalMetrics: additionalMetrics ?? this.additionalMetrics,
      );

  @override
  List<Object?> get props => [recordedAt, patterns, previousDiagnostics, additionalMetrics];
}
