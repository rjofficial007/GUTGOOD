import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:gutgood/core/ai/protocol/ai_constants.dart';
import 'package:gutgood/core/models/models.dart';

/// Stable fingerprint for the bounded evidence sent to the Insight explainer.
class InsightEvidenceFingerprint {
  InsightEvidenceFingerprint._();

  static List<BodyPattern> eligiblePatterns(AIInsight insight) {
    if (insight.origin != AIInsight.originRuleBased ||
        insight.status != AIInsight.statusReady) {
      return const [];
    }

    final candidates =
        insight.detectedPatterns
            .where(
              (pattern) =>
                  pattern.frequency >= 2 &&
                  pattern.type.trim().isNotEmpty &&
                  pattern.trigger.trim().isNotEmpty &&
                  pattern.reaction.trim().isNotEmpty,
            )
            .toList()
          ..sort((a, b) {
            if (a.frequency != b.frequency) {
              return b.frequency.compareTo(a.frequency);
            }
            return a.type.compareTo(b.type);
          });

    final selected = <BodyPattern>[];
    final selectedAreas = <String>{};
    for (final pattern in candidates) {
      if (selectedAreas.add(pattern.type.trim().toLowerCase())) {
        selected.add(pattern);
      }
      if (selected.length == 5) return selected;
    }
    for (final pattern in candidates) {
      if (selected.length == 5) break;
      if (!selected.contains(pattern)) selected.add(pattern);
    }
    return selected;
  }

  static Map<String, Object?> evidencePayload(AIInsight insight) => {
    'window_days': insight.evidence?.spanDays ?? 30,
    'patterns': eligiblePatterns(insight)
        .map(
          (pattern) => {
            'area': pattern.type,
            'logged_trigger_or_context': pattern.trigger,
            'reported_response': pattern.reaction,
            'matching_observations': pattern.frequency,
            'evidence_tier': pattern.evidenceLabel,
            'rule_summary': pattern.description,
            if (pattern.typicalTiming != null)
              'typical_timing': pattern.typicalTiming,
            if (pattern.typicalDelay != null)
              'typical_delay': pattern.typicalDelay,
            if (pattern.involvedFoods.isNotEmpty)
              'involved_foods': pattern.involvedFoods.take(6).toList(),
            if (pattern.commonFactors.isNotEmpty)
              'common_logged_factors': pattern.commonFactors
                  .map((factor) => factor.label)
                  .take(5)
                  .toList(),
          },
        )
        .toList(),
  };

  static String forInsight(AIInsight insight) => sha256
      .convert(
        utf8.encode(
          jsonEncode({
            'prompt_version': AiVersions.insightInterpretationPromptVersion,
            'evidence': evidencePayload(insight),
          }),
        ),
      )
      .toString();
}
