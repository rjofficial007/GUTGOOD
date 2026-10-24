import 'dart:collection';
import 'dart:convert';

import 'package:gutgood/core/ai/client/ai_client.dart';
import 'package:gutgood/core/ai/protocol/ai_constants.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/utils/insight_evidence_fingerprint.dart';
import 'package:gutgood/features/insights/domain/repositories/insight_repository.dart';

/// Generates an optional AI explanation only for complex, rule-detected
/// observations. It is invoked explicitly by the user, never by refresh.
class GenerateInsightAiInterpretationUseCase {
  const GenerateInsightAiInterpretationUseCase({
    required AiClient aiClient,
    required InsightRepository insightRepository,
  }) : _aiClient = aiClient,
       _insightRepository = insightRepository;

  final AiClient _aiClient;
  final InsightRepository _insightRepository;

  static const int _maxMemoryEntries = 40;
  static final LinkedHashMap<String, InsightAiInterpretation> _memoryCache =
      LinkedHashMap();
  static final Map<String, Future<InsightAiInterpretation>> _inFlight = {};

  static List<BodyPattern> eligiblePatterns(AIInsight insight) =>
      InsightEvidenceFingerprint.eligiblePatterns(insight);

  static bool canExplain(AIInsight insight) =>
      eligiblePatterns(
        insight,
      ).map((pattern) => pattern.type.trim().toLowerCase()).toSet().length >=
      2;

  Future<InsightAiInterpretation> execute(AIInsight insight) async {
    final existing = insight.aiInterpretation;
    final evidenceFingerprint = InsightEvidenceFingerprint.forInsight(insight);
    if (existing != null &&
        existing.wasGeneratedOn(DateTime.now()) &&
        existing.promptVersion ==
            AiVersions.insightInterpretationPromptVersion &&
        existing.evidenceFingerprint == evidenceFingerprint) {
      return existing;
    }

    if (!canExplain(insight)) {
      throw StateError(
        'AI explanation requires rule-based observations from at least two different areas.',
      );
    }
    if (insight.firestoreId != 'rule_based_latest' ||
        insight.uid == null ||
        insight.uid!.isEmpty ||
        insight.periodTo == null) {
      throw StateError(
        'Only the current saved rule-based Insight can be explained.',
      );
    }

    final cacheKey = '${insight.uid}:${evidenceFingerprint}';
    final cached = _memoryCache.remove(cacheKey);
    if (cached != null &&
        cached.wasGeneratedOn(DateTime.now()) &&
        cached.evidenceFingerprint == evidenceFingerprint) {
      _memoryCache[cacheKey] = cached;
      return cached;
    }

    final inFlight = _inFlight[cacheKey];
    if (inFlight != null) return inFlight;

    final request = _generateAndSave(insight, evidenceFingerprint);
    _inFlight[cacheKey] = request;
    try {
      final interpretation = await request;
      _memoryCache[cacheKey] = interpretation;
      while (_memoryCache.length > _maxMemoryEntries) {
        _memoryCache.remove(_memoryCache.keys.first);
      }
      return interpretation;
    } finally {
      if (identical(_inFlight[cacheKey], request)) {
        _inFlight.remove(cacheKey);
      }
    }
  }

  Future<InsightAiInterpretation> _generateAndSave(
    AIInsight insight,
    String evidenceFingerprint,
  ) async {
    final evidencePayload = InsightEvidenceFingerprint.evidencePayload(insight);

    final responseText = await _aiClient.generateContent(
      systemInstruction: _systemInstruction,
      prompt:
          'The user asked for help interpreting connections between these rule-detected observations from their logs. Return the required JSON only.\n\nEvidence:\n${jsonEncode(evidencePayload)}',
      usageType: 'system',
      mode: 'json',
      promptVersion: AiVersions.insightInterpretationPromptVersion,
      maxTokens: 450,
    );

    if (_aiClient.lastResponseTruncated) {
      throw const FormatException('The AI explanation was incomplete.');
    }

    final decoded = jsonDecode(responseText);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('The AI explanation was not valid JSON.');
    }

    final summary = decoded['summary'] is String
        ? (decoded['summary'] as String).trim()
        : '';
    if (summary.isEmpty) {
      throw const FormatException(
        'The pattern summary was missing required content.',
      );
    }

    final interpretation = InsightAiInterpretation(
      summary: summary,
      generatedAt: DateTime.now().toUtc(),
      promptVersion: AiVersions.insightInterpretationPromptVersion,
      model: _aiClient.lastServedModel,
      evidenceFingerprint: evidenceFingerprint,
    );

    final saved = await _insightRepository.saveAiInterpretation(
      insight,
      interpretation,
    );
    if (!saved) {
      throw StateError(
        'The Insight changed before the explanation could be saved.',
      );
    }
    return interpretation;
  }

  static const String _systemInstruction =
      '''You are an evidence-grounded wellness explainer, not a clinician. The input contains observations detected by GutGood's deterministic rules from user logs; they are reported associations, not medically verified facts.

Your only job is to write a short, cautious explanation of possible connections across the supplied areas. This synthesis is the only generated part of the Insight.

Never invent a pattern, food, symptom, count, timing, or user history. Do not change or recalculate rule results. Do not claim a food caused a symptom, infer an allergy or disease, diagnose, prescribe treatment, or recommend eliminating foods. Distinguish logged association from possibility. If the observations do not support a meaningful connection, say so plainly instead of forcing one.

Return valid JSON only with exactly this string field:
{"summary":"Two or three concise sentences."}''';
}
