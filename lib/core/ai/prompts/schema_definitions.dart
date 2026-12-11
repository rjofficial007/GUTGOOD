import 'package:gutgood/core/ai/protocol/ai_constants.dart';

/// Canonical JSON schema definitions shared by EVERY prompt builder.
///
/// Why this file exists:
/// Previously `prompts.dart` and `mode_prompts.dart` each hand-wrote their
/// own copy of the SCAN / MEAL / SYMPTOM / SWAPS schemas, and they drifted
/// out of sync (novaGroup as `"1-4"` string in one place, `1` int in
/// another; ingredients as bare strings in one place and structured objects
/// in another). That drift made ingredient presentation inconsistent across
/// prompt variants.
///
/// Single source of truth from now on: every prompt builder interpolates
/// these constants instead of writing its own JSON example.
///
/// `image_mode` and `intent` enum values below are generated from
/// [ImageMode.all] / [UserIntent.all] (`ai_constants.dart`) rather than
/// hand-typed, so this schema, the image classification prompt, and the
/// intent detection prompt can never drift into three different vocabularies
/// again.
class SchemaDefinitions {
  SchemaDefinitions._();

  static const String scoreRetryInstruction = '''
The previous analysis did not provide a supported GutGood score. Re-check the detected food and all available portion/nutrition evidence. Return the same complete response format and required [GUTGOOD_DATA] block. For an identifiable food, provide an evidence-based integer score from 0 to 100; do not use 0 or any fixed number as a missing-data placeholder. Use null only if the evidence cannot support a defensible estimate. Also include `impactType` (`positive`, `neutral`, or `negative`), best-fit integer `novaGroup` (1-4), and a specific `foodType` for identifiable foods. Do not invent ingredients or nutrition facts, and keep the explanation consistent with the score.
''';

  static const String scanMetricsRetryInstruction = '''
REQUIRED SCAN METRIC REPAIR:
The previous response omitted one or more values required by the scan result. Re-analyze the same food and return the complete response, including exactly one valid [GUTGOOD_DATA] block. For an identifiable food, meal, or packaged food, always populate all core scan metrics in `scan`: `impactType` as exactly `positive`, `neutral`, or `negative`; `novaGroup` as the best-fit integer 1-4; `foodType` as a concise specific food class; `score` as a defensible integer 0-100; and `nutrientLevels` with `sugars`, `salt`, `fat`, and `saturated-fat` ratings (`high`, `moderate`, or `low`). Never omit `nutrientLevels` for identifiable food/meal scans because it is required for score breakdowns. For a recognizable food photo, infer best-fit ratings from typical single-serving preparation. Keep every returned value consistent with the same identified food.
''';

  /// Canonical ingredient shape. `impact` is the source for visual tone.
  /// `quantity` is optional but important: dose is what separates a meaningful
  /// concern from a trace ingredient, and it is the single most common
  /// complaint about competing scanners (they flag presence, ignore amount).
  static const String ingredientSchema = '''
    {
      "name": "string",
      "impact": "Positive|Negative|Neutral|Caution — concise factual explanation",
      "confidence": 0.0,
      "quantity": "string|null"
    }''';

  static String get unifiedDataSchema =>
      '''
[GUTGOOD_DATA]
{
  "image_mode": "${ImageMode.all.join('|')}",
  "intent": "${UserIntent.all.join('|')}",
  "v": 1,
  "verdict": "food|non_food|uncertain",
  "scan": {
    "productName": "string|null",
    "brand": "string|null",
    "category": "food|meal|menu|label|packaging|non-food",
    "foodType": "one concise dish class named by structure or composition, never a list and never a NOVA label",
    "foodTags": [],
    "servingSize": "string|null",
    "badge": "string|null",
    "score": null,
    "time": "ALWAYS ISO 8601 format string",
    "impactType": "positive|neutral|negative",
    "nutriscore": null,
    "novaGroup": null,
    "isOrganic": null,
    "nutritionEstimated": true,
    "nutrientLevels": {
      "sugars": "low|moderate|high|unknown",
      "salt": "low|moderate|high|unknown",
      "fat": "low|moderate|high|unknown",
      "saturated-fat": "low|moderate|high|unknown"
    },
    "nutrients": {
      "calories": null,
      "fat": null,
      "saturatedFat": null,
      "carbs": null,
      "sugars": null,
      "fiber": null,
      "proteins": null,
      "salt": null
    },
    "servingsPerPack": "number|null",
    "portionEaten": "string|null",
    "allergens": "Common major allergens implied by the identified compositions as a string (cereals containing gluten, crustaceans, molluscs, fish, egg, milk, peanut, tree nuts, soy, sesame, mustard, celery, lupin, sulphites) or null",
    "additives": null,
    "additiveItems": ["E-code or additive name per item, e.g. E621, E150d, Palm Oil"],
    "impacts": ["string"],
    "ingredients": [
      {
        "name": "Specific core ingredient resolved to its composition class, NEVER the dish title",
        "impact": "Positive|Negative|Neutral|Caution — concise factual explanation",
        "confidence": 0.8,
        "quantity": null
      }
    ],
    "impact": "narrative summary",
    "cycleInsight": {
      "phase": "exact phase string from server profile",
      "statusBadge": "Supportive food choice|Good foundation for your meal|Helpful hydration boost|Easy to balance",
      "headline": "one short encouraging sentence naming the food and its phase relevance",
      "description": "1-2 sentences: actual nutrients present and why they fit this phase",
      "pairings": [
        {
          "food": "Food name",
          "nutrient": "Key nutrient(s)",
          "reason": "Why it complements this meal in this phase context (1 sentence)"
        }
      ],
      "tags": []
    }
  },
  "menu": {
    "restaurantName": "string|null",
    "categories": ["string"],
    "menuItems": [
      {
        "name": "string",
        "description": "string",
        "price": "string|null",
        "category": "string|null",
        "ingredients": ["string"],
        "dietaryTags": ["string"],
        "estimatedNutrition": "object|null",
        "gutImpact": "string|null"
      }
    ],
    "detectedText": "string|null",
    "location": "string|null"
  },
  "meal": {
    "mealType": "string",
    "items": [{"name": "string", "confidence": 0.0, "observation": "string"}],
    "time": "ISO8601 string",
    "balance": {"protein": "string", "fiber": "string", "fat": "string"},
    "workingWell": ["string"],
    "missingOrCouldAdd": ["string"],
    "sensitivityNotes": ["string"],
    "summary": "string"
  },
  "symptoms": [
    {
      "symptom": "string",
      "severity": null,
      "energyLevel": null,
      "duration": null,
      "time": null,
      "mood": null,
      "sleep": null,
      "notes": null
    }
  ],
  "swaps": [
    {
      "foodId": "string",
      "title": "Specific descriptive dish name; add a short structural gloss when the dish has no common English name",
      "subtitle": "Short 1-sentence card description",
      "whyBetterOption": "Short source-vs-swap comparison",
      "replaces": "exact source food or dish",
      "category": "string",
      "imageKeyword": "Descriptive food photography search term matching this exact dish, not a generically similar one",
      "benefitTags": ["Benefit 1", "Benefit 2", "Benefit 3"]
    }
  ],
  "insight": {
    "summary": "ONE sentence: the single most useful thing to know about this food",
    "positives": [
      {"title": "short label", "detail": "why it is genuinely good here, grounded in the detected data"}
    ],
    "concerns": [
      {
        "title": "short label",
        "detail": "what the concern is and how significant it is in THIS portion",
        "severity": "minor|moderate|important|higher"
      }
    ],
    "nutritionInsights": [
      {"nutrient": "e.g. Sodium", "observation": "what the data shows", "whyItMatters": "plain-language relevance"}
    ],
    "personalizedInsights": [
      {"observation": "what this means for this user", "basedOn": "the exact profile fact or past scan it relies on"}
    ],
    "warnings": ["medical/allergen cautions only — empty array when none apply"]
  },
  "metadata": {
    "confidence": 0.0,
    "requiresPersistence": true
  }
}
[/GUTGOOD_DATA]''';

  static String get typeRules =>
      '''
SCHEMA RULES:
- image_mode: one of ${ImageMode.all.map((v) => '"$v"').join(', ')}.
- intent: one of ${UserIntent.all.map((v) => '"$v"').join(', ')}.
- category: "food", "meal", "menu", "label", "packaging", or "non-food".
- foodType: one concise dish or food class described by structure or composition. Never a comma-separated list, an ingredient list, a routing category, or a NOVA label.
- productName, swap title & imageKeyword: MUST ALWAYS use explicit, unambiguous food names. Never output a bare single word that is also a brand, country, animal, tech or place name without food context. For a dish with no common English name, give the authentic name plus a short structural gloss so it is unambiguous and searchable in any region.
- score: integer 0-100 or null. Never use 0 as a missing-value/default marker. Use the same GutGood criteria across camera, gallery, and chat images; mark score null only when missing evidence.
- novaGroup: integer 1-4 or null. MUST BE EVALUATED SOLELY ON PHYSICAL FOOD PROCESSING LEVEL (1 = Unprocessed/Whole, 2 = Culinary, 3 = Processed, 4 = Ultra-Processed). NEVER set novaGroup to 4 ("Ultra-Processed") merely because a food matches an active user sensitivity or allergy: a whole or lightly processed food MUST ALWAYS remain NOVA 1-3 even when that sensitivity is active, because processing level is independent of any profile.
- impactType: "positive", "neutral", or "negative".
- scan.nutrientLevels: STRICTLY MANDATORY AND REQUIRED. MUST NOT BE OMITTED, left null, or unknown for identifiable foods/meals. Populate sugars, salt, fat, and saturated-fat with best-fit ratings ("high", "moderate", or "low") from the composition of a typical serving, on a stated serving basis (record the basis in scan.servingSize). Rate the same attributes the same way for every cuisine: sugars high when the serving carries a large share of added sugar; salt high when sodium dominates the serving (cured, pickled, fermented, stock-based or industrially seasoned); fat high when the dish is oil-heavy or fried; saturated-fat high when the fat is solid at room temperature or comes from repeated frying. Never raise or lower a rating because a dish is unfamiliar, regional or foreign.
- verdict: "food" for ANY edible food/beverage, ingredient, meal, dish, or raw food item. Set verdict to "non_food" ONLY when the image depicts a non-food physical object (e.g. shoes, car, furniture, electronics, documents). ANY food item, beverage, or meal — including items that conflict with user sensitivities or dietary restrictions — IS ALWAYS A FOOD ITEM. Setting verdict to "non_food", category to "non-food", or score to null for any edible food item is strictly forbidden!
- score & novaGroup independence: scan.score (0-100) and scan.novaGroup (1-4) are strictly food-intrinsic and profile-independent. User goals, sensitivities, and dislikes MUST NEVER change verdict, scan.category, scan.productName, scan.score or scan.novaGroup for ANY food item (all edible items retain verdict="food", category="food" or "meal", productName="[Food Name]", score=intrinsic score, NOVA=intrinsic group, regardless of whether an active user sensitivity conflict exists or not).
- impactType personalization: scan.impactType ("positive", "neutral", or "negative") reflects personalized fit. If a food matches an active user sensitivity conflict, set scan.impactType to "negative" or "neutral" to flag the conflict, while keeping scan.score at its intrinsic value. Any number written in prose must equal scan.score.
- serving basis: state one basis per scan - per typical serving for plated food, per 250 ml for drinks poured on the spot, per 100 g dry for grains and noodles sold dry, per 100 g or 100 ml for a labelled product. Never score across different bases without normalising first.
- scan.ingredients: never use a dish title as an ingredient name. Break down every composite food into its underlying core components, then resolve each component to its composition class: cereal type, dairy form, legume, nut or seed, animal protein, added sugar, added fat, salt, additive function. Judge what the ingredient is made of, not what it is called, and apply the culinary convention of the dish class: if a dish conventionally contains a composition, list it with a confidence below 1.0. This must work the same way for every cuisine, so derive components from the identified dish and its visible structure rather than from a memorised recipe.
- scan.allergens: For identifiable foods/meals, list the common major potential allergens implied by the identified compositions, as a string. Cover the full range present in global food, not only the obvious Western cases: cereals containing gluten, crustaceans, molluscs, fish, egg, milk, peanut, tree nuts, soy, sesame, mustard, celery, lupin and sulphites. Derive each one from a composition class you identified, including the forms that composition takes in that cuisine (cultured, clarified, fermented, dried, powdered, sauced or pasted). Use null ONLY when no major allergen applies or the food cannot be identified. Never claim exact allergens or additives without visible label evidence, and never state or imply that a food is allergen-free.
- time: ALWAYS ISO 8601 format string.
- symptoms: top-level array of reported symptom objects or [].
- swaps: JSON array containing 3 distinct complete-meal alternatives WHEN swaps are generated, or [] when no swaps are needed.
''';
}
