import 'dart:convert';

import 'package:gutgood/core/ai/prompts/mode_prompts.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/cycle_sync_prompt.dart';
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

  /// Compact cycle insight instruction for **chat turns only** (1–2 sentences,
  /// ≤35 words). Scan-screen turns use [_cycleSyncScanInstruction] instead,
  /// which produces the full 5-field rich output mapped to [CycleInsight].
  static const String _cycleInsightRequirement = '''
CYCLE INSIGHT REQUIREMENT:
The server appends the caller's authoritative profile context to this system instruction. When that context says Cycle Sync is enabled with an active phase and this turn returns a structured food or product `scan` object, `scan.cycleInsight` MUST be a non-null object with `phase` exactly matching the server supplied phase, a concise `description` (1-2 sentences, preferably under 35 words), and `tags` (use `[]` unless supported tags add value). Never omit it because a phase-specific effect is uncertain. Use null only when Cycle Sync is disabled or no phase is supplied.
- Ground the description in the specific food or meal and facts supported by the image, user text, trusted data, or scan analysis. Label image-based nutrition as an estimate, not a measured fact.
- Use a user goal only when it is explicitly selected or stated and relevant. A lifestyle label alone is not a goal.
- Mention the selected phase as context, but do not imply that the phase caused a food effect or that the food has a unique phase-specific benefit. If no such connection is supported, say briefly how the food can fit during the selected phase and offer a practical observation based on its known nutrition (for example, balancing a high-sugar, low-protein dessert with a protein- or fiber-rich choice).
- Do not infer symptoms, cravings, hormone effects, medical needs, or phase-specific nutrient requirements.
- Keep `tags` empty unless specific, supported tags add value. Use null only when cycle sync is disabled or no phase is specified.
''';

  /// Rich cycle insight instruction for **scanner analysis turns**.
  /// Produces the full rich [CycleInsight] schema:
  /// statusBadge, headline, description, pairings.
  static String get _cycleSyncScanInstruction => CycleSyncPrompt.scanInstruction;

  /// Schema placeholder injected into mode-prompt strings for the rich scan
  /// variant. Replaces the `"cycleInsight": null` sentinel so the AI sees the
  /// full field contract before the scan instruction is appended.
  static const String _richCycleInsightPlaceholder =
      '"cycleInsight": {"phase": "<exact active phase from server profile>", '
      '"statusBadge": "<Supportive food choice|Good foundation for your meal|Helpful hydration boost|Easy to balance>", '
      '"headline": "<one short sentence>", '
      '"description": "<2-3 sentences>", '
      '"pairings": [{"food": "...", "nutrient": "...", "reason": "..."}], '
      '"tags": []}';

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
    List<String>? goals,
    List<String>? sensitivities,
    List<String>? lifestyle,
    bool cycleSyncEnabled = false,
    String? cyclePhase,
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
    final normalizedIntent = (intent ?? '').toUpperCase().trim();

    final timeContext = currentTime != null ? 'CURRENT TIME: $currentTime\n' : '';
    final clientProfileBlock = _buildClientProfileBlock(goals: goals, sensitivities: sensitivities, lifestyle: lifestyle, cycleSyncEnabled: cycleSyncEnabled, cyclePhase: cyclePhase);

    final latestMealText = normalizedIntent != UserIntent.weightSupport && latestMealContext != null && latestMealContext.trim().isNotEmpty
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
    final isUnclassifiedAttachedImage = hasImage && normalizedMode == ImageMode.unknown;
    final isMenuIntent = normalizedIntent.contains('MENU');
    final isLabelIntent = normalizedIntent.contains('LABEL') || normalizedIntent.contains('INGREDIENT');
    final isMenuImage = normalizedMode.contains('MENU') || (isUnclassifiedAttachedImage && isMenuIntent);
    final isLabelImage = normalizedMode.contains('LABEL') || (isUnclassifiedAttachedImage && isLabelIntent);
    final isLabelOrMenu = isLabelImage || isMenuImage || normalizedMode.contains('PACKAGED_PRODUCT') || isLabelIntent || isMenuIntent;
    final isImageAnalysisWithHistory = isUnclassifiedAttachedImage || (hasImage && (isLabelImage || isMenuImage));
    const informationalIntents = {UserIntent.generalChat, UserIntent.generalFoodQuestion, UserIntent.nutritionAnalysis, UserIntent.productIdentification, UserIntent.weightSupport};
    final isInformationalIntent = informationalIntents.contains(normalizedIntent) || (normalizedIntent == UserIntent.generalImageAnalysis && normalizedMode != ImageMode.unknown);

    final isFoodPhotoScan =
        hasImage &&
        !isLabelOrMenu &&
        (normalizedMode == 'FOOD' || normalizedMode == 'MEAL' || normalizedMode == 'CAMERA' || normalizedMode == 'GALLERY' || normalizedMode == ImageMode.unknown) &&
        !isInformationalIntent &&
        normalizedIntent != UserIntent.generalChat;

    // An unknown image mode only means the upload source did not identify the
    // image type. It must not override a recognized request such as
    // COMPLETE_ANALYSIS or HEALTH_ASSESSMENT. Keep the generic vision prompt
    // only for a genuinely general image question, where no food-specific
    // analysis format was requested.
    final intentPrompt = isMenuImage && hasImage
        ? RestaurantMenuPrompt.instruction
        : isLabelImage && hasImage
        ? IngredientsLabelPrompt.scannerInstruction
        : isFoodPhotoScan
        ? FullAnalysisPrompt.instruction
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
    // Meal planning is a recommendation, not an analysis of food already
    // consumed. Keep it conversational so the suggested dish is not parsed as
    // a scan result or automatically recorded as a meal log.
    final omitStructuredData = !isMenuImage && !isImageAnalysisWithHistory && (isLabelOrMenu || isInformationalIntent || normalizedIntent == UserIntent.mealPlanning);

    // The schema body is emitted ONCE (see the static block below). It used to
    // be interpolated a second time inside `formatInstruction`, which cost
    // ~790 tokens on every single turn and made the model see the same
    // contract twice.
    final includeSchema = includeStructuredSchemas && !omitStructuredData;
    final cycleInsightRequirement = includeSchema && _isCycleInsightTask(intent: intent, mode: mode, hasImage: hasImage) ? _cycleInsightRequirement : '';
    final schema = SchemaDefinitions.unifiedDataSchema;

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

${PersonalizationRulesPrompt.instruction}

CHAT SYMPTOM EXTRACTION:
- Extract clear personal symptom reports into top-level "symptoms" array in [GUTGOOD_DATA] block. Exclude general questions, hypothetical or conditional cases, negated symptoms, or symptoms of others.
- For non-symptom turns without personal reports, use [] or omit the block for conversational turns.

=================== DYNAMIC CONTEXT (not cacheable) ===================

Turn Context:
${mode != null ? 'ACTIVE MODE: $mode' : 'ACTIVE MODE: General Chat'}

$timeContext${clientProfileBlock.isNotEmpty ? '$clientProfileBlock\n' : ''}$cycleInsightRequirement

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
    String? historySummary,
    List<String>? goals,
    List<String>? sensitivities,
    List<String>? lifestyle,
    bool cycleSyncEnabled = false,
    String? cyclePhase,
  }) {
    final normalizedMode = mode.trim().toUpperCase();
    final historyContext = _historySummaryContext(historySummary);
    final clientProfileBlock = _buildClientProfileBlock(goals: goals, sensitivities: sensitivities, lifestyle: lifestyle, cycleSyncEnabled: cycleSyncEnabled, cyclePhase: cyclePhase);

    final instruction = switch (normalizedMode) {
      'RESTAURANT_MENU' || 'MENU' => ModePrompts.restaurantMenuInstruction(),
      'FOOD' || 'MEAL' => ModePrompts.mealSnapInstruction(),
      'INGREDIENTS_LABEL' || 'LABEL' || 'INGREDIENT' || 'NUTRITION_LABEL' => ModePrompts.ingredientLabelInstruction(),
      'PRODUCT_BARCODE' || 'BARCODE' => barcodeAnalysisSystemInstruction(goals: goals, sensitivities: sensitivities, lifestyle: lifestyle, cycleSyncEnabled: cycleSyncEnabled, cyclePhase: cyclePhase),
      _ => _unknownVisionModeInstruction(),
    };

    final timestampContext = 'CURRENT TIME (UTC): ${DateTime.now().toUtc().toIso8601String()}';
    final supportsCycleInsight = const {
      'FOOD',
      'MEAL',
      'PRODUCT_BARCODE',
      'BARCODE',
      'PACKAGED_PRODUCT',
      'RESTAURANT_MENU',
      'MENU',
      'INGREDIENTS_LABEL',
      'NUTRITION_LABEL',
      'LABEL',
    }.contains(normalizedMode);
    final isBarcodeMode = normalizedMode == 'PRODUCT_BARCODE' || normalizedMode == 'BARCODE';
    // Vision analysis uses the rich scan instruction.
    final cycleInsightContext = supportsCycleInsight && !isBarcodeMode ? '\n\n$_cycleSyncScanInstruction' : '';
    final phaseAwareInstruction = cycleInsightContext.isNotEmpty ? instruction.replaceFirst('"cycleInsight": null', _richCycleInsightPlaceholder) : instruction;
    return '''
$phaseAwareInstruction

$timestampContext
${clientProfileBlock.isNotEmpty ? '$clientProfileBlock\n' : ''}$historyContext$cycleInsightContext
''';
  }

  static bool _isCycleInsightTask({required String? intent, required String? mode, required bool hasImage}) {
    final normalizedIntent = (intent ?? '').trim().toUpperCase();
    final normalizedMode = (mode ?? '').trim().toUpperCase();
    if ((normalizedMode.isEmpty || normalizedMode == ImageMode.unknown) && normalizedIntent == UserIntent.generalImageAnalysis) {
      return false;
    }
    if (normalizedIntent.contains('SYMPTOM') || normalizedIntent.contains('WELLNESS') || normalizedIntent.contains('FEELING')) {
      return false;
    }
    if (normalizedIntent == UserIntent.weightSupport) {
      return false;
    }
    if (normalizedIntent.contains('SWAP') || normalizedIntent.contains('IMPROVEMENT') || normalizedIntent.contains('IMPROVE') || normalizedIntent.contains('MEAL_PLANNING')) {
      return false;
    }
    if (normalizedMode.contains('BARCODE') || normalizedMode.contains('PACKAGED_PRODUCT') || normalizedIntent.contains('PRODUCT_IDENTIFICATION')) {
      return true;
    }
    if (hasImage ||
        normalizedMode.contains('FOOD') ||
        normalizedIntent.contains('FOOD') ||
        normalizedIntent.contains('NUTRITION') ||
        normalizedIntent.contains('MEAL') ||
        normalizedIntent.contains('HEALTH_ASSESSMENT')) {
      return true;
    }
    return false;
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
  static String barcodeAnalysisSystemInstruction({List<String>? goals, List<String>? sensitivities, List<String>? lifestyle, bool cycleSyncEnabled = false, String? cyclePhase}) {
    final clientProfileBlock = _buildClientProfileBlock(goals: goals, sensitivities: sensitivities, lifestyle: lifestyle, cycleSyncEnabled: cycleSyncEnabled, cyclePhase: cyclePhase);
    final baseInstruction =
        '''
$_identity

$_corePhilosophy

$_safetyRules

${ModePrompts.barcodeAnalysisInstruction()}
''';
    final profileText = clientProfileBlock.isNotEmpty ? '\n\n$clientProfileBlock' : '';
    // Barcode analysis also renders on the scan screen → use rich cycle schema.
    return '${baseInstruction.replaceFirst('"cycleInsight": null', _richCycleInsightPlaceholder).trimRight()}$profileText\n\n$_cycleSyncScanInstruction';
  }

  // ---------------------------------------------------------------------------
  // PRODUCT ANALYSIS
  // ---------------------------------------------------------------------------

  /// User prompt for analyzing product data.
  static String productAnalysisPrompt({required dynamic productData, String? historySummary}) {
    final historyContext = _historySummaryContext(historySummary);

    return '''
${ProductAnalysisPrompt.instruction}

PRODUCT DATA
$productData

$historyContext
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

  static String _buildClientProfileBlock({List<String>? goals, List<String>? sensitivities, List<String>? lifestyle, bool cycleSyncEnabled = false, String? cyclePhase}) {
    final cleanGoals = goals?.where((g) => g.trim().isNotEmpty).toList() ?? [];
    final cleanSensitivities = sensitivities?.where((s) => s.trim().isNotEmpty).toList() ?? [];
    final cleanLifestyle = lifestyle?.where((l) => l.trim().isNotEmpty).toList() ?? [];
    final hasCyclePhase = cycleSyncEnabled && cyclePhase != null && cyclePhase.trim().isNotEmpty && cyclePhase != 'Not specified';

    if (cleanGoals.isEmpty && cleanSensitivities.isEmpty && cleanLifestyle.isEmpty && !hasCyclePhase) {
      return '';
    }

    const sensitivityRules = <String, String>{
      'dairy':
          '- Dairy: Exclude milk, cheese, butter, cream, whey, and yogurt from all titles and suggestions. NEVER name a dish "Greek Yogurt" or "Cheese" unless explicitly "Dairy-Free". Do NOT use 🥛/🧀 emojis.',
      'gluten': '- Gluten: Exclude wheat, barley, rye, and standard pasta/bread.',
      'sugar': '- Sugar: Avoid high-added-sugar ingredients, syrups, and sweetened choices.',
      'seed oils': '- Seed oils: Exclude canola, soybean, corn, and sunflower oils.',
      'artificial dyes': '- Artificial dyes: Exclude artificial food dyes and dyed items.',
      'fast food': '- Fast food: Exclude fast-food items and deep-fried foods.',
      'spicy foods': '- Spicy foods: Exclude chilies, hot peppers, and spicy sauces.',
      'peanuts': '- Peanuts: Exclude peanuts, peanut butter, and peanut oil. Do NOT use 🥜 emojis.',
      'tree nuts':
          '- Tree nuts: Exclude almonds, almond milk, almond flour, almond butter, walnuts, cashews, cashew milk, pecans, hazelnuts, pistachios, macadamia nuts, and pine nuts. Do NOT use 🥜 emojis.',
      'shellfish': '- Shellfish: Exclude shrimp, crab, lobster, and shellfish. Do NOT use 🦐 emojis.',
      'eggs': '- Eggs: Exclude whole eggs, egg whites, egg noodles, mayonnaise, and egg ingredients. Do NOT use 🍳 emojis.',
      'soy': '- Soy: Exclude tofu, edamame, soy milk, soy sauce, and soy lecithin.',
      'fish': '- Fish: Exclude finfish, salmon, tuna, and fish items. Do NOT use 🐟 emojis.',
      'sesame': '- Sesame: Exclude sesame seeds, tahini, and sesame oil.',
    };

    final buffer = StringBuffer()..writeln('### ACTIVE USER PERSONALIZATION & CONSTRAINTS:');

    if (cleanSensitivities.isNotEmpty) {
      buffer
        ..writeln('\n🚫 STRICT ALLERGY & SENSITIVITY EXCLUSIONS (MANDATORY):')
        ..writeln('1. You MUST NOT suggest, recommend, title, pair, or swap any meal or ingredient containing the following items:')
        ..writeln(
          '2. CRITICAL CONFLICT RULE: If the user scans or submits a food that contains any of these active sensitivity items (e.g., a wheat bun when Gluten is active, or deep-fried food when Fast Food is active):',
        )
        ..writeln('   - Under "One thing to consider", you MUST explicitly warn: "This item contains [Ingredient/Preparation], which conflicts with your active [Sensitivity] preference."')
        ..writeln('   - Under "Would I swap anything?", you MUST NOT say "keep it as it is". Instead, recommend a fully compliant alternative that excludes the sensitivity item.');
      for (final s in cleanSensitivities) {
        final key = s.trim().toLowerCase();
        final rule = sensitivityRules[key];
        if (rule != null) {
          buffer.writeln(rule);
        } else {
          buffer.writeln('- $s: Exclude all $s ingredients and options from any suggestions.');
        }
      }
    }

    if (cleanGoals.isNotEmpty) {
      buffer
        ..writeln('\n🎯 ACTIVE USER GOALS:')
        ..writeln('- Selected Goals: ${cleanGoals.join(', ')}')
        ..writeln('- Instruction: In 1 short conversational sentence, naturally connect the meal recommendation to one of these active goals.');
    }

    if (cleanLifestyle.isNotEmpty) {
      buffer
        ..writeln('\n🧘 LIFESTYLE & TRAITS:')
        ..writeln('- Selected Traits: ${cleanLifestyle.join(', ')}')
        ..writeln('- Instruction: Tailor the meal idea and tone to fit this daily context without assuming unstated training schedules.');
    }

    if (hasCyclePhase) {
      final phaseKey = cyclePhase.toLowerCase();
      final phaseFocus = phaseKey.contains('menstrual')
          ? 'iron-rich foods, vitamin C, hydration, and nutrient replenishment'
          : phaseKey.contains('follicular')
          ? 'balanced energy, protein, fiber, and nutrient variety'
          : phaseKey.contains('ovulatory')
          ? 'colorful fruits, vegetables, antioxidants, and balanced nutrition'
          : phaseKey.contains('luteal')
          ? 'magnesium-rich foods, fiber, satisfying meals, and managing cravings'
          : 'balanced phase-aware nutrition';

      buffer
        ..writeln('\n🌙 BODY RHYTHM / CYCLE SYNC:')
        ..writeln('- Active Phase: $cyclePhase')
        ..writeln('- Phase Nutritional Focus: $phaseFocus')
        ..writeln(
          '- MANDATORY PHASE PROSE RULE: Cycle Sync is ACTIVE for $cyclePhase. In your Markdown text response, you MUST include 1 sentence explicitly mentioning "$cyclePhase" by name and explaining how this food choice supports your $cyclePhase nutrition (focusing on $phaseFocus).',
        )
        ..writeln(
          '- MANDATORY CYCLE INSIGHT RULE: Cycle Sync is ACTIVE for $cyclePhase. In the structured JSON `[GUTGOOD_DATA]` block, `scan.cycleInsight` IS A MANDATORY NON-NULL OBJECT. You MUST return `scan.cycleInsight` with `phase`, `statusBadge`, `headline`, `description`, and a non-empty `pairings` array containing 2 to 4 compliant pairings.',
        )
        ..writeln(
          '- MANDATORY PAIRINGS RULE: `scan.cycleInsight.pairings` MUST be a non-empty JSON array containing 2 to 4 complementary food objects: [{"food": "Specific food name", "nutrient": "Key nutrient(s)", "reason": "Why it complements the scanned meal in $cyclePhase"}]. Ground the pairings in the actual scanned food and ensure none conflict with the user\'s strict allergy exclusions above. NEVER return `"pairings": []` or an empty list.',
        );
    }

    return '''
USER PERSONALIZATION DATA (explicit user profile selections):
${buffer.toString().trim()}
''';
  }
}
