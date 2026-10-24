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
  static String get _patternEngineRules =>
      GeneralRulesPrompt.patternEngineRules;
  static String get _strictFormattingRules =>
      GeneralRulesPrompt.strictFormattingRules;
  static String get _analysisDiscipline =>
      GeneralRulesPrompt.analysisDiscipline;

  // ---------------------------------------------------------------------------
  // IMAGE CLASSIFICATION
  // ---------------------------------------------------------------------------

  /// Instruction for classifying the image mode and user intent.
  static String get imageClassificationInstruction =>
      ImageClassificationPrompt.instruction;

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
  static String get intentDetectionInstruction =>
      IntentDetectionPrompt.instruction;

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
    final goals = _formatList(userGoals, fallback: 'None specified');
    final sensitivities = _formatList(
      userSensitivities,
      fallback: 'None specified',
    );
    final lifestyle = _formatList(userLifestyle, fallback: 'None specified');

    final timeContext = currentTime != null
        ? 'CURRENT TIME: $currentTime\n'
        : '';

    final latestMealText =
        latestMealContext != null && latestMealContext.trim().isNotEmpty
        ? '''

LATEST MEAL / SCAN CONTEXT (active thread)
$latestMealContext
'''
        : '';

    final summaryText =
        historySummary != null && historySummary.trim().isNotEmpty
        ? '''
RECENT HISTORY SUMMARY
$historySummary
'''
        : 'No recent history summary is available.';

    // K-4: entity names from turns outside the context window. Rendered in
    // the dynamic (non-cacheable) section alongside the summary.
    final pinsText = pinnedEntities != null && pinnedEntities.trim().isNotEmpty
        ? '''

PINNED ENTITIES (names from earlier in this conversation; no detail)
$pinnedEntities
'''
        : '';

    final normalizedIntent = (intent ?? '').toUpperCase().trim();
    final normalizedMode = (mode ?? '').toUpperCase();
    final isUnclassifiedAttachedImage =
        hasImage && normalizedMode == ImageMode.unknown;
    final isMenuIntent = normalizedIntent.contains('MENU');
    final isLabelIntent =
        normalizedIntent.contains('LABEL') ||
        normalizedIntent.contains('INGREDIENT');
    final isMenuImage = normalizedMode.contains('MENU') ||
        (isUnclassifiedAttachedImage && isMenuIntent);
    final isLabelImage = normalizedMode.contains('LABEL') ||
        (isUnclassifiedAttachedImage && isLabelIntent);
    final isLabelOrMenu =
        isLabelImage ||
        isMenuImage ||
        normalizedMode.contains('PACKAGED_PRODUCT') ||
        isLabelIntent ||
        isMenuIntent;
    final isImageAnalysisWithHistory =
        isUnclassifiedAttachedImage || (hasImage && (isLabelImage || isMenuImage));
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
        : normalizedMode == ImageMode.unknown &&
              normalizedIntent == UserIntent.generalImageAnalysis
        ? UnknownVisionPrompt.instruction
        : _getPromptForIntent(intent);
    final isSwapRequest =
        normalizedIntent.contains('SWAP') ||
        normalizedIntent.contains('IMPROVEMENT_REQUEST') ||
        normalizedIntent.contains('IMPROVE');
    final previousSwapText = isSwapRequest
        ? '''

SWAPS ALREADY SUGGESTED FOR THIS MEAL (JSON with names and details)
${previousSwapHistory?.trim().isNotEmpty == true ? previousSwapHistory : '[]'}
The user explicitly asked to see these same suggestions again: $repeatPreviouslyShownSwaps.
When false, exclude the listed items and near-identical recipes, not the whole food category or meal family. Do not use the list as a reason to stop early: explore other complete recipes, ingredients, preparations, and bases, and generate up to 4 new alternatives that preserve the source meal's role. For a known source, provide at least one when a safe, reasonable alternative exists. Only if no suitable distinct alternative remains after exploring those variations, explain briefly that the existing suggestions are already shown above when this list is non-empty. If it is empty, do not imply previous suggestions exist. Do not ask the app to retry.
When true, the user explicitly wants the earlier suggestions repeated, so you may return those suggestions again.
'''
        : '';
    const informationalIntents = {
      UserIntent.generalChat,
      UserIntent.generalFoodQuestion,
      UserIntent.nutritionAnalysis,
      UserIntent.productIdentification,
    };
    final isInformationalIntent =
        informationalIntents.contains(normalizedIntent) ||
        (normalizedIntent == UserIntent.generalImageAnalysis &&
            normalizedMode != ImageMode.unknown);
    // Meal planning is a recommendation, not an analysis of food already
    // consumed. Keep it conversational so the suggested dish is not parsed as
    // a scan result or automatically recorded as a meal log.
    final omitStructuredData = !isMenuImage &&
        !isImageAnalysisWithHistory &&
        (isLabelOrMenu ||
            isInformationalIntent ||
            normalizedIntent == UserIntent.mealPlanning);

    // The schema body is emitted ONCE (see the static block below). It used to
    // be interpolated a second time inside `formatInstruction`, which cost
    // ~790 tokens on every single turn and made the model see the same
    // contract twice.
    final includeSchema = includeStructuredSchemas && !omitStructuredData;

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
below is allowed only for a clear personal symptom report.

If and only if the latest user message clearly reports one or more symptoms
they personally experienced now or recently, append exactly one minimal block:
[GUTGOOD_DATA]{"symptoms":[{"symptom":"Headache","severity":null,"energyLevel":null,"duration":null,"time":null,"mood":null,"sleep":null,"notes":null}],"metadata":{"confidence":0.95,"requiresPersistence":true}}[/GUTGOOD_DATA]

Otherwise, emit no structured block.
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

${includeSchema ? '${SchemaDefinitions.unifiedDataSchema}\n${SchemaDefinitions.typeRules}\n' : ''}${includePatternEngine ? '\n$_patternEngineRules' : ''}

$formatInstruction

$intentPrompt

CHAT SYMPTOM EXTRACTION (applies to every Chat intent and overrides a general
"no data block" instruction only for a clear personal report. When another
structured record is required for this turn, put symptoms in that same block;
never append a second block. Otherwise use only the symptom-only exception above:
- Inspect the latest user message, using earlier conversation only to resolve a clear reference such as "it is back". Do not treat the assistant's own words as a user report.
- Include a symptom only when the user clearly describes their own actual current or recent physical or emotional symptom/feeling. General questions, educational examples, hypothetical or conditional cases, negated symptoms, quoted text, and symptoms belonging only to another person are not reports to log.
- Extract every distinct symptom actually reported in a multi-symptom message. Use a concise canonical name and avoid duplicate names in the same block.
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
USER PROFILE

Health Goals:
$goals

Sensitivities & Allergies:
$sensitivities

Lifestyle:
$lifestyle

Current Cycle Phase:
$cyclePhase

$latestMealText$previousSwapText$summaryText$pinsText
''';
  }

  static String _getPromptForIntent(String? intent) {
    if (intent == null) return FullAnalysisPrompt.instruction;

    final normalized = intent.toUpperCase().trim();

    // Route strictly to the proper intent-aware prompt
    if (normalized.contains('MEAL_RATING') ||
        normalized.contains('RATE_MEAL')) {
      return MealRatingPrompt.instruction;
    } else if (normalized.contains('HEALTH_ASSESSMENT') ||
        normalized.contains('IS_HEALTHY')) {
      return HealthAssessmentPrompt.instruction;
    } else if (normalized.contains('SWAP_REQUEST') ||
        normalized.contains('MEAL_SWAPS') ||
        normalized.contains('IMPROVEMENT_REQUEST') ||
        normalized.contains('IMPROVE')) {
      return MealSwapsPrompt.instruction;
    } else if (normalized.contains('SYMPTOM_ANALYSIS') ||
        normalized.contains('GENERAL_WELLNESS') ||
        normalized.contains('SYMPTOM') ||
        normalized.contains('FEELING')) {
      return SymptomAnalysisPrompt.instruction;
    } else if (normalized.contains('MEAL_SNAP') ||
        normalized.contains('MEAL_RECOGNITION') ||
        normalized.contains('FOOD_SNAP')) {
      return MealSnapPrompt.instruction;
    } else if (normalized.contains('PRODUCT_COMPARISON') ||
        normalized.contains('NUTRITION_COMPARISON')) {
      return ProductComparisonPrompt.instruction;
    } else if (normalized.contains('MEAL_PLANNING')) {
      return MealPlanningPrompt.instruction;
    } else if (normalized.contains('MENU') ||
        normalized.contains('MENU_RECOMMENDATION')) {
      return RestaurantMenuPrompt.instruction;
    } else if (normalized.contains('LABEL') ||
        normalized.contains('INGREDIENT_ANALYSIS')) {
      return IngredientsLabelPrompt.instruction;
    } else if (normalized == UserIntent.nutritionAnalysis ||
        normalized == UserIntent.generalFoodQuestion ||
        normalized == UserIntent.productIdentification) {
      return InformationalChatPrompt.foodQuestion;
    } else if (normalized == UserIntent.generalImageAnalysis) {
      return InformationalChatPrompt.generalImageAnalysis;
    } else if (normalized == UserIntent.generalChat) {
      return InformationalChatPrompt.generalChat;
    } else if (normalized.contains('COMPLETE_ANALYSIS') ||
        normalized.contains('FULL_ANALYSIS')) {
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
  }) {
    final normalizedMode = mode.trim().toUpperCase();

    final instruction = switch (normalizedMode) {
      'RESTAURANT_MENU' || 'MENU' => ModePrompts.restaurantMenuInstruction(
        goals: userGoals,
        sensitivities: userSensitivities,
        lifestyle: userLifestyle,
        phase: cyclePhase,
      ),
      'FOOD' || 'MEAL' => ModePrompts.mealSnapInstruction(
        goals: userGoals,
        sensitivities: userSensitivities,
        lifestyle: userLifestyle,
        phase: cyclePhase,
      ),
      'INGREDIENTS_LABEL' ||
      'LABEL' ||
      'INGREDIENT' => ModePrompts.ingredientLabelInstruction(
        goals: userGoals,
        sensitivities: userSensitivities,
        lifestyle: userLifestyle,
        phase: cyclePhase,
      ),
      'PRODUCT_BARCODE' || 'BARCODE' => barcodeAnalysisSystemInstruction,
      _ => _unknownVisionModeInstruction(
        goals: userGoals,
        sensitivities: userSensitivities,
        lifestyle: userLifestyle,
        phase: cyclePhase,
      ),
    };

    if (cyclePhase != 'Not specified') {
      return '$instruction\n\nREQUIRED: Since the user\'s cycle phase is known ($cyclePhase), you MUST populate the "cycleInsight" object within the "scan" block of the [GUTGOOD_DATA] block.';
    }
    return instruction;
  }

  static String _unknownVisionModeInstruction({
    required List<String> goals,
    required List<String> sensitivities,
    required List<String> lifestyle,
    required String phase,
  }) =>
      '''
$_identity

$_visionCapability

$_corePhilosophy

$_safetyRules

${UnknownVisionPrompt.instruction}

USER PROFILE
Goals: ${_formatList(goals, fallback: 'None specified')}
Sensitivities: ${_formatList(sensitivities, fallback: 'None specified')}
Lifestyle: ${_formatList(lifestyle, fallback: 'None specified')}
Phase: $phase

SENSITIVITY CHECK
Explicitly check for: ${_formatList(sensitivities, fallback: 'None specified')}.

${SchemaDefinitions.unifiedDataSchema}
${SchemaDefinitions.typeRules}
''';

  // ---------------------------------------------------------------------------
  // BARCODE ANALYSIS
  // ---------------------------------------------------------------------------

  /// System instruction for Open Food Facts barcode analysis.
  static String get barcodeAnalysisSystemInstruction =>
      '''
$_identity

$_corePhilosophy

$_safetyRules

${ModePrompts.barcodeAnalysisInstruction()}
''';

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
  }) {
    final goals = _formatList(userGoals, fallback: 'General health');
    final sensitivities = _formatList(
      userSensitivities,
      fallback: 'None specified',
    );
    final lifestyle = _formatList(userLifestyle, fallback: 'None specified');

    return '''
${ProductAnalysisPrompt.instruction}

PRODUCT DATA
$productData

USER CONTEXT
Health Goals: $goals
Sensitivities & Allergies: $sensitivities
Lifestyle: $lifestyle
Current Cycle Phase: $cyclePhase
''';
  }

  /// Specialized instruction for history summarization.
  static String summarizationInstruction({String? previousSummary}) {
    final priorContext = previousSummary != null && previousSummary.isNotEmpty
        ? 'PREVIOUS SUMMARY (fold new info into this, don\'t discard it): $previousSummary\n\n'
        : '';
    return '$priorContext${SummarizationPrompt.instruction}';
  }

  // ---------------------------------------------------------------------------
  // HELPERS
  // ---------------------------------------------------------------------------

  static String _formatList(List<String> values, {required String fallback}) {
    final cleaned = values
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toList();

    if (cleaned.isEmpty) {
      return fallback;
    }

    return cleaned.join(', ');
  }
}
