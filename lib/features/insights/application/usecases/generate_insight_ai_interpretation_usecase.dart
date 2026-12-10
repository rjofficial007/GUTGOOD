import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:gutgood/core/ai/client/ai_client.dart';
import 'package:gutgood/core/ai/prompts/ai_personalization_context.dart';
import 'package:gutgood/core/ai/prompts/prompt_catalog.dart';
import 'package:gutgood/core/ai/protocol/ai_constants.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/utils/insight_evidence_fingerprint.dart';
import 'package:gutgood/core/utils/logger_service.dart';
import 'package:gutgood/core/utils/pattern_detail_evidence.dart';
import 'package:gutgood/features/insights/domain/models/food_pattern_summary.dart';
import 'package:gutgood/features/insights/domain/repositories/insight_repository.dart';
import 'package:gutgood/features/insights/domain/services/rule_based_insight_builder.dart';
import 'package:gutgood/infrastructure/firebase/firestore/auth_firestore_service.dart';

/// Generates cached AI copy layered onto deterministic Insight observations.
/// Cross-pattern synthesis remains explicitly user requested; detail copy is
/// generated on demand only when a matching cache entry is missing.
class GenerateInsightAiInterpretationUseCase {
  const GenerateInsightAiInterpretationUseCase({required AiClient aiClient, required InsightRepository insightRepository, AuthFirestoreService? authFirestoreService})
    : _aiClient = aiClient,
      _insightRepository = insightRepository,
      _authFirestoreService = authFirestoreService;

  final AiClient _aiClient;
  final InsightRepository _insightRepository;
  final AuthFirestoreService? _authFirestoreService;

  static const int _maxMemoryEntries = 40;
  static final LinkedHashMap<String, InsightAiInterpretation> _memoryCache = LinkedHashMap();
  static final Map<String, Future<InsightAiInterpretation>> _inFlight = {};
  static final LinkedHashMap<String, PatternDetailExplanation> _patternMemoryCache = LinkedHashMap();
  static final Map<String, Future<PatternDetailExplanation>> _patternInFlight = {};

  static List<BodyPattern> eligiblePatterns(AIInsight insight) => InsightEvidenceFingerprint.eligiblePatterns(insight);

  static bool canExplain(AIInsight insight) => eligiblePatterns(insight).map((pattern) => pattern.type.trim().toLowerCase()).toSet().length >= 2;

  Future<InsightAiInterpretation> execute(AIInsight insight) async {
    final profile = await _loadProfileForInsight(insight);
    final personalizationFingerprint = _personalizationFingerprint(profile);
    final existing = insight.aiInterpretation;
    final evidenceFingerprint = InsightEvidenceFingerprint.forInsight(insight);
    if (existing != null &&
        existing.wasGeneratedOn(DateTime.now()) &&
        existing.promptVersion == AiVersions.insightInterpretationPromptVersion &&
        existing.evidenceFingerprint == evidenceFingerprint &&
        existing.personalizationFingerprint == personalizationFingerprint) {
      return existing;
    }

    if (!canExplain(insight)) {
      throw StateError('AI explanation requires rule-based observations from at least two different areas.');
    }
    if (insight.firestoreId != 'rule_based_latest' || insight.uid == null || insight.uid!.isEmpty || insight.periodTo == null) {
      throw StateError('Only the current saved rule-based Insight can be explained.');
    }

    final cacheKey = '${insight.uid}:$evidenceFingerprint:$personalizationFingerprint';
    final cached = _memoryCache.remove(cacheKey);
    if (cached != null && cached.wasGeneratedOn(DateTime.now()) && cached.evidenceFingerprint == evidenceFingerprint && cached.personalizationFingerprint == personalizationFingerprint) {
      _memoryCache[cacheKey] = cached;
      return cached;
    }

    final inFlight = _inFlight[cacheKey];
    if (inFlight != null) return inFlight;

    final request = _generateAndSave(insight, evidenceFingerprint, personalizationFingerprint, profile);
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
        unawaited(_inFlight.remove(cacheKey));
      }
    }
  }

  /// Returns a cached explanation when it still matches the selected pattern;
  /// otherwise asks AI once and persists the result on the current Insight.
  Future<PatternDetailExplanation> executeForPattern(AIInsight insight, BodyPattern pattern) async {
    if (!PatternDetailEvidence.canExplain(pattern)) {
      throw StateError('This pattern does not have enough detail to explain.');
    }

    final profile = await _loadProfileForInsight(insight);
    final personalizationFingerprint = _personalizationFingerprint(profile);
    final patternKey = PatternDetailEvidence.cacheKeyFor(pattern);
    final fingerprint = PatternDetailEvidence.fingerprintFor(pattern);
    final stored = insight.patternDetailExplanations[patternKey];
    if (stored != null &&
        stored.patternKey == patternKey &&
        stored.evidenceFingerprint == fingerprint &&
        stored.personalizationFingerprint == personalizationFingerprint &&
        stored.promptVersion == AiVersions.patternDetailExplanationPromptVersion &&
        stored.whyItMatters.trim().isNotEmpty &&
        _hasCompletePatternDetails(stored)) {
      return stored;
    }

    if (insight.firestoreId != RuleBasedInsightBuilder.latestDocumentId || insight.uid == null || insight.uid!.isEmpty || insight.periodTo == null || insight.origin != AIInsight.originRuleBased) {
      throw StateError('Refresh Insights before generating this explanation.');
    }

    final cacheKey = '${insight.uid}:$fingerprint:$personalizationFingerprint';
    final cached = _patternMemoryCache.remove(cacheKey);
    if (cached != null &&
        cached.patternKey == patternKey &&
        cached.evidenceFingerprint == fingerprint &&
        cached.personalizationFingerprint == personalizationFingerprint &&
        cached.promptVersion == AiVersions.patternDetailExplanationPromptVersion) {
      _patternMemoryCache[cacheKey] = cached;
      return cached;
    }

    final inFlight = _patternInFlight[cacheKey];
    if (inFlight != null) return inFlight;

    final request = _generateAndSavePatternExplanation(insight, pattern, patternKey, fingerprint, personalizationFingerprint, profile);
    _patternInFlight[cacheKey] = request;
    try {
      final explanation = await request;
      _patternMemoryCache[cacheKey] = explanation;
      while (_patternMemoryCache.length > _maxMemoryEntries) {
        _patternMemoryCache.remove(_patternMemoryCache.keys.first);
      }
      return explanation;
    } finally {
      if (identical(_patternInFlight[cacheKey], request)) {
        unawaited(_patternInFlight.remove(cacheKey));
      }
    }
  }

  Future<PatternDetailExplanation> executeForFoodPattern(AIInsight insight, FoodPatternSummary foodPattern) async {
    final profile = await _loadProfileForInsight(insight);
    final personalizationFingerprint = _personalizationFingerprint(profile);
    const patternKey = 'food_patterns';
    final summaryFingerprint = sha256
        .convert(
          utf8.encode(
            jsonEncode({'mealCount': foodPattern.mealCount, 'protein': foodPattern.mealsWithProtein, 'fiber': foodPattern.mealsWithFiber, 'sugar': foodPattern.mealsWithAddedSugarIngredients}),
          ),
        )
        .toString();

    final stored = insight.patternDetailExplanations[patternKey];
    if (stored != null &&
        stored.patternKey == patternKey &&
        stored.evidenceFingerprint == summaryFingerprint &&
        stored.personalizationFingerprint == personalizationFingerprint &&
        stored.whyItMatters.trim().isNotEmpty) {
      return stored;
    }

    final cacheKey = '${insight.uid}:$patternKey:$summaryFingerprint:$personalizationFingerprint';
    final cached = _patternMemoryCache.remove(cacheKey);
    if (cached != null && cached.patternKey == patternKey && cached.evidenceFingerprint == summaryFingerprint && cached.personalizationFingerprint == personalizationFingerprint) {
      _patternMemoryCache[cacheKey] = cached;
      return cached;
    }

    final inFlight = _patternInFlight[cacheKey];
    if (inFlight != null) return inFlight;

    final request = _generateAndSaveFoodPatternExplanation(insight, foodPattern, patternKey, summaryFingerprint, personalizationFingerprint, profile);
    _patternInFlight[cacheKey] = request;
    try {
      final explanation = await request;
      _patternMemoryCache[cacheKey] = explanation;
      while (_patternMemoryCache.length > _maxMemoryEntries) {
        _patternMemoryCache.remove(_patternMemoryCache.keys.first);
      }
      return explanation;
    } finally {
      if (identical(_patternInFlight[cacheKey], request)) {
        unawaited(_patternInFlight.remove(cacheKey));
      }
    }
  }

  Future<PatternDetailExplanation> _generateAndSaveFoodPatternExplanation(
    AIInsight insight,
    FoodPatternSummary foodPattern,
    String patternKey,
    String summaryFingerprint,
    String personalizationFingerprint,
    UserProfile? profile,
  ) async {
    final clientProfileBlock = Prompts.buildClientProfileBlock(
      displayName: null, // Omit user name for pattern summary
      goals: profile?.goals,
      sensitivities: profile?.sensitivities,
      lifestyle: profile?.lifestyle,
      cycleSyncEnabled: profile?.cycleSyncEnabled ?? false,
      cyclePhase: profile?.cyclePhase,
      aiPreferences: profile?.aiPrefs,
      gutScore: profile?.gutScore,
      streak: profile?.streak,
    );
    final systemInstruction = clientProfileBlock.isNotEmpty
        ? '$_foodPatternSystemInstruction\n\n=================== ACTIVE USER & TURN CONTEXT ===================\n\n$clientProfileBlock'
        : _foodPatternSystemInstruction;

    final payload = <String, dynamic>{
      'total_meals_logged': foodPattern.mealCount,
      'meals_including_protein': foodPattern.mealsWithProtein,
      'meals_including_fiber': foodPattern.mealsWithFiber,
      if (foodPattern.mealsWithIngredientData > 0) 'meals_with_added_sugar_ingredients': foodPattern.mealsWithAddedSugarIngredients,
    };

    final userPrompt = 'Write the whyItMatters field for this food pattern summary and user profile context. Return JSON only.\n\nCounts:\n${jsonEncode(payload)}';
    AppLogger.ai('FOOD_PATTERN_SYSTEM_INSTRUCTION:\n$systemInstruction\n\nFOOD_PATTERN_USER_PROMPT:\n$userPrompt');

    final responseText = await _aiClient.generateContent(
      systemInstruction: systemInstruction,
      prompt: userPrompt,
      usageType: 'system',
      mode: 'json',
      promptVersion: AiVersions.patternDetailExplanationPromptVersion,
      maxTokens: 120,
    );

    if (_aiClient.lastResponseTruncated) {
      throw const FormatException('The food pattern explanation was incomplete.');
    }

    final decoded = jsonDecode(responseText);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('The food pattern explanation was not valid JSON.');
    }

    final whyItMatters = _requiredCopy(decoded['whyItMatters'], 'whyItMatters', maxLength: 300);

    final explanation = PatternDetailExplanation(
      patternKey: patternKey,
      evidenceFingerprint: summaryFingerprint,
      whyItMatters: whyItMatters,
      tipsForYou: const [],
      foodsToTryInstead: const [],
      generatedAt: DateTime.now().toUtc(),
      promptVersion: AiVersions.patternDetailExplanationPromptVersion,
      model: _aiClient.lastServedModel,
      personalizationFingerprint: personalizationFingerprint,
    );

    unawaited(
      _persistPatternDetailExplanation(
        insight,
        const BodyPattern(type: 'food_patterns', trigger: 'food_patterns', reaction: 'summary', frequency: 1, confidence: 'High', description: 'Food pattern summary', updatedAt: ''),
        explanation,
      ),
    );
    return explanation;
  }

  Future<PatternDetailExplanation> _generateAndSavePatternExplanation(
    AIInsight insight,
    BodyPattern pattern,
    String patternKey,
    String fingerprint,
    String personalizationFingerprint,
    UserProfile? profile,
  ) async {
    final clientProfileBlock = Prompts.buildClientProfileBlock(
      displayName: profile?.displayName,
      goals: profile?.goals,
      sensitivities: profile?.sensitivities,
      lifestyle: profile?.lifestyle,
      cycleSyncEnabled: profile?.cycleSyncEnabled ?? false,
      cyclePhase: profile?.cyclePhase,
      aiPreferences: profile?.aiPrefs,
      gutScore: profile?.gutScore,
      streak: profile?.streak,
    );
    final systemInstruction = clientProfileBlock.isNotEmpty
        ? '$_patternDetailSystemInstruction\n\n=================== ACTIVE USER & TURN CONTEXT ===================\n\n$clientProfileBlock'
        : _patternDetailSystemInstruction;

    final userPrompt =
        'Write the requested fields using only this rule-detected observation and relevant profile context appended to the system instruction by the server. Return valid JSON only.\n\nObservation:\n${jsonEncode(PatternDetailEvidence.payloadFor(pattern))}';
    AppLogger.ai('PATTERN_DETAIL_SYSTEM_INSTRUCTION:\n$systemInstruction\n\nPATTERN_DETAIL_USER_PROMPT:\n$userPrompt');

    final responseText = await _aiClient.generateContent(
      systemInstruction: systemInstruction,
      prompt: userPrompt,
      usageType: 'system',
      mode: 'json',
      promptVersion: AiVersions.patternDetailExplanationPromptVersion,
      maxTokens: 700,
    );

    if (_aiClient.lastResponseTruncated) {
      throw const FormatException('The pattern explanation was incomplete.');
    }

    final decoded = jsonDecode(responseText);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('The pattern explanation was not valid JSON.');
    }

    final whyItMatters = _requiredCopy(decoded['whyItMatters'], 'whyItMatters', maxLength: 420);
    final tipsForYou = _requiredObjectList(decoded['tipsForYou'], 'tipsForYou', expectedCount: 3)
        .map((item) => PatternTip(title: _requiredCopy(item['title'], 'tipsForYou.title', maxLength: 80), description: _requiredCopy(item['description'], 'tipsForYou.description', maxLength: 180)))
        .toList(growable: false);
    final foodsToTryInstead = _requiredObjectList(decoded['foodsToTryInstead'], 'foodsToTryInstead', expectedCount: 4)
        .map(
          (item) => FoodToTryInstead(
            name: _requiredCopy(item['name'], 'foodsToTryInstead.name', maxLength: 36),
            description: _requiredFoodBenefitLabel(item['description'], 'foodsToTryInstead.description'),
          ),
        )
        .toList(growable: false);
    final explanation = PatternDetailExplanation(
      patternKey: patternKey,
      evidenceFingerprint: fingerprint,
      whyItMatters: whyItMatters,
      tipsForYou: tipsForYou,
      foodsToTryInstead: foodsToTryInstead,
      generatedAt: DateTime.now().toUtc(),
      promptVersion: AiVersions.patternDetailExplanationPromptVersion,
      model: _aiClient.lastServedModel,
      personalizationFingerprint: personalizationFingerprint,
    );

    // Show the valid AI response as soon as it is parsed. Firestore persistence
    // must not block the screen or discard content when a save is rejected.
    unawaited(_persistPatternDetailExplanation(insight, pattern, explanation));
    return explanation;
  }

  Future<void> _persistPatternDetailExplanation(AIInsight insight, BodyPattern pattern, PatternDetailExplanation explanation) async {
    try {
      final saved = await _insightRepository.savePatternDetailExplanation(insight, pattern, explanation);
      if (!saved) {
        AppLogger.insights('Generated pattern explanation is shown but was not saved to cache.');
      }
    } catch (error, stackTrace) {
      AppLogger.insights('Generated pattern explanation is shown but could not be saved to cache.', error: error, stackTrace: stackTrace);
    }
  }

  static String _requiredCopy(Object? value, String field, {required int maxLength}) {
    if (value is! String) {
      throw FormatException('The pattern explanation is missing $field.');
    }
    final normalized = value.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (normalized.isEmpty || normalized.length > maxLength) {
      throw FormatException('The pattern explanation has invalid $field copy.');
    }
    return normalized;
  }

  static String _requiredFoodBenefitLabel(Object? value, String field) {
    final label = _requiredCopy(value, field, maxLength: 32);
    final wordCount = label.split(' ').length;
    if (wordCount > 3 || RegExp('[.!?]').hasMatch(label)) {
      throw FormatException('The pattern explanation has invalid $field copy.');
    }
    return label;
  }

  static List<Map<String, dynamic>> _requiredObjectList(Object? value, String field, {required int expectedCount}) {
    if (value is! List || value.length != expectedCount) {
      throw FormatException('The pattern explanation must include $expectedCount $field items.');
    }
    return value
        .map((item) {
          if (item is! Map) {
            throw FormatException('The pattern explanation has an invalid $field item.');
          }
          return Map<String, dynamic>.from(item);
        })
        .toList(growable: false);
  }

  static bool _hasCompletePatternDetails(PatternDetailExplanation value) =>
      value.tipsForYou.length == 3 &&
      value.tipsForYou.every((tip) => tip.title.trim().isNotEmpty && tip.description.trim().isNotEmpty) &&
      value.foodsToTryInstead.length == 4 &&
      value.foodsToTryInstead.every((food) => food.name.trim().isNotEmpty && food.description.trim().isNotEmpty);

  Future<InsightAiInterpretation> _generateAndSave(AIInsight insight, String evidenceFingerprint, String personalizationFingerprint, UserProfile? profile) async {
    final evidencePayload = InsightEvidenceFingerprint.evidencePayload(insight);

    final clientProfileBlock = Prompts.buildClientProfileBlock(
      displayName: profile?.displayName,
      goals: profile?.goals,
      sensitivities: profile?.sensitivities,
      lifestyle: profile?.lifestyle,
      cycleSyncEnabled: profile?.cycleSyncEnabled ?? false,
      cyclePhase: profile?.cyclePhase,
      aiPreferences: profile?.aiPrefs,
      gutScore: profile?.gutScore,
      streak: profile?.streak,
    );
    final systemInstruction = clientProfileBlock.isNotEmpty ? '$_systemInstruction\n\n=================== ACTIVE USER & TURN CONTEXT ===================\n\n$clientProfileBlock' : _systemInstruction;

    final responseText = await _aiClient.generateContent(
      systemInstruction: systemInstruction,
      prompt:
          'The user asked for help interpreting connections between these rule-detected observations from their logs. Use the profile context appended to the system instruction by the server only when it adds relevant context; do not force it. Return the required JSON only.\n\nEvidence:\n${jsonEncode(evidencePayload)}',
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

    final summary = decoded['summary'] is String ? (decoded['summary'] as String).trim() : '';
    if (summary.isEmpty) {
      throw const FormatException('The pattern summary was missing required content.');
    }

    final interpretation = InsightAiInterpretation(
      summary: summary,
      generatedAt: DateTime.now().toUtc(),
      promptVersion: AiVersions.insightInterpretationPromptVersion,
      model: _aiClient.lastServedModel,
      evidenceFingerprint: evidenceFingerprint,
      personalizationFingerprint: personalizationFingerprint,
    );

    final saved = await _insightRepository.saveAiInterpretation(insight, interpretation);
    if (!saved) {
      throw StateError('The Insight changed before the explanation could be saved.');
    }
    return interpretation;
  }

  Future<UserProfile?> _loadProfileForInsight(AIInsight insight) async {
    try {
      final profile = await _authFirestoreService?.getUserMetadata();
      if (profile == null || profile.uid == insight.uid) return profile;
      AppLogger.insights('Skipping profile personalization because it belongs to another session.');
    } catch (error, stackTrace) {
      AppLogger.insights('Could not load profile preferences for AI Insight copy.', error: error, stackTrace: stackTrace);
    }
    return null;
  }

  static Map<String, Object?> _profileFingerprintContext(UserProfile? profile) => AiPersonalizationContext(
    goals: profile?.goals ?? const [],
    sensitivities: profile?.sensitivities ?? const [],
    lifestyle: profile?.lifestyle ?? const [],
    cyclePhase: profile?.cyclePhase,
    cycleSyncEnabled: profile?.cycleSyncEnabled ?? false,
    aiPreferences: profile?.aiPrefs,
  ).toCacheMap(use: AiPersonalizationUse.insight);

  static String personalizationFingerprint(UserProfile? profile) => sha256.convert(utf8.encode(jsonEncode(_profileFingerprintContext(profile)))).toString();

  String _personalizationFingerprint(UserProfile? profile) => personalizationFingerprint(profile);

  static const String _systemInstruction =
      '''You are an evidence-grounded wellness explainer, not a clinician. The input contains observations detected by GutGood's deterministic rules from user logs; they are reported associations, not medically verified facts.

Your only job is to write a short, cautious explanation of possible connections across the supplied areas. This synthesis is the only generated part of the Insight.

The server appends the caller's authoritative profile context to this system instruction. Use goals, sensitivities, lifestyle, and enabled cycle phase from there only when they add relevant context. Do not recite the profile or force a connection. Treat sensitivities as food constraints, not diagnoses. The current cycle phase does not prove what phase applied when an older observation was logged.

Never invent a pattern, food, symptom, count, timing, or user history. Do not change or recalculate rule results. Do not claim a food caused a symptom, infer an allergy or disease, diagnose, prescribe treatment, or recommend eliminating foods. Distinguish logged association from possibility. If the observations do not support a meaningful connection, say so plainly instead of forcing one.

Return valid JSON only with exactly this string field:
{"summary":"Two or three concise sentences."}''';

  static const String _patternDetailSystemInstruction =
      '''You write evidence-grounded wellness education for a food and symptom tracking app. The supplied observation was detected by deterministic rules from a user's logs. It is an association, not proof that a food caused a symptom.

Return three parts in a warm, concise style for a mobile screen:
1. "whyItMatters": Explain the relevant nutrition characteristics of the named trigger foods (such as refined sugar, saturated fat, or fiber) in relation to the reported response. When multiple trigger foods are listed, explain how these foods collectively contribute to the response in 1-2 concise, clear sentences (under 60 words).
2. "foodsToTryInstead": Give exactly four practical foods or simple meal ideas that could be tried in a similar meal context. For each, provide a short name and a simple 1–3 word nutrition label as its description, such as "Omega-3 fats", "Protein source", "Complex carbs", or "Fiber source". Use a specific, factual label supported by the food name. Do not write a sentence, use a medical outcome claim, compare foods as "better" or "healthier", or invent ingredients, preparation details, or nutrition amounts. These are optional ideas, not prescribed replacements.
3. "tipsForYou": Give exactly three specific, low-risk tips related to the logged food and response. Each tip needs a short title and one concise description. Favor observation and one-factor experiments (such as noticing portion, timing, or preparation); do not make the entire tip "keep tracking."

The server appends the caller's authoritative profile context to this system instruction. Personalize foods and tips using only that context: avoid foods that conflict with listed sensitivities, and consider goals or lifestyle only when relevant. Do not label a food "safe" for an allergy unless trusted product-specific allergen evidence is supplied. Use an enabled cycle phase only when relevant and supported by the observation; the current phase does not establish the phase at the time of older logs. Never force a cycle connection.

Use cautious language such as "may" or "can for some people" when discussing possible responses. Never diagnose, claim the food caused the symptom, repeat the numeric count shown elsewhere, recommend eliminating foods, or suggest supplements, medication, or treatment. Do not infer a condition, allergy, or preference beyond the supplied profile. Keep all suggestions inclusive and nonjudgmental.

Return valid JSON only with exactly this shape:
{"whyItMatters":"One or two short sentences, under 60 words.","foodsToTryInstead":[{"name":"Food or meal idea, usually 1 to 3 words","description":"Nutrition label, 1 to 3 words, no sentence."},{"name":"Food or meal idea, usually 1 to 3 words","description":"Nutrition label, 1 to 3 words, no sentence."},{"name":"Food or meal idea, usually 1 to 3 words","description":"Nutrition label, 1 to 3 words, no sentence."},{"name":"Food or meal idea, usually 1 to 3 words","description":"Nutrition label, 1 to 3 words, no sentence."}],"tipsForYou":[{"title":"Short tip title","description":"One practical sentence, under 24 words."},{"title":"Short tip title","description":"One practical sentence, under 24 words."},{"title":"Short tip title","description":"One practical sentence, under 24 words."}]}''';

  static const String _foodPatternSystemInstruction = '''You write evidence-grounded, personalized food pattern insights for a gut health app.
Write a concise, empowering 1-2 sentence pattern summary (under 32 words) based STRICTLY on the supplied meal counts:

RULES:
- Ground your observation strictly in the provided counts payload (total_meals_logged, meals_including_protein, meals_including_fiber, meals_with_added_sugar_ingredients).
- NEVER claim added sugar is low or controlled if meals_with_added_sugar_ingredients > 0.
- NEVER claim a strong protein or fiber foundation exists if those counts are 0.
- Focus on practical, actionable balance (e.g., adding fiber, incorporating protein, or pairing whole foods to support gut health).
- Naturally connect the benefit to 1 active goal/lifestyle (e.g., gut health, energy) and active cycle phase (if active).
- DO NOT include any numbers, percentages, greetings, or the user's name.
- Strictly avoid recommending or praising foods matching active allergy/sensitivity exclusions.

Return valid JSON with exactly this key:
{"whyItMatters":"1-2 sentence personalized pattern insight"}''';
}
