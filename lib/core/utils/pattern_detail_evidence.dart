import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:gutgood/core/ai/protocol/ai_constants.dart';
import 'package:gutgood/core/models/insights/body_pattern.dart';

/// Stable cache identity and minimal AI payload for a rule-detected pattern.
abstract final class PatternDetailEvidence {
  static String cacheKeyFor(BodyPattern pattern) {
    final identity = [_normalize(pattern.type), _normalize(pattern.trigger), _normalize(pattern.reaction)].join('|');
    return sha256.convert(utf8.encode(identity)).toString();
  }

  static Map<String, Object?> payloadFor(BodyPattern pattern) {
    final cleanInvolved = pattern.involvedFoods.map(_clean).where((f) => f.isNotEmpty && !f.contains('+') && !f.contains(',')).toSet().toList();

    final cleanTrigger = _clean(pattern.trigger);
    final triggerLabel = (cleanInvolved.length > 1) ? cleanInvolved.take(3).join(', ') : (cleanTrigger.isNotEmpty ? cleanTrigger : 'logged meal');

    return {
      'patternType': _clean(pattern.type),
      'foodOrTrigger': triggerLabel,
      'reportedResponse': _clean(pattern.reaction),
      if (cleanInvolved.isNotEmpty) 'relatedFoods': cleanInvolved,
      if (_hasText(pattern.typicalDelay)) 'typicalDelay': _clean(pattern.typicalDelay!),
      if (_hasText(pattern.typicalTiming)) 'typicalTiming': _clean(pattern.typicalTiming!),
      'evidenceTier': pattern.evidenceLabel,
    };
  }

  static String fingerprintFor(BodyPattern pattern) {
    final fingerprintPayload = {...payloadFor(pattern), 'promptVersion': AiVersions.patternDetailExplanationPromptVersion};
    return sha256.convert(utf8.encode(jsonEncode(fingerprintPayload))).toString();
  }

  static bool canExplain(BodyPattern pattern) => _hasText(pattern.type) && _hasText(pattern.trigger) && _hasText(pattern.reaction) && pattern.frequency > 0;

  static String _normalize(String value) => _clean(value).toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), ' ').trim();

  static String _clean(String value) => value.replaceAll(RegExp(r'\s+'), ' ').trim();

  static bool _hasText(String? value) => value?.trim().isNotEmpty == true;
}
