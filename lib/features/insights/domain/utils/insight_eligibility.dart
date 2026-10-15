import 'package:gutgood/core/ai/protocol/ai_constants.dart';
import 'package:gutgood/core/models/journal/symptom_log.dart';

/// Whether a symptom entry is suitable for personalized Insight calculations.
///
/// Legacy entries with no provenance remain eligible for compatibility, while
/// keyword-guessed entries and empty/unknown labels are not treated as a
/// user-reported check-in.
bool isEligibleInsightSymptom(SymptomLog symptom) {
  final label = symptom.symptom.trim();
  return label.isNotEmpty &&
      label.toLowerCase() != 'unknown' &&
      symptom.provenance != RecordProvenance.keywordFallback;
}
