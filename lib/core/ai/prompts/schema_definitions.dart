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
    "badge": "string|null",
    "score": 0,
    "impactType": "positive|neutral|negative",
    "nutriscore": "A|B|C|D|E|null",
    "novaGroup": 1,
    "isOrganic": null,
    "nutritionEstimated": false,
    "nutritionBasis": "per_serving|per_100g|per_100ml|pictured_portion|null",
    "confidenceByField": {"identification": 0.0, "components": 0.0, "portion": null, "nutrition": null},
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
    "allergens": "summary string|null",
    "additives": "summary string|null",
    "additiveItems": ["E-code or additive name per item, e.g. E621, E150d, Palm Oil"],
    "impacts": [{"title": "string", "level": "string", "color": "green|gold|red"}],
    "ingredients": [
$ingredientSchema
    ],
    "impact": "narrative summary",
    "cycleInsight": {
      "phase": "string|null",
      "description": "string|null",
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
        "gutImpact": "string|null"
      }
    ],
    "detectedText": "string|null",
    "location": "string|null"
  },
  "meal": {
    "mealType": "string|null",
    "items": [{"name": "string", "confidence": 0.0, "observation": "string"}],
    "foodTags": ["dairy"],
    "time": "ISO8601 string (only when explicitly stated by the user; otherwise omit)",
    "balance": {"protein": "string", "fiber": "string", "fat": "string"},
    "workingWell": ["string"],
    "missingOrCouldAdd": ["string"],
    "sensitivityNotes": ["string"],
    "summary": "string"
  },
  "symptoms": [
    {
      "symptom": "string",
      "time": "ISO8601 string (only when explicitly stated by the user; otherwise omit)",
      "mood": "string (only when explicitly stated by the user)",
      "sleep": "string (only when explicitly stated by the user)",
      "notes": "string (user-reported details only)"
    }
  ],
  "swaps": [
    {
      "name": "specific alternative food or product",
      "replaces": "exact source dish or product replaced",
      "reason": "short explanation for the card",
      "category": "food category",
      "tag": "short supported benefit or ALTERNATIVE",
      "imageKeyword": "food search phrase",
      "imageUrl": null,
      "barcode": null,
      "nutriscore": null,
      "benefitTags": ["short supported benefit"],
      "structuredBenefits": [{"title": "short label", "description": "supported explanation", "icon": "leaf|dumbbell|arrow_down|flame"}],
      "whyBetterOption": "specific comparison with the original food, including relevant tradeoffs",
      "nutrition": {"calories": null, "protein": null, "totalFat": null, "carbohydrates": null, "fiber": null, "sugars": null, "saturatedFat": null, "sodium": null, "servingSize": null, "basis": null}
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
[/GUTGOOD_DATA]'''.replaceAll(RegExp(r'^[ \t]+', multiLine: true), '');

  static String get typeRules =>
      '''
SCHEMA TYPE RULES (apply to [GUTGOOD_DATA] JSON block)
- image_mode: one of ${ImageMode.all.map((v) => '"$v"').join(', ')}.
- intent: one of ${UserIntent.all.map((v) => '"$v"').join(', ')}.
- v: envelope version, always the integer 1 for now.
- verdict: "food" when the analyzed content is food/drink/supplement, "non_food" when it is definitively something else (cosmetics, medicine packaging, random objects), "uncertain" when you cannot tell. non_food/uncertain turns are shown in chat but never saved to history — answer honestly.
- category: "food", "meal", "menu", "label", "packaging", or "non-food".
- scan.productName: for an identifiable food photo, provide a concise, specific dish name consistent with meal.items; do not return a generic label such as "Meal Scan" or null.
- novaGroup: integer 1-4, or JSON null.
- scan.score: for food-photo analyses, a model-estimated integer from 0-100 based on available evidence; never use a fixed default or placeholder. The app preserves this score consistently in chat and scan results. Barcode/product scans may use the deterministic engine with validated product data. In COMPLETE_ANALYSIS and MEAL_RATING, show the prose rating as scan.score divided by 10 to one decimal place (for example, scan.score 82 is 8.2/10).
- nutriscore: "A","B","C","D","E", or JSON null.
- meal.time and symptoms[].time: omit unless the user explicitly stated when the event happened; when included, use ISO 8601. Never estimate event time from message or scan time.
- meal.mealType: use breakfast/lunch/dinner/snack only when the user explicitly states the occasion. For an image-only scan or when the occasion is not stated, return JSON null; never use the dish name or infer an occasion from time of day.
- symptoms: ALWAYS an array of OBJECTS (not strings). Each object MUST have at minimum a "symptom" field.
- swaps: for unsolicited FOOD + COMPLETE_ANALYSIS, return [] unless the user asked for alternatives. For explicit swap requests, provide up to four relevant, complete-dish alternatives from the same food family, returning fewer rather than adding filler. For mixed platters, an alternative may replace a clearly identified component. Set replaces=scan.productName. Never replace a dish with a side, topping, ingredient, or unrelated meal category. Use null for unknown nutrition and product facts.
- Multi-item scans: replaces may name an identified food (cake/mousse). Never assume ingredients. Mocktail→mocktail/spritzer. Unknown recipes cannot support sugar-reduction claims.
- swaps[].reason/whyBetterOption: describe a specific, visible or source-supported difference from the original. A flavor or preparation difference is enough when nutrition data is unavailable; do not force a claim that the alternative is nutritionally better. Make no directional nutrient comparison unless reliable source and alternative values use the same basis. Avoid vague benefits and unsupported nutrient, health, calorie, weight-loss, symptom or disease claims.
- swaps[].benefitTags/structuredBenefits: Return 1-3 distinct structuredBenefits when supported, each with title, description, and icon (leaf, dumbbell, arrow_down, or flame). These cards describe useful features of this specific alternative: preparation, texture, flavor, or an ingredient characteristic. They do not require a nutrient comparison. Use a short title and a specific one-sentence description; do not repeat numeric macros, serving sizes, or the whyBetterOption sentence. benefitTags MUST equal the structuredBenefits titles exactly, in the same order. Use [] for both when no structured benefits are supported. Use higher/lower/fewer nutrient claims only with verified source and alternative data on the same basis. Never infer fewer additives from missing ingredients or claim easier digestion, symptom relief, or sustained energy from a food name. If swap nutrition is null or not comparable on the same basis, do not infer nutrient differences from ingredient names or preparation alone.
- swaps[].imageKeyword: match the name. imageUrl/barcode/nutriscore require supplied product facts; otherwise null.
- swaps[].nutrition: supplied label/catalog values with basis only. Include calories, protein, totalFat, carbohydrates, fiber, sugars, saturatedFat, sodium, servingSize, and basis; calories are a numeric kcal value, gram values include g, sodium includes mg. Unknown values/basis are null. Never estimate or compare bases.
- Generic swap benefits must not claim lower sugar/calories, more fiber, probiotics, or health effects without source nutrition/ingredients. State that recipe and nutrition vary instead.
- Photo-only: allergens/additives, pack details and portion are null unless legible. Never output "string" placeholders. Leave cycle fields null/empty unless profile supplies a cycle phase; never infer it from food or image.
- For food-photo or barcode scans, meal may describe a candidate food event and its supported foodTags; a scan is not proof it was eaten, and the app asks the user before counting it. For text-only turns, populate meal only when the user reports eating it. A swap request or meal plan alone is not a meal log.
- symptoms[].severity: omit unless the user explicitly supplied a 1-10 severity. Never assign a default rating.
- symptoms[].mood, symptoms[].sleep and symptoms[].notes: include only details the user explicitly reported; otherwise omit them.
- Any value you cannot determine uses JSON null (or [] for arrays).
- Include all ingredients available from the source data; do not omit ingredients to shorten the response.
- scan.additiveItems: array of short labels, ONE per additive found (prefer E-codes/INS numbers like "E621" when known, else plain names like "Palm Oil"). Use [] when none are detected. This powers per-additive detail screens, so never merge items into one string.
- metadata.confidence: REQUIRED float 0.0-1.0 representing how confident you are in the scan/meal/symptom data you extracted (not the conversational text). Use LOW confidence (below 0.6) when the image is blurry/ambiguous, the product could not be identified, or you are guessing at nutrition/ingredients without real evidence. The app will not silently count low-confidence scan candidates as eaten, so err on the side of an honest, lower number rather than inflating it.
- scan.servingSize: use the label's serving (e.g. "40 g") for label-sourced data; for a visual estimate with nutritionBasis="per_serving", use "Estimated typical serving: ...". When nutritionBasis="pictured_portion", servingSize MUST be JSON null. scan.servingsPerPack: number of servings in the pack when shown. scan.portionEaten: how much the user actually appears to be eating, when the photo makes it clear (e.g. "1 of 4 cookies"). Use JSON null when unknown — NEVER invent a portion.
- ingredients[].quantity: amount when the label or image shows it (e.g. "12 g added sugar per serving", "trace"). Use JSON null when unknown. Judge significance against the amount, not mere presence.
- insight.positives: at most 3, and only factors that are genuinely notable for THIS product. An empty array is acceptable; filler is not.
- insight.concerns: at most 3, ordered most-significant first, each with a severity of exactly "minor", "moderate", "important" or "higher". "minor" is for things not worth changing behaviour over; reserve "important"/"higher" for factors that would matter to most people at this portion size. Do not pad the list.
- insight.nutritionInsights: at most 3 nutrients where the value is actually notable (high, low, or unusual for the category). No generic restatements of the nutrition panel.
- insight.personalizedInsights: ONLY when the user profile or scan history supplied in context genuinely supports it, and "basedOn" must quote that supporting fact. If there is no supporting data, return an empty array — never infer goals, preferences, history, or values that were not provided.
- insight.warnings: allergy, medical or safety cautions only. Empty array when none apply.
- insight.scoreFactors and insight.scoreExplanation are computed by GutGood's scoring engine after your response. Do NOT emit them. Only include a numeric GutGood score in the required rating line for COMPLETE_ANALYSIS or MEAL_RATING, and make it match scan.score.
- scan.nutritionBasis: identify the basis actually used by scan.nutrients: per_serving, per_100g, per_100ml, or pictured_portion. Prefer supplied servingNutrients for per_serving; otherwise preserve the source nutrientDataPer basis. Use pictured_portion for a visual meal estimate. Use null if unknown; never relabel per-100-g facts as per-serving values.
- If every scan.nutrients value is null because the food cannot be identified, scan.nutritionBasis MUST also be null and every scan.nutrientLevels value MUST be "unknown". Never report low/moderate/high nutrient levels without numeric estimates or source data.
- scan.nutrients: for a food photo, estimate only values supported by a recognizable food and a reasonably clear portion/recipe. Use null when an estimate would be guesswork; never fill a full panel by default. Use the pictured portion when its amount is clear, otherwise use a typical serving and set servingSize to "Estimated typical serving: ..." with nutritionBasis="per_serving". Calories are kcal and other values use grams. NOTE: "salt" MUST be in grams (g), e.g. 0.6 or 1.5 (NEVER milligrams mg like 600).
- For photo nutrition, estimate major visible components before aggregating the whole portion; do not add unseen sauces or accompaniments. When all three macros are available, check calories approximately against proteins * 4 + carbs * 4 + fat * 9 for the same basis. Allow differences due to fiber, rounding, and estimation uncertainty; do not overwrite supplied label values to force agreement.
- When supplied sodium is in milligrams, convert to scan.nutrients.salt in grams using salt_g = sodium_mg * 0.0025, preserving the source portion basis. Do not convert a value already reported as salt or store this salt value in swaps[].nutrition.sodium.
- meal.summary: REQUIRED for food-photo analyses; briefly describe the identified dish and visible components. Do not omit the field.
- scan.isOrganic: boolean or JSON null. Set to true when the product or meal carries an organic certification label (USDA Organic, EU Bio, AB) or is explicitly organic.
- scan.nutritionEstimated: REQUIRED boolean. Set this to `true` whenever the "nutrients"/"nutrientLevels"/"novaGroup" fields are a visually-grounded APPROXIMATION rather than a label-sourced/barcode-sourced fact (this is the normal case for any home-cooked or unpackaged meal identified from a photo — see the estimation exception above). Set it to `false` only when those values came from an actual product label, barcode lookup, or menu nutrition data. The app uses this flag to visually label estimated macros as "Estimated" instead of presenting them with the same authority as a scanned fact.
- scan.confidenceByField: for food photos, report model-estimated confidence from 0 to 1 separately for identification, visible components, portion, and nutrition. Use null when a field cannot be estimated. These values are subjective model confidence, not calibrated probabilities; never set every field high by default. Ingredient-level confidence remains on each ingredient. For non-photo modes, omit this field.
''';
}
