import 'package:equatable/equatable.dart';
import 'package:gutgood/core/models/navigation/route_arguments.dart';

/// Strongly-typed model representing a pending pattern alert notification candidate.
class PatternAlertCandidate extends Equatable {
  const PatternAlertCandidate({required this.fingerprint, required this.body, required this.details});

  factory PatternAlertCandidate.fromMap(Map<String, dynamic> map) => PatternAlertCandidate(
    fingerprint: map['fingerprint']?.toString() ?? '',
    body: map['body']?.toString() ?? '',
    details: NoticingDetailArgs.fromMap(Map<String, dynamic>.from(map['details'] as Map? ?? const {})),
  );

  factory PatternAlertCandidate.fromJson(Map<String, dynamic> json) => PatternAlertCandidate.fromMap(json);

  final String fingerprint;
  final String body;
  final NoticingDetailArgs details;

  bool get isValid => fingerprint.isNotEmpty;

  Map<String, dynamic> toMap() => {'fingerprint': fingerprint, 'body': body, 'details': details.toMap()};

  Map<String, dynamic> toJson() => toMap();

  PatternAlertCandidate copyWith({String? fingerprint, String? body, NoticingDetailArgs? details}) =>
      PatternAlertCandidate(fingerprint: fingerprint ?? this.fingerprint, body: body ?? this.body, details: details ?? this.details);

  @override
  List<Object?> get props => [fingerprint, body, details];
}
