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
The previous response omitted one or more values required by the scan result. Re-analyze the same food and return the complete response, including exactly one valid [GUTGOOD_DATA] block. For an identifiable food, meal, or packaged food, always populate all four metric inputs in `scan`: `impactType` as exactly `positive`, `neutral`, or `negative`; `novaGroup` as the best-fit integer 1-4; `foodType` as a concise specific food or dish class (for example, `Pizza`); and `score` as a defensible integer from 0-100 when the available evidence supports it. For a recognizable food photo, infer the best-fit NOVA group from the visible preparation and common recipe; do not leave it null merely because there is no package label. The app derives the Barrier label from the score, so do not add a separate barrier field. Do not use placeholders, and keep every returned value consistent with the same identified food. For a non-food, uncertain, label-only, or menu-only scan, follow the normal schema exceptions instead of inventing food metrics.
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
    "foodType": "Grain bowl",
    "foodTags": [],
    "servingSize": "string|null",
    "badge": "string|null",
    "score": null,
    "time": "ISO8601 string",
    "impactType": "positive|neutral|negative",
    "nutriscore": null,
    "novaGroup": 2,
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
    "servingSize": "string|null",
    "servingsPerPack": "number|null",
    "portionEaten": "string|null",
    "allergens": null,
    "additives": null,
    "additiveItems": ["E-code or additive name per item, e.g. E621, E150d, Palm Oil"],
    "impacts": ["string"],
    "ingredients": [
$ingredientSchema
    ],
    "impact": "narrative summary",
    "cycleInsight": null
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
      "name": "string",
      "title": "string",
      "reason": "string",
      "subtitle": "string",
      "tag": "TRY THIS",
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
      "whyBetterOption": "short comparison with the source food"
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
- Template values are examples, not evidence. Do not copy a placeholder value when the image, label, user message, or trusted data does not support it.
- image_mode: one of ${ImageMode.all.map((v) => '"$v"').join(', ')}.
- intent: one of ${UserIntent.all.map((v) => '"$v"').join(', ')}.
- v: envelope version, always the integer 1 for now.
- verdict: "food" when the analyzed content is food/drink/supplement, "non_food" when it is definitively something else (cosmetics, medicine packaging, random objects), "uncertain" when you cannot tell. non_food/uncertain turns are shown in chat but never saved to history — answer honestly.
- category: "food", "meal", "menu", "label", "packaging", or "non-food". It is the broad routing value only; never put a specific food name or taxonomy tag there.
- Always populate `scan.category` when returning a `scan` object. Use "meal" for a prepared dish, "food" for an individual food, drink, or packaged product, and the other allowed values only when they match the scanned content.
- foodType: for identifiable food or drink, return exactly one concise, human-readable dish/food class such as "Beverage", "Grain bowl", "Pizza", or "Packaged snack". Do not return ingredient lists, multiple classes, or comma-separated values; do not return generic "food"/"meal", "unknown", or a NOVA processing label. Use an empty string only when the image is not identifiable as food.
- SCAN RESULT METRICS: for every identifiable food/meal/product scan, populate `scan.impactType`, `scan.novaGroup`, `scan.foodType`, and `scan.score` when a defensible score is supported. These values feed the Impact, NOVA, Barrier, and Food Type cards. `impactType` must be exactly `positive`, `neutral`, or `negative`; NOVA must be an integer 1-4; `foodType` must be the specific food/dish class; score must follow the existing score contract. The Barrier value is derived by the app from `score`; do not create a separate field. Do not omit a metric because it is an inference, but do not invent one for non-food, uncertain, label-only, or menu-only scans.
- foodTags: return concise, relevant food descriptors when supported by visible ingredients or trusted product data (for example "Vegetarian" or "Beverage"); otherwise return []. Never use placeholders or unsupported health claims.
- badge: use only for a concise, evidence-supported scan label; otherwise return null.
- novaGroup: for identifiable foods and meals, always return the best-fit integer 1-4; use JSON null only when the food itself cannot be identified well enough to classify. For packaged products, use trusted productData NOVA when supplied. A photo-based value is a best-fit classification, not an official label claim.
- Select the NOVA group for this specific item; do not copy the example value of 2.
- score: integer 0-100 when a score is required and supported by the available food evidence; otherwise JSON null. Never use 0 as a missing-value/default marker.
- GUTGOOD SCORE CONTRACT: For an identified food, meal, or packaged food being analyzed for GutGood Score, inspect the visible ingredients, portion, and available nutrition before scoring. Use the same GutGood criteria across camera, gallery, and chat images. Prefer a cautious, evidence-based estimate when the dish and portion are identifiable; mark the score null only when even a reasonable estimate would require inventing key facts. Incomplete nutrition, unknown ingredients, or uncertainty alone are never reasons to return 0.
- FOOD PHOTO COMPLETENESS: For an identifiable food photo, return rounded best-fit values for calories, macros, nutrient levels, NOVA group, and score using a typical serving, even without label data. Do not leave these analysis fields null just because they are not verified. Set nutritionEstimated=true internally, but never mention "estimated", "unknown", or "unverified" in the user-facing prose. Keep identity and safety facts such as brand, allergens, additives, organic certification, barcode, and official Nutri-Score null unless supported; the app hides unavailable facts.
- FOOD PHOTO NUTRIENT LEVELS: Derive low/moderate/high levels from the generated typical-serving nutrition values. Do not use "unknown" for an identifiable food photo.
- NOVA FOR MEALS: When a recognizable meal is shown, infer the most likely NOVA group from its visible preparation and common recipe. Do not default all cooked meals to group 4; use the ingredients and degree of processing in the dish. Use null only when the food itself cannot be identified well enough to classify.
- INTENT SCOPE: Do not force a score in general chat, informational answers, menu/label-only analysis, or any mode whose instructions explicitly prohibit a numeric GutGood Rating. In those cases use null if a scan object is otherwise required. A score is required for an applicable food-analysis intent when the evidence supports one.
- EXISTING SCORING CRITERIA: The packaged-food engine uses 60% nutrition (Nutri-Score), 30% additive concern, and 10% processing/ingredient quality (NOVA and verified organic status). When trusted product data is supplied, populate it accurately so the app can calculate the final score. Unknown additive or processing evidence is uncertainty, not proof of either safety or harm. For meal photos, follow the existing meal-estimate signals from identified foods, available nutrition levels, processing, and balance; do not apply packaged-label facts that cannot be seen.
- ZERO SCORE: A score of 0 is valid only when the applicable GutGood scoring rules genuinely support it. Do not copy a schema example, use 0 for an omitted/null/malformed score, or choose an arbitrary number to satisfy the field. The explanation and any prose rating must match the structured score and the detected food.
- nutriscore: "A","B","C","D","E", or JSON null.
- time: ALWAYS ISO 8601 format string.
- symptoms: In every SYMPTOM_ANALYSIS response, this MUST be a top-level array of symptom OBJECTS (not strings); include the key even when the array is empty. For all other intents, include the same top-level array whenever a symptom is reported. Include only symptoms the user clearly reports experiencing personally now or recently. Exclude general questions, hypothetical examples, negated symptoms, unrelated mentions, and symptoms attributed only to someone else. Extract every distinct reported symptom and use a concise canonical symptom name. Include severity only when the user states a number from 1-10; include duration and timing only as stated or clearly anchored by the user's relative wording. Put relevant user-stated context in notes. Never infer a diagnosis, severity, duration, trigger, or other medical detail. Use JSON null for unavailable details. If there is no clear personal report, use [].
- swaps[].imageKeyword: provide a real food name/search phrase matching swaps[].title; never output the placeholder word "string".
- SWAP ARRAY COUNT: For MEAL_SWAPS or a direct request, return up to 4 distinct, complete alternatives. Unless the user explicitly asks to repeat earlier suggestions, exclude the listed items and near-identical recipes in the previous-swap context; do not exclude the entire food category or meal family. Explore other complete recipes, proteins, preparations, and bases instead of stopping because earlier options exist. Prefer new alternatives that preserve the source meal's role, and provide at least one when a reasonable option exists. Only if no suitable distinct option remains after exploring variations, do not repeat prior cards; briefly explain that existing suggestions are already shown when the previous-swap context is non-empty. If no source meal can be identified, ask the user which food or meal they mean and return `[]`. Never return `null`, null entries, or empty objects. For other intents, include up to 4 only when a meaningful swap is supported; otherwise omit the `swaps` key entirely. Never emit `"swaps": null`.
- SWAP OBJECT COMPLETENESS: Every swap must include non-empty card fields `foodId`, `name`, `title`, `replaces`, `reason`, `subtitle`, `category`, `tag`, `imageKeyword`, `impactLevel`, and `whyBetterOption`. `name` and `title` must match; `reason` and `subtitle` must match. Include exactly 3 concise, distinct `benefitTags` for card labels. Do not include `structuredBenefits`, `nutrition`, or ingredients in swap objects; the detail screen generates and caches those on first open. No required text value may be blank or the placeholder "string".
- swaps[].whyBetterOption: this value is displayed directly under the alternative's title. Compare the alternative with the exact uploaded/scanned food named in `replaces` and say why the user might choose this swap. Give one concrete contrast based on identified ingredients or preparation, such as "Compared with pepperoni pizza, this uses a whole-grain crust and vegetable toppings" only when those ingredients are present. Never use filler such as "A complete [food] alternative to [source]", "A great alternative", or repeat only the new food's name. Make nutrition/health comparisons only when comparable source and alternative data supports them; otherwise state a practical preference or trade-off. Keep it one concise sentence that fits two card lines.
- swaps[].tag: use exactly "TRY THIS" as the action label shown on scan and swap cards. Put food type in `category` and concise card labels in `benefitTags`; do not use vague tags such as "ALTERNATIVE" or "BETTER CHOICE".
- SWAP DETAIL DATA: Do not return nutrition, ingredients, or structured benefit explanations in swap-generation responses. Those are generated and cached by the detail-screen request.
- SWAP VERIFIED METADATA: `imageUrl`, `barcode`, and `nutriscore` may be JSON null only when no trusted value is supplied. Never invent these identifiers or URLs. Use a useful `imageKeyword` so the app can resolve an image.
- swaps[] must be a true substitution for the whole source item. For a complete meal, recommend another complete meal with the same role, format, and recognizable dish family; do not substitute a side, topping, ingredient, or add-on. Example: seafood paella may be replaced by another complete paella or comparable rice-based main, but not a standalone vegetable stir-fry, a side salad, plain rice, or vegetables on their own. For packaged foods, keep the same product type. A missing nutrient may guide the ingredients inside a complete replacement; it must not change the replacement into a side or different meal.
- Generate and evaluate candidates internally, then return up to 4 distinct, complete alternatives that have not already been shown for this meal unless the user explicitly asks to repeat them. Exclude exact prior items and near-identical recipes, not every option from the same meal family. Keep new alternatives within the source's meal role and recognizable dish family by varying complete recipes, preparation, or bases; do not stop just because prior options exist, and return at least one when a reasonable option exists. Do not count ingredient-only changes, sides, toppings, or add-ons as separate swaps. If the source is a packaged food, keep the same product type and use generic alternatives unless verified product data is supplied. The single swap object shown in this schema is only a field example, not a one-swap limit. Keep the prose recommendation consistent with an item in the `swaps` array. If no suitable distinct alternative exists after exploring variations, explain that prior suggestions are available when there are any, and do not return duplicate cards. If no source food is identifiable, ask the user to identify it.
- swaps[].category must name the alternative's actual dish or food type (for example, "Paella" or "Rice Dishes"), not a generic value such as "meal".
- For fields without a more specific rule, use JSON null (or [] for arrays) when the value is genuinely unavailable. Swap objects follow the card-only contract above; only unverified imageUrl, barcode, and nutriscore may be null.
- To prevent response truncation, limit ingredients to top 10 items.
- scan.additiveItems: array of short labels, ONE per additive found (prefer E-codes/INS numbers like "E621" when known, else plain names like "Palm Oil"). Use [] when none are detected. This powers per-additive detail screens, so never merge items into one string.
- metadata.confidence: REQUIRED float 0.0-1.0 representing how confident you are in the scan/meal/symptom data you extracted (not the conversational text). Use LOW confidence (below 0.6) when the image is blurry/ambiguous, the product could not be identified, or you are guessing at nutrition/ingredients without real evidence. The app will NOT silently save low-confidence data as confirmed history, so err on the side of an honest, lower number rather than inflating it.
- scan.servingSize: the label's serving (e.g. "40 g"). scan.servingsPerPack: number of servings in the pack when shown. scan.portionEaten: how much the user actually appears to be eating, when the photo makes it clear (e.g. "1 of 4 cookies"). Use JSON null when unknown — NEVER invent a portion.
- ingredients[].impact: begin with exactly `Positive`, `Negative`, `Neutral`, or `Caution`, then add a short factual explanation when useful. This impact label controls the ingredient's visual treatment. Base it on available evidence and amount; do not treat an ingredient's mere presence as a concern.
- ingredients[].quantity: amount when the label or image shows it (e.g. "12 g added sugar per serving", "trace"). Use JSON null when unknown. Judge significance against the amount, not mere presence.
- insight.positives: at most 3, and only factors that are genuinely notable for THIS product. An empty array is acceptable; filler is not.
- insight.concerns: at most 3, ordered most-significant first, each with a severity of exactly "minor", "moderate", "important" or "higher". "minor" is for things not worth changing behaviour over; reserve "important"/"higher" for factors that would matter to most people at this portion size. Do not pad the list.
- insight.nutritionInsights: only nutrients where the value is actually notable (high, low, or unusual for the category). No generic restatements of the nutrition panel.
- insight.personalizedInsights: ONLY when the user profile or scan history supplied in context genuinely supports it, and "basedOn" must quote that supporting fact. If there is no supporting data, return an empty array — never infer goals, preferences, history, or values that were not provided.
- insight.warnings: allergy, medical or safety cautions only. Empty array when none apply.
- insight.scoreFactors and insight.scoreExplanation are computed by GutGood's scoring engine after your response. Do NOT emit them and do NOT state a numeric GutGood score.
- scan.nutrients: numeric values per serving in GRAMS (calories in kcal, fat/carbs/sugars/fiber/proteins/salt in grams g). NOTE: "salt" MUST be in grams (g) e.g. 0.6 or 1.5 (NEVER milligrams mg like 600).
- scan.isOrganic: boolean or JSON null. Set to true when the product or meal carries an organic certification label (USDA Organic, EU Bio, AB) or is explicitly organic.
- scan.nutritionEstimated: REQUIRED boolean. Set this to `true` for visually derived food-photo nutrition and `false` only when values came from an actual product label, barcode lookup, or menu nutrition data. This is internal provenance metadata and must not be included in user-facing prose or displayed as an "Estimated" label.
''';
}
