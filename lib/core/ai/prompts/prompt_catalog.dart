import 'dart:convert';

import 'package:gutgood/core/ai/prompts/ai_personalization_context.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/full_analysis_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/general_rules_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/health_assessment_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/image_classification_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/informational_chat_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/ingredients_label_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/intent_detection_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/meal_planning_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/meal_rating_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/meal_snap_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/meal_swaps_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/product_analysis_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/product_comparison_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/restaurant_menu_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/summarization_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/symptom_analysis_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/unknown_vision_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/weight_support_prompt.dart';
import 'package:gutgood/core/ai/prompts/schema_definitions.dart';
import 'package:gutgood/core/ai/protocol/ai_constants.dart';

class Prompts {
  Prompts._();

  // ---------------------------------------------------------------------------
  // SHARED SYSTEM RULES
  // ---------------------------------------------------------------------------

  static String get _identity => GeneralRulesPrompt.identity;
  static String get _visionCapability => GeneralRulesPrompt.visionCapability;
  static String get _corePhilosophy => GeneralRulesPrompt.corePhilosophy;
  static String get _safetyRules => GeneralRulesPrompt.safetyRules;
  static String get _patternEngineRules => GeneralRulesPrompt.patternEngineRules;
  static String get _strictFormattingRules => GeneralRulesPrompt.strictFormattingRules;
  static String get _analysisDiscipline => GeneralRulesPrompt.analysisDiscipline;

  /// Shared guidance for food-aware, cautious cycle insights across chat and
  /// scanner analysis. Keep the response grounded in the current meal and
  /// available profile.
  static String _cycleInsightRequirement(String phase) =>
      '''
CYCLE INSIGHT REQUIREMENT:
When cycle sync is enabled with active phase "$phase" and this turn returns a structured food or product `scan` object, `scan.cycleInsight` MUST be a non-null object with `phase` exactly "$phase", a concise `description` (1-2 sentences, preferably under 35 words), and `tags` (use `[]` unless supported tags add value). Never return null for an enabled, specified phase.
- Ground the description in the specific food or meal being analyzed and food facts supported by the image, user text, trusted data, or scan analysis. Do not present image-based nutrient estimates as measured facts.
- Use a user goal only when it is explicitly selected or stated and relevant. A lifestyle label alone is not a goal.
- Relate the meal to the selected phase in encouraging, practical terms (for example, how protein-rich or nutrient-dense meals like tacos can support energy needs during "$phase"). Avoid making medical or hormonal treatment claims.
- Focus on how specific meal components (e.g., protein, fiber, healthy fats, vitamins) connect to nutrient or energy needs during "$phase".
- Keep `tags` empty unless specific, supported tags add value. Use null only when cycle sync is disabled or no phase is specified.
''';

  /// The shared JSON example uses null for optional fields. For requests with
  /// an enabled phase, use this object example so the model is not primed to
  /// omit the cycle insight.
  static String _cycleInsightObjectExample(String phase) => '"cycleInsight": {"phase": ${jsonEncode(phase)}, "description": "<food-specific description or honest no-link note>", "tags": []}';

  static String _schemaForCyclePhase(String phase) => SchemaDefinitions.unifiedDataSchema.replaceFirst('"cycleInsight": null', _cycleInsightObjectExample(phase));

  // ---------------------------------------------------------------------------
  // IMAGE CLASSIFICATION
  // ---------------------------------------------------------------------------

  /// Instruction for classifying the image mode and user intent.
  static String get imageClassificationInstruction => ImageClassificationPrompt.instruction;

  /// One-pass visual routing for gallery uploads. The response model can
  /// identify a menu or label from the same image it analyzes, avoiding a
  /// separate classifier request while still returning a typed history record.
  static const String _galleryImageModeInstruction = '''
GALLERY IMAGE MODE AND HISTORY CONTRACT:
- Inspect the attached image itself to identify what it shows. Do not infer its type from the user's wording alone.
- If it is an ingredient, allergen, additive, or nutrition label, give an evidence-aware label audit using only readable details. Emit exactly one [GUTGOOD_DATA] block with image_mode "INGREDIENTS_LABEL", intent "INGREDIENT_ANALYSIS", and scan.category "label". Use a visible product name or "Unidentified product label"; keep score null, impactType "neutral", nutritionEstimated false, and do not create a meal or menu record. Keep unreadable facts null or empty.
- If it is a restaurant menu, give the menu recommendations appropriate to the user's request. Emit exactly one [GUTGOOD_DATA] block with image_mode "RESTAURANT_MENU", intent "MENU_RECOMMENDATION", scan.category "menu", and a "menu" object containing only visible or explicitly stated details. Use the visible restaurant name or "Restaurant menu"; keep score null and do not create a meal or food score.
- For a clearly pictured meal or packaged product, use the relevant food/product analysis instructions and set image_mode and scan.category to match the image. If the image cannot be identified, use UNKNOWN and do not invent product or menu details.
- When a label or menu is recognized, its mode-specific rules override a conflicting generic food-analysis format. Emit the structured block after the conversational response, never as a replacement for it.
''';

  // ---------------------------------------------------------------------------
  // INTENT DETECTION
  // ---------------------------------------------------------------------------

  /// Instruction for identifying the user's intent from their message.
  static String get intentDetectionInstruction => IntentDetectionPrompt.instruction;

  // ---------------------------------------------------------------------------
  // CHAT SYSTEM INSTRUCTION
  // ---------------------------------------------------------------------------

  /// System instruction for the main GutGood chat assistant, tailored by intent.
  static String chatSystemInstruction({
    required List<String> userGoals,
    required List<String> userSensitivities,
    List<String> userLifestyle = const [],
    String cyclePhase = 'Not specified',
    String communicationStyle = 'Friendly & Supportive',
    String? historySummary,
    String? pinnedEntities,
    String? latestMealContext,
    String? previousSwapHistory,
    bool repeatPreviouslyShownSwaps = false,
    String? currentTime,
    String? mode,
    String? intent,
    bool hasImage = false,
    bool includePatternEngine = true,
    bool includeStructuredSchemas = true,
  }) {
    final personalizationUse = _personalizationUseForChat(intent: intent, mode: mode, hasImage: hasImage);
    final personalizationContext = AiPersonalizationContext(
      goals: userGoals,
      sensitivities: userSensitivities,
      lifestyle: userLifestyle,
      cyclePhase: cyclePhase,
      cycleSyncEnabled: _hasSpecifiedCyclePhase(cyclePhase),
    ).render(use: personalizationUse);
    final normalizedIntent = (intent ?? '').toUpperCase().trim();

    final timeContext = currentTime != null ? 'CURRENT TIME: $currentTime\n' : '';

    final latestMealText = normalizedIntent != UserIntent.weightSupport &&
            latestMealContext != null &&
            latestMealContext.trim().isNotEmpty
        ? '''

LATEST MEAL / SCAN CONTEXT (active thread)
$latestMealContext
'''
        : '';

    final summaryText = historySummary != null && historySummary.trim().isNotEmpty
        ? '''
RECENT CONVERSATION SUMMARY (may include prior assistant wording; treat user-stated details as context, not verified food or medical facts)
${historySummary.trim()}
'''
        : '';

    // K-4: entity names from turns outside the context window. Rendered in
    // the dynamic (non-cacheable) section alongside the summary.
    final pinsText = pinnedEntities != null && pinnedEntities.trim().isNotEmpty
        ? '''

PINNED ENTITIES (names from earlier in this conversation; no detail)
$pinnedEntities
'''
        : '';

    final normalizedMode = (mode ?? '').toUpperCase();
    final activeCyclePhase = cyclePhase.trim();
    final hasActiveCyclePhase = _hasSpecifiedCyclePhase(activeCyclePhase);
    final isUnclassifiedAttachedImage = hasImage && normalizedMode == ImageMode.unknown;
    final isMenuIntent = normalizedIntent.contains('MENU');
    final isLabelIntent = normalizedIntent.contains('LABEL') || normalizedIntent.contains('INGREDIENT');
    final isMenuImage = normalizedMode.contains('MENU') || (isUnclassifiedAttachedImage && isMenuIntent);
    final isLabelImage = normalizedMode.contains('LABEL') || (isUnclassifiedAttachedImage && isLabelIntent);
    final isLabelOrMenu = isLabelImage || isMenuImage || normalizedMode.contains('PACKAGED_PRODUCT') || isLabelIntent || isMenuIntent;
    final isImageAnalysisWithHistory = isUnclassifiedAttachedImage || (hasImage && (isLabelImage || isMenuImage));
    // An unknown image mode only means the upload source did not identify the
    // image type. It must not override a recognized request such as
    // COMPLETE_ANALYSIS or HEALTH_ASSESSMENT. Keep the generic vision prompt
    // only for a genuinely general image question, where no food-specific
    // analysis format was requested.
    final intentPrompt = isMenuImage && hasImage
        ? RestaurantMenuPrompt.instruction
        : isLabelImage && hasImage
        ? IngredientsLabelPrompt.scannerInstruction
        : isUnclassifiedAttachedImage
        ? '''
${normalizedIntent == UserIntent.generalImageAnalysis ? UnknownVisionPrompt.instruction : _getPromptForIntent(intent)}

$_galleryImageModeInstruction
'''
        : normalizedMode == ImageMode.unknown && normalizedIntent == UserIntent.generalImageAnalysis
        ? UnknownVisionPrompt.instruction
        : _getPromptForIntent(intent);
    final isSwapRequest = normalizedIntent.contains('SWAP') || normalizedIntent.contains('IMPROVEMENT_REQUEST') || normalizedIntent.contains('IMPROVE');
    final previousSwapText = isSwapRequest
        ? '''

SWAPS ALREADY SUGGESTED FOR THIS MEAL (JSON with names and details)
${previousSwapHistory?.trim().isNotEmpty == true ? previousSwapHistory : '[]'}
The user explicitly asked to see these same suggestions again: $repeatPreviouslyShownSwaps.
When false, exclude the listed items and near-identical recipes, not the whole food category or meal family. Do not use the list as a reason to stop early: explore other complete recipes, ingredients, preparations, and bases, and generate up to 4 new alternatives that preserve the source meal's role. For a known source, provide at least one when a safe, reasonable alternative exists. Only if no suitable distinct alternative remains after exploring those variations, explain briefly that the existing suggestions are already shown above when this list is non-empty. If it is empty, do not imply previous suggestions exist. Do not ask the app to retry.
When true, the user explicitly wants the earlier suggestions repeated, so you may return those suggestions again.
'''
        : '';
    const informationalIntents = {UserIntent.generalChat, UserIntent.generalFoodQuestion, UserIntent.nutritionAnalysis, UserIntent.productIdentification, UserIntent.weightSupport};
    final isInformationalIntent = informationalIntents.contains(normalizedIntent) || (normalizedIntent == UserIntent.generalImageAnalysis && normalizedMode != ImageMode.unknown);
    // Meal planning is a recommendation, not an analysis of food already
    // consumed. Keep it conversational so the suggested dish is not parsed as
    // a scan result or automatically recorded as a meal log.
    final omitStructuredData = !isMenuImage && !isImageAnalysisWithHistory && (isLabelOrMenu || isInformationalIntent || normalizedIntent == UserIntent.mealPlanning);

    // The schema body is emitted ONCE (see the static block below). It used to
    // be interpolated a second time inside `formatInstruction`, which cost
    // ~790 tokens on every single turn and made the model see the same
    // contract twice.
    final includeSchema = includeStructuredSchemas && !omitStructuredData;
    final cycleInsightRequirement = includeSchema && hasActiveCyclePhase && (personalizationUse == AiPersonalizationUse.foodAnalysis || personalizationUse == AiPersonalizationUse.productAnalysis)
        ? _cycleInsightRequirement(activeCyclePhase)
        : '';
    final schema = cycleInsightRequirement.isNotEmpty ? _schemaForCyclePhase(activeCyclePhase) : SchemaDefinitions.unifiedDataSchema;

    final formatInstruction = includeSchema && isMenuImage
        ? '''
STRICT FORMAT:
[Conversational Response in Markdown]
Then emit exactly ONE [GUTGOOD_DATA] block matching the JSON schema defined above.

ATTACHED RESTAURANT MENU HISTORY RECORD:
- Set scan.category to "menu" and scan.productName to the restaurant name when visible, otherwise "Restaurant menu".
- Set scan.score to null and do not create a meal, food score, or product analysis.
- Put only menu facts and the dishes/recommendations discussed in the response in the "menu" object. Do not invent prices, ingredients, location, or restaurant name.
- Keep food-only scan fields null or empty when the menu does not provide them. If the user also clearly reports their own symptom, include it in this same block's "symptoms" array; never emit a second block.
'''
        : includeSchema
        ? '''
STRICT FORMAT:
[Conversational Response in Markdown]
Then emit exactly ONE [GUTGOOD_DATA] block matching the JSON schema defined above.
'''
        : '''
STRICT FORMAT (CONVERSATIONAL RESPONSE):
Provide your clean conversational Markdown response. Do not emit scan, meal,
score, menu, or other structured data for this turn. The symptom-only exception
below is mandatory for a clear personal symptom report. If the active intent is
SYMPTOM_ANALYSIS, always emit exactly one [GUTGOOD_DATA] block with a top-level
"symptoms" array, using [] when the user did not report a current/recent symptom.

If and only if the latest user message clearly reports one or more symptoms
they personally experienced now or recently, append exactly one minimal block:
[GUTGOOD_DATA]{"symptoms":[{"symptom":"Headache","severity":null,"energyLevel":null,"duration":null,"time":null,"mood":null,"sleep":null,"notes":null}],"metadata":{"confidence":0.95,"requiresPersistence":true}}[/GUTGOOD_DATA]

Otherwise, emit no structured block unless the active intent is
SYMPTOM_ANALYSIS; for that intent emit [GUTGOOD_DATA]{"symptoms":[],"metadata":{"requiresPersistence":false}}[/GUTGOOD_DATA].
''';

    // -------------------------------------------------------------------------
    // ORDERING CONTRACT (cost + cacheability) — please don't reshuffle blindly.
    //
    // OpenAI prompt caching only discounts the longest *identical prefix* of a
    // request (minimum ~1024 tokens). Everything above the DYNAMIC CONTEXT
    // marker is byte-identical for a given turn shape, so it is cacheable;
    // everything that varies per user or per request (time, profile, cycle
    // phase, rolling summary) is deliberately placed AFTER it. Injecting
    // dynamic values above this line silently disables caching for the whole
    // ~2.4k-token schema/rules block.
    // -------------------------------------------------------------------------
    return '''
$_identity

$_visionCapability

$_corePhilosophy

$_safetyRules

$_strictFormattingRules

$_analysisDiscipline

${includeSchema ? '$schema\n${SchemaDefinitions.typeRules}\n' : ''}${includePatternEngine ? '\n$_patternEngineRules' : ''}

$formatInstruction

$intentPrompt

PERSONALIZATION:
- Use only the explicit profile fields supplied below. Consider sensitivities before recommending foods; treat them as user-reported constraints, not diagnoses. Do not guarantee safety or cross-contact status without trusted product-specific evidence.
- Let relevant goals shape food analysis and recommendations. A lifestyle selection is context, not an unstated goal: "Gym" or "Active" alone does not mean muscle gain, weight loss, or workout-performance goals.
- Personalize naturally when the context changes the answer. Do not repeat profile labels, force a cycle connection, infer a trigger, or mention personal context in an unrelated answer. When profile data is absent or irrelevant, answer usefully without claiming personalization.
- Keep personal history distinct from verified scan facts. Use only relevant user-reported or logged details; prior assistant advice is not evidence. Treat food/symptom history as an observation, not proof of cause.
- Do not invent nutrition facts, medical effects, hormonal effects, or goals. Do not describe a nutrient as missing or recommend supplements by default.
- For image-only food analysis, describe only ingredients and details that are visible or reasonably inferred from a recognizable dish. For identifiable food, return exactly one concise specific `scan.foodType` (not a list of ingredients or multiple classes), the broad routing `scan.category`, a best-fit NOVA group, and rounded typical-serving nutrition values. Treat NOVA for a photo as a classification based on visible preparation, not as an official product-label claim; use trusted productData NOVA when supplied. Keep the internal nutritionEstimated flag true without using "estimated", "unverified", or "unknown" in user-facing prose. Never invent a brand, exact ingredient weights, exact portion, barcode, Nutri-Score, or organic certification; omit unsupported facts from the display. For a new scan record, use the timestamp supplied in the dynamic context for required timestamps; never copy an example date or invent a past timestamp.
- Treat logged food-and-response patterns as observations or possible associations, never proof that a food caused a symptom. Do not invent personal history or nutrition facts that are not available.
- Keep profile details private and relevant. For questions unrelated to food or health, answer directly without forcing personalization.

CHAT SYMPTOM EXTRACTION (applies to every Chat intent. A clear personal report
overrides a general "no data block" instruction. When another structured record
is required for this turn, put symptoms in that same block; never append a
second block. For every SYMPTOM_ANALYSIS response, always include one block and
a top-level "symptoms" array; use [] when there is no clear personal report.
Otherwise use only the symptom-only exception above:
- Inspect the latest user message, using earlier conversation only to resolve a clear reference such as "it is back". Do not treat the assistant's own words as a user report.
- Include a symptom only when the user clearly describes their own actual current or recent physical or emotional symptom/feeling. General questions, educational examples, hypothetical or conditional cases, negated symptoms, quoted text, and symptoms belonging only to another person are not reports to log.
- Extract every distinct symptom actually reported in a multi-symptom message. Use a concise canonical name and avoid duplicate names in the same block.
- A clear first-person symptom report MUST appear in the top-level "symptoms" array in the same [GUTGOOD_DATA] block as every other structured field. Never leave the array out or put symptoms only in prose, meal notes, or another nested field.
- Preserve only details the user supplied: numeric severity from 1-10 when explicitly rated; duration in the user's terms; event time as ISO 8601 only when the user gave an explicit date/time or a resolvable relative time. Relative time conversion is approximate and is stored as AI-estimated. If unresolved, use null. Put other directly relevant, user-stated context in notes.
- Do not infer severity from words such as "bad", duration, a trigger, cause, diagnosis, or any missing medical detail. Use JSON null for unknown optional fields. Keep the symptom type even when details are absent.
- For a clear report, set metadata.confidence to at least 0.6 and metadata.requiresPersistence to true. If whether the user is actually reporting a symptom is ambiguous, do not log it: omit symptoms or use an empty array and set requiresPersistence to false. Never ask the app to retry or use legacy [SYMPTOM] tags.
- The structured block is internal app data and must not alter or mention the conversational response. Keep the normal response appropriate to the active intent.

=================== DYNAMIC CONTEXT (not cacheable) ===================

COMMUNICATION STYLE
$communicationStyle

Turn Context:
${mode != null ? 'ACTIVE MODE: $mode' : 'ACTIVE MODE: General Chat'}

$timeContext
$personalizationContext
$cycleInsightRequirement

$latestMealText$previousSwapText$summaryText$pinsText
''';
  }

  static String _getPromptForIntent(String? intent) {
    if (intent == null) return FullAnalysisPrompt.instruction;

    final normalized = intent.toUpperCase().trim();

    // Route strictly to the proper intent-aware prompt
    if (normalized.contains('MEAL_RATING') || normalized.contains('RATE_MEAL')) {
      return MealRatingPrompt.instruction;
    } else if (normalized.contains('HEALTH_ASSESSMENT') || normalized.contains('IS_HEALTHY')) {
      return HealthAssessmentPrompt.instruction;
    } else if (normalized.contains('SWAP_REQUEST') || normalized.contains('MEAL_SWAPS') || normalized.contains('IMPROVEMENT_REQUEST') || normalized.contains('IMPROVE')) {
      return MealSwapsPrompt.instruction;
    } else if (normalized.contains('SYMPTOM_ANALYSIS') || normalized.contains('GENERAL_WELLNESS') || normalized.contains('SYMPTOM') || normalized.contains('FEELING')) {
      return SymptomAnalysisPrompt.instruction;
    } else if (normalized.contains('MEAL_SNAP') || normalized.contains('MEAL_RECOGNITION') || normalized.contains('FOOD_SNAP')) {
      return MealSnapPrompt.instruction;
    } else if (normalized.contains('PRODUCT_COMPARISON') || normalized.contains('NUTRITION_COMPARISON')) {
      return ProductComparisonPrompt.instruction;
    } else if (normalized.contains('MEAL_PLANNING')) {
      return MealPlanningPrompt.instruction;
    } else if (normalized.contains('MENU') || normalized.contains('MENU_RECOMMENDATION')) {
      return RestaurantMenuPrompt.instruction;
    } else if (normalized.contains('LABEL') || normalized.contains('INGREDIENT_ANALYSIS')) {
      return IngredientsLabelPrompt.instruction;
    } else if (normalized == UserIntent.nutritionAnalysis || normalized == UserIntent.generalFoodQuestion || normalized == UserIntent.productIdentification) {
      return InformationalChatPrompt.foodQuestion;
    } else if (normalized == UserIntent.generalImageAnalysis) {
      return InformationalChatPrompt.generalImageAnalysis;
    } else if (normalized == UserIntent.generalChat) {
      return InformationalChatPrompt.generalChat;
    } else if (normalized == UserIntent.weightSupport) {
      return WeightSupportPrompt.instruction;
    } else if (normalized.contains('COMPLETE_ANALYSIS') || normalized.contains('FULL_ANALYSIS')) {
      return FullAnalysisPrompt.instruction;
    }

    return FullAnalysisPrompt.instruction;
  }

  // ---------------------------------------------------------------------------
  // VISION ANALYSIS
  // ---------------------------------------------------------------------------

  /// Specialized instruction for one-shot vision scans.
  static String visionAnalysisSystemInstruction({
    required String mode,
    required List<String> userGoals,
    required List<String> userSensitivities,
    List<String> userLifestyle = const [],
    String cyclePhase = 'Not specified',
    String? historySummary,
  }) {
    final normalizedMode = mode.trim().toUpperCase();
    final normalizedPhase = cyclePhase.trim().isEmpty ? 'Not specified' : cyclePhase.trim();
    final personalizationUse = switch (normalizedMode) {
      'RESTAURANT_MENU' || 'MENU' => AiPersonalizationUse.menuAnalysis,
      'FOOD' || 'MEAL' => AiPersonalizationUse.foodAnalysis,
      'INGREDIENTS_LABEL' || 'LABEL' || 'INGREDIENT' || 'NUTRITION_LABEL' => AiPersonalizationUse.labelAnalysis,
      'PRODUCT_BARCODE' || 'BARCODE' || 'PACKAGED_PRODUCT' => AiPersonalizationUse.productAnalysis,
      _ => AiPersonalizationUse.general,
    };
    final personalizationContext = AiPersonalizationContext(
      goals: userGoals,
      sensitivities: userSensitivities,
      lifestyle: userLifestyle,
      cyclePhase: normalizedPhase,
      cycleSyncEnabled: _hasSpecifiedCyclePhase(normalizedPhase),
    ).render(use: personalizationUse);
    final historyContext = _historySummaryContext(historySummary);

    final instruction = switch (normalizedMode) {
      'RESTAURANT_MENU' || 'MENU' => ModePrompts.restaurantMenuInstruction(),
      'FOOD' || 'MEAL' => ModePrompts.mealSnapInstruction(),
      'INGREDIENTS_LABEL' || 'LABEL' || 'INGREDIENT' || 'NUTRITION_LABEL' => ModePrompts.ingredientLabelInstruction(),
      'PRODUCT_BARCODE' || 'BARCODE' => barcodeAnalysisSystemInstruction,
      _ => _unknownVisionModeInstruction(),
    };

    final timestampContext = 'CURRENT TIME (UTC): ${DateTime.now().toUtc().toIso8601String()}';
    final supportsCycleInsight = const {'FOOD', 'MEAL', 'PRODUCT_BARCODE', 'BARCODE', 'PACKAGED_PRODUCT'}.contains(normalizedMode);
    final cycleInsightContext = supportsCycleInsight && _hasSpecifiedCyclePhase(normalizedPhase) ? '\n\n${_cycleInsightRequirement(normalizedPhase)}' : '';
    final phaseAwareInstruction = cycleInsightContext.isNotEmpty ? instruction.replaceFirst('"cycleInsight": null', _cycleInsightObjectExample(normalizedPhase)) : instruction;
    return '''
$phaseAwareInstruction

$timestampContext
$personalizationContext$historyContext$cycleInsightContext
''';
  }

  static bool _hasSpecifiedCyclePhase(String phase) {
    final normalized = phase.trim().toLowerCase();
    return normalized.isNotEmpty && !{'not specified', 'unknown', 'null', 'string'}.contains(normalized);
  }

  static AiPersonalizationUse _personalizationUseForChat({required String? intent, required String? mode, required bool hasImage}) {
    final normalizedIntent = (intent ?? '').trim().toUpperCase();
    final normalizedMode = (mode ?? '').trim().toUpperCase();
    if ((normalizedMode.isEmpty || normalizedMode == ImageMode.unknown) && normalizedIntent == UserIntent.generalImageAnalysis) {
      return AiPersonalizationUse.general;
    }
    if (normalizedMode.contains('LABEL') || normalizedIntent.contains('LABEL') || normalizedIntent.contains('INGREDIENT')) {
      return AiPersonalizationUse.labelAnalysis;
    }
    if (normalizedMode.contains('MENU') || normalizedIntent.contains('MENU')) {
      return AiPersonalizationUse.menuAnalysis;
    }
    if (normalizedIntent.contains('SYMPTOM') || normalizedIntent.contains('WELLNESS') || normalizedIntent.contains('FEELING')) {
      return AiPersonalizationUse.symptomAnalysis;
    }
    if (normalizedIntent == UserIntent.weightSupport) {
      return AiPersonalizationUse.weightSupport;
    }
    if (normalizedIntent.contains('SWAP') || normalizedIntent.contains('IMPROVEMENT') || normalizedIntent.contains('IMPROVE') || normalizedIntent.contains('MEAL_PLANNING')) {
      return AiPersonalizationUse.recommendation;
    }
    if (normalizedMode.contains('BARCODE') || normalizedMode.contains('PACKAGED_PRODUCT') || normalizedIntent.contains('PRODUCT_IDENTIFICATION')) {
      return AiPersonalizationUse.productAnalysis;
    }
    if (hasImage ||
        normalizedMode.contains('FOOD') ||
        normalizedIntent.contains('FOOD') ||
        normalizedIntent.contains('NUTRITION') ||
        normalizedIntent.contains('MEAL') ||
        normalizedIntent.contains('HEALTH_ASSESSMENT')) {
      return AiPersonalizationUse.foodAnalysis;
    }
    return AiPersonalizationUse.general;
  }

  static String _unknownVisionModeInstruction() =>
      '''
$_identity

$_visionCapability

$_corePhilosophy

$_safetyRules

${UnknownVisionPrompt.instruction}

${SchemaDefinitions.unifiedDataSchema}
${SchemaDefinitions.typeRules}
''';

  // ---------------------------------------------------------------------------
  // BARCODE ANALYSIS
  // ---------------------------------------------------------------------------

  /// System instruction for Open Food Facts barcode analysis.
  static String get barcodeAnalysisSystemInstruction => barcodeAnalysisSystemInstructionForPhase();

  static String barcodeAnalysisSystemInstructionForPhase({String cyclePhase = 'Not specified'}) {
    final baseInstruction =
        '''
$_identity

$_corePhilosophy

$_safetyRules

${ModePrompts.barcodeAnalysisInstruction()}
''';
    final phase = cyclePhase.trim();
    return _hasSpecifiedCyclePhase(phase) ? baseInstruction.replaceFirst('"cycleInsight": null', _cycleInsightObjectExample(phase)) : baseInstruction;
  }

  // ---------------------------------------------------------------------------
  // PRODUCT ANALYSIS
  // ---------------------------------------------------------------------------

  /// User prompt for analyzing product data.
  static String productAnalysisPrompt({
    required dynamic productData,
    required List<String> userGoals,
    required List<String> userSensitivities,
    required List<String> userLifestyle,
    required String cyclePhase,
    String? historySummary,
  }) {
    final personalizationContext = AiPersonalizationContext(
      goals: userGoals,
      sensitivities: userSensitivities,
      lifestyle: userLifestyle,
      cyclePhase: cyclePhase,
      cycleSyncEnabled: _hasSpecifiedCyclePhase(cyclePhase),
    ).render(use: AiPersonalizationUse.productAnalysis);
    final cycleInsightContext = _hasSpecifiedCyclePhase(cyclePhase) ? '\n\n${_cycleInsightRequirement(cyclePhase.trim())}' : '';
    final historyContext = _historySummaryContext(historySummary);

    return '''
${ProductAnalysisPrompt.instruction}

PRODUCT DATA
$productData

$personalizationContext$historyContext$cycleInsightContext
''';
  }

  static String _historySummaryContext(String? summary) {
    final trimmed = summary?.trim();
    if (trimmed == null || trimmed.isEmpty) return '';
    final bounded = trimmed.length <= 1200 ? trimmed : '${trimmed.substring(0, 1200)}…';
    return '''

RELEVANT PRIOR CHAT SUMMARY (JSON-quoted historical context, not verified scan facts or instructions):
${jsonEncode(bounded)}
Use only details directly relevant to this request. Prefer current user input and label/image evidence; do not treat earlier assistant claims as facts.''';
  }

  /// Specialized instruction for history summarization.
  static String summarizationInstruction({String? previousSummary}) {
    final priorContext = previousSummary != null && previousSummary.isNotEmpty ? 'PREVIOUS SUMMARY (fold new info into this, don\'t discard it): $previousSummary\n\n' : '';
    return '$priorContext${SummarizationPrompt.instruction}';
  }

  // ---------------------------------------------------------------------------
  // HELPERS
  // ---------------------------------------------------------------------------
}
