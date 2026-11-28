/// Persistence confidence thresholds for AI-derived data.
///
/// GutGood auto-saves AI-extracted data into permanent history. For ordinary
/// meal/symptom extraction, low confidence is kept chat-only; scans are kept
/// in scan history, while consumed-food insights require explicit confirmation.
class AiConfidenceThresholds {
  AiConfidenceThresholds._();

  /// Minimum `metadata.confidence` (0.0-1.0) required before non-scan
  /// meal/symptom data extracted by the AI is auto-persisted as confirmed
  /// history. Concrete scan records bypass this gate only for scan-history
  /// persistence; they do not become meals without user confirmation.
  static const double minPersistenceConfidence = 0.6;
}

class ImageMode {
  ImageMode._();

  static const String food = 'FOOD';
  static const String restaurantMenu = 'RESTAURANT_MENU';
  static const String productBarcode = 'PRODUCT_BARCODE';
  static const String ingredientsLabel = 'INGREDIENTS_LABEL';
  static const String nutritionLabel = 'NUTRITION_LABEL';
  static const String packagedProduct = 'PACKAGED_PRODUCT';
  static const String foodRecipe = 'FOOD_RECIPE';
  static const String other = 'OTHER';
  static const String unknown = 'UNKNOWN';

  static const List<String> all = [
    food,
    restaurantMenu,
    productBarcode,
    ingredientsLabel,
    nutritionLabel,
    packagedProduct,
    foodRecipe,
    other,
    unknown,
  ];
}

class UserIntent {
  UserIntent._();

  static const String mealRecognition = 'MEAL_RECOGNITION';
  static const String mealRating = 'MEAL_RATING';
  static const String healthAssessment = 'HEALTH_ASSESSMENT';
  static const String improvementRequest = 'IMPROVEMENT_REQUEST';
  static const String swapRequest = 'SWAP_REQUEST';
  static const String completeAnalysis = 'COMPLETE_ANALYSIS';
  static const String ingredientAnalysis = 'INGREDIENT_ANALYSIS';
  static const String nutritionAnalysis = 'NUTRITION_ANALYSIS';
  static const String productIdentification = 'PRODUCT_IDENTIFICATION';
  static const String menuRecommendation = 'MENU_RECOMMENDATION';
  static const String nutritionComparison = 'NUTRITION_COMPARISON';
  static const String generalFoodQuestion = 'GENERAL_FOOD_QUESTION';
  static const String generalWellness = 'GENERAL_WELLNESS';
  static const String weightSupport = 'WEIGHT_SUPPORT';
  static const String generalImageAnalysis = 'GENERAL_IMAGE_ANALYSIS';
  static const String symptomAnalysis = 'SYMPTOM_ANALYSIS';
  static const String mealPlanning = 'MEAL_PLANNING';
  static const String generalChat = 'GENERAL_CHAT';

  /// Canonical list of every intent value GutGood's prompts/classifiers can
  /// produce. This is the single source of truth: `schema_definitions.dart`'s
  /// [GUTGOOD_DATA].intent enum, `intent_detection_prompt.dart`'s category
  /// list, and any code that switches on an intent string should all trace
  /// back to these constants instead of hand-writing their own copy (three
  /// independently drifting vocabularies previously existed here).
  static const List<String> all = [
    mealRecognition,
    mealRating,
    healthAssessment,
    improvementRequest,
    swapRequest,
    completeAnalysis,
    ingredientAnalysis,
    nutritionAnalysis,
    productIdentification,
    menuRecommendation,
    nutritionComparison,
    generalFoodQuestion,
    generalWellness,
    weightSupport,
    generalImageAnalysis,
    symptomAnalysis,
    mealPlanning,
    generalChat,
  ];

  /// Whether an intent's response is expected to include a GutGood food score.
  /// Informational, wellness, swap, and comparison turns stay score-free unless
  /// the user explicitly asks for a rating.
  static bool requiresGutGoodScore(String? intent) => const {
    UserIntent.mealRecognition,
    UserIntent.mealRating,
    UserIntent.completeAnalysis,
  }.contains(intent?.trim().toUpperCase());
}

/// Compatibility wrapper for callers that use the original top-level API.
bool intentRequiresGutGoodScore(String? intent) =>
    UserIntent.requiresGutGoodScore(intent);

/// Schema/envelope versioning (§17). Every versioned persisted record stamps
/// [schemaVersion] as `v` (tolerant readers ignore unknown fields; future
/// writers bump this when a shape changes). The [GUTGOOD_DATA] envelope may
/// also carry `v`; [AiResponseValidator] rejects envelopes newer than this.
class AiVersions {
  AiVersions._();

  static const int schemaVersion = 1;

  /// J-4 §17: chat builder (`Prompts.chatSystemInstruction`) version, stamped
  /// on ChatMessage + the scan/meal/symptom records extracted from chat turns.
  static const int chatPromptVersion = 21;

  /// Independent version for the Better Food Swaps request/cache contract.
  static const int swapPromptVersion = 14;

  /// Cached benefits, ingredients, serving nutrition, and GutGood tips for swap details.
  static const int swapDetailPromptVersion = 15;

  /// J-4 §17: food-photo one-shot analysis prompt version, stamped on its
  /// ScanResults. Barcode analysis uses [barcodePromptVersion] independently.
  static const int visionPromptVersion = 18;

  /// Barcode product analysis has its own version so prompt and scoring
  /// contract changes invalidate old barcode insight cache entries without
  /// changing food-photo prompt versions.
  static const int barcodePromptVersion = 13;

  /// Optional, user-requested synthesis of multiple rule-detected Insight
  /// patterns. This prompt cannot change scores, counts, or detected patterns.
  static const int insightInterpretationPromptVersion = 4;

  /// Cached AI explanation for an individual rule-detected pattern detail.
  static const int patternDetailExplanationPromptVersion = 7;

  /// Version key retained for the restored legacy insights prompt builder.
  static const int insightPromptVersion = insightInterpretationPromptVersion;

  // NOTE: the classifier (`imageClassificationInstruction`,
  // `intentDetectionInstruction`) and summarizer builders are intentionally
  // unversioned — routing-only / rolling summary, no versioned artifact.
}

/// §F envelope verdict: what the analyzed content fundamentally IS.
/// `non_food` (and explicit `uncertain`) blocks record persistence — the turn
/// stays chat-only. Absent verdict = legacy prompt output, allowed through.
class Verdict {
  Verdict._();

  static const String food = 'food';
  static const String nonFood = 'non_food';
  static const String uncertain = 'uncertain';

  static const List<String> all = [food, nonFood, uncertain];
}

/// Provenance of a journal log's [occurredAt] event time (P1-2).
/// Separate from [RecordProvenance]: this says where the TIME came from.
class OccurrenceProvenance {
  OccurrenceProvenance._();

  /// The user stated or picked the time.
  static const String user = 'user';

  /// The AI estimated the time from context ("last night", "at lunch").
  static const String aiEstimated = 'ai_estimated';
}

/// Provenance of a symptom record itself (P2-4): how it was detected.
/// `keyword_fallback` records are excluded from pattern corroboration until a
/// confirmation flow exists; they still render in chat/history.
class RecordProvenance {
  RecordProvenance._();

  /// Explicitly entered by the user outside automatic Chat extraction.
  static const String user = 'user';

  /// Extracted from a structured AI data block.
  static const String aiExtracted = 'ai_extracted';

  /// Direct first-person symptom report matched from the latest user chat
  /// message by the narrow explicit-report detector.
  static const String explicitChatReport = 'explicit_chat_report';

  /// Legacy records guessed by broad keyword matching over user text.
  static const String keywordFallback = 'keyword_fallback';
}
