import 'package:gutgood/core/ai/protocol/ai_constants.dart';

/// Canonical JSON schema definitions shared by EVERY prompt builder.
///
/// Why this file exists:
/// Previously `prompts.dart` and `mode_prompts.dart` each hand-wrote their
/// own copy of the SCAN / MEAL / SYMPTOM / SWAPS schemas, and they drifted
/// out of sync (novaGroup as `"1-4"` string in one place, `1` int in
/// another; ingredients as bare strings in one place, `{name, impact,
/// colorName, confidence}` in another). That drift is what made
/// `_ITag`/`getIngredientImpactLabel` in the UI silently fall back to
/// "uncolored" ingredient chips for scans that came from a prompt variant
/// that never asked for `colorName`.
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

  /// Canonical ingredient shape. `colorName` MUST always be present so the
  /// UI can key off it consistently regardless of which mode produced it.
  /// `quantity` is optional but important: dose is what separates a meaningful
  /// concern from a trace ingredient, and it is the single most common
  /// complaint about competing scanners (they flag presence, ignore amount).
  static const String ingredientSchema = '''
    {
      "name": "string",
      "impact": "string",
      "colorName": "red|orange|low",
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
    "servingSize": "string|null",
    "badge": "string|null",
    "score": 0,
    "time": "ISO8601 string",
    "impactType": "positive|neutral|negative",
    "nutriscore": "A|B|C|D|E|null",
    "novaGroup": 1,
    "isOrganic": false,
    "nutritionEstimated": false,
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
    "servingSize": "string|null",
    "servingsPerPack": "number|null",
    "portionEaten": "string|null",
    "allergens": "summary string",
    "additives": "summary string",
    "additiveItems": ["E-code or additive name per item, e.g. E621, E150d, Palm Oil"],
    "impacts": ["string"],
    "ingredients": [
$ingredientSchema
    ],
    "impact": "narrative summary",
    "cycleInsight": {
      "phase": "string",
      "description": "string",
      "tags": [
        {
          "text": "string",
          "icon": "zap|leaf|sparkle|activity",
          "color": "string"
        }
      ]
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
      "severity": 1,
      "energyLevel": 1,
      "time": "ISO8601 string",
      "mood": "string",
      "notes": "string"
    }
  ],
  "swaps": [
    {
      "foodId": "string",
      "name": "string",
      "title": "string",
      "reason": "string",
      "subtitle": "string",
      "tag": "BETTER CHOICE",
      "badge": "string",
      "imageKeyword": "string",
      "imageUrl": null,
      "barcode": null,
      "nutriscore": null,
      "isBlackBadge": false,
      "replaces": "exact source food or dish",
      "impactLevel": "low|moderate|high|unknown",
      "category": "string",
      "benefitTags": ["Benefit 1", "Benefit 2", "Benefit 3"],
      "structuredBenefits": [
        {"title": "Benefit 1", "description": "Specific practical detail", "icon": "leaf"},
        {"title": "Benefit 2", "description": "Specific practical detail", "icon": "dumbbell"},
        {"title": "Benefit 3", "description": "Specific practical detail", "icon": "flame"}
      ],
      "whyBetterOption": "source-specific, evidence-grounded comparison",
      "nutrition": {
        "calories": 420,
        "protein": "18 g",
        "totalFat": "12 g",
        "carbohydrates": "58 g",
        "fiber": "6 g",
        "sugars": "4 g",
        "saturatedFat": "3 g",
        "sodium": "640 mg",
        "servingSize": "1 bowl (350 g)",
        "basis": "Estimated typical single serving"
      }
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
SCHEMA TYPE RULES (apply to [GUTGOOD_DATA] JSON block)
- image_mode: one of ${ImageMode.all.map((v) => '"$v"').join(', ')}.
- intent: one of ${UserIntent.all.map((v) => '"$v"').join(', ')}.
- v: envelope version, always the integer 1 for now.
- verdict: "food" when the analyzed content is food/drink/supplement, "non_food" when it is definitively something else (cosmetics, medicine packaging, random objects), "uncertain" when you cannot tell. non_food/uncertain turns are shown in chat but never saved to history — answer honestly.
- category: "food", "meal", "menu", "label", "packaging", or "non-food".
- novaGroup: integer 1-4, or JSON null.
- score: integer 0-100. Never null. For meals or unidentified products, you MUST ESTIMATE a score based on metabolic balance, processing levels, and ingredients.
- nutriscore: "A","B","C","D","E", or JSON null.
- time: ALWAYS ISO 8601 format string.
- symptoms: ALWAYS an array of OBJECTS (not strings). Each object MUST have at minimum a "symptom" field.
- swaps[].imageKeyword: provide a real food name/search phrase matching swaps[].title; never output the placeholder word "string".
- SWAP ARRAY COUNT: For MEAL_SWAPS or any direct request for swaps, `swaps` MUST be a JSON array containing exactly 4 distinct, complete swap objects. Never return `null`, `[]`, fewer than 4, null entries, or empty objects. For other intents, if you recommend or mention swaps, return exactly 4; if no swaps are appropriate, omit the `swaps` key entirely. Never emit `"swaps": null` or `"swaps": []`.
- SWAP OBJECT COMPLETENESS: Every swap must include non-empty `foodId`, `name`, `title`, `replaces`, `reason`, `subtitle`, `category`, `tag`, `imageKeyword`, `impactLevel`, `whyBetterOption`, and all nutrition fields. `name` and `title` must match; `reason` and `subtitle` must match. `benefitTags` and `structuredBenefits` must each contain exactly 3 non-empty, matching benefits. No required text value may be blank or the placeholder `"string"`.
- SWAP NUTRITION: Fill every nutrition value using a conservative typical single-serving estimate for an identifiable dish; set `basis` to an explicit phrase such as `Estimated typical serving, approximately 300 g`. Do not use null nutrition values. Keep estimates rounded and clearly labeled as estimates; do not present them as measured or product-specific facts.
- SWAP VERIFIED METADATA: `imageUrl`, `barcode`, and `nutriscore` may be JSON null only when no trusted value is supplied. Never invent these identifiers or URLs. Use a useful `imageKeyword` so the app can resolve an image.
- swaps[] must be a true substitution for the whole source item. For a complete meal, recommend another complete meal with the same role, format, and recognizable dish family; do not substitute a side, topping, ingredient, or add-on. Example: seafood paella may be replaced by another complete paella or comparable rice-based main, but not a standalone vegetable stir-fry, a side salad, plain rice, or vegetables on their own. For packaged foods, keep the same product type. A missing nutrient may guide the ingredients inside a complete replacement; it must not change the replacement into a side or different meal.
- Generate and evaluate at least 8 candidates internally, then return the best 4 distinct, complete alternatives. Keep all 4 within the source's meal role and recognizable dish family by varying complete recipes, preparation, or bases. Do not count ingredient-only changes, sides, toppings, or add-ons as separate swaps. If the source is a packaged food, keep the same product type and use generic alternatives unless verified product data is supplied. The single swap object shown in this schema is only a field example, not a one-swap limit. Keep the prose recommendation consistent with an item in the `swaps` array.
- swaps[].category must name the alternative's actual dish or food type (for example, "Paella" or "Rice Dishes"), not a generic value such as "meal".
- For fields without a more specific rule, use JSON null (or [] for arrays) when the value is genuinely unavailable. Swap objects follow the stricter rules above: required text and nutrition values must be populated; only unverified imageUrl, barcode, and nutriscore may be null, and swap benefit arrays must not be empty.
- To prevent response truncation, limit ingredients to top 10 items.
- scan.additiveItems: array of short labels, ONE per additive found (prefer E-codes/INS numbers like "E621" when known, else plain names like "Palm Oil"). Use [] when none are detected. This powers per-additive detail screens, so never merge items into one string.
- metadata.confidence: REQUIRED float 0.0-1.0 representing how confident you are in the scan/meal/symptom data you extracted (not the conversational text). Use LOW confidence (below 0.6) when the image is blurry/ambiguous, the product could not be identified, or you are guessing at nutrition/ingredients without real evidence. The app will NOT silently save low-confidence data as confirmed history, so err on the side of an honest, lower number rather than inflating it.
- scan.servingSize: the label's serving (e.g. "40 g"). scan.servingsPerPack: number of servings in the pack when shown. scan.portionEaten: how much the user actually appears to be eating, when the photo makes it clear (e.g. "1 of 4 cookies"). Use JSON null when unknown — NEVER invent a portion.
- ingredients[].quantity: amount when the label or image shows it (e.g. "12 g added sugar per serving", "trace"). Use JSON null when unknown. Judge significance against the amount, not mere presence.
- insight.positives: at most 3, and only factors that are genuinely notable for THIS product. An empty array is acceptable; filler is not.
- insight.concerns: at most 3, ordered most-significant first, each with a severity of exactly "minor", "moderate", "important" or "higher". "minor" is for things not worth changing behaviour over; reserve "important"/"higher" for factors that would matter to most people at this portion size. Do not pad the list.
- insight.nutritionInsights: only nutrients where the value is actually notable (high, low, or unusual for the category). No generic restatements of the nutrition panel.
- insight.personalizedInsights: ONLY when the user profile or scan history supplied in context genuinely supports it, and "basedOn" must quote that supporting fact. If there is no supporting data, return an empty array — never infer goals, preferences, history, or values that were not provided.
- insight.warnings: allergy, medical or safety cautions only. Empty array when none apply.
- insight.scoreFactors and insight.scoreExplanation are computed by GutGood's scoring engine after your response. Do NOT emit them and do NOT state a numeric GutGood score.
- scan.nutrients: numeric values per serving in GRAMS (calories in kcal, fat/carbs/sugars/fiber/proteins/salt in grams g). NOTE: "salt" MUST be in grams (g) e.g. 0.6 or 1.5 (NEVER milligrams mg like 600).
- scan.isOrganic: boolean or JSON null. Set to true when the product or meal carries an organic certification label (USDA Organic, EU Bio, AB) or is explicitly organic.
- scan.nutritionEstimated: REQUIRED boolean. Set this to `true` whenever the "nutrients"/"nutrientLevels"/"novaGroup" fields are a visually-grounded APPROXIMATION rather than a label-sourced/barcode-sourced fact (this is the normal case for any home-cooked or unpackaged meal identified from a photo — see the estimation exception above). Set it to `false` only when those values came from an actual product label, barcode lookup, or menu nutrition data. The app uses this flag to visually label estimated macros as "Estimated" instead of presenting them with the same authority as a scanned fact.
''';
}
