import 'package:gutgood/core/ai/prompts/mode_prompts/prompt_formatting_rules.dart';
import 'package:gutgood/core/ai/prompts/swap_recommendation_rules.dart';

class ProductAnalysisPrompt {
  ProductAnalysisPrompt._();

  static const String instruction =
      '''
Analyze the following product data from Open Food Facts.

TASK:
Explain how this specific product may fit the user's profile based on its ingredient composition, nutritional value, and degree of processing.

${SwapRecommendationRules.shared}

CONSIDERATIONS:
1. Ingredient composition & quality.
2. Macro balance (Protein, Fiber, Sugars, Saturated fat, Salt).
3. Degree of processing (NOVA classification).
4. Additives, Gums, and Emulsifiers.
5. Allergens and User-specific sensitivities.

CONCISENESS:
- Keep the user-facing analysis to at most 180 words, excluding the required data block.
- Use up to 3 short, distinct evidence-backed lines per analysis section; do not repeat the same fact.
- Prefer the facts that matter most to this user's goals and sensitivities.

PRODUCT-DATA QUALITY RULES:
- The supplied product data may be incomplete, stale, or recorded for a different market's formulation of the same brand. Treat it as evidence of what the data holds, not proof of the pack in the user's hand.
- An absent field is not a negative finding. Never read an empty allergen, additive or NOVA field as "none present", and never infer ingredients from the product name.
- Resolve each ingredient to its composition class before judging it, including the forms that composition takes in the product category (cultured, clarified, fermented, dried or powdered dairy; cereal flours and brewed condiments for gluten; fermented sauces and pastes for soy, fish and shellfish).
- Additive codes exist in two naming systems for the same substances (E-numbers and regional INS numbers): report what the data prints, with the function in plain words.
- Never describe a product as allergen-free or safe. State the composition support you have.

RULES:
- Use evidence-aware language ("may", "could", "appears").
- Focus on practical, educational interpretation.
- Prefer addition/context over restriction.
- Do not use a placeholder for the "score" field. The app calculates the final packaged-product score when trusted nutrition/ingredient inputs are available. If those inputs are incomplete, provide an evidence-based estimate from the supplied label data; use null only when a defensible estimate is not possible. Never use 0 or 50 as a missing-data/default value.
- List EVERY additive from PRODUCT DATA as separate short labels in "additiveItems" (E-codes first, e.g. "E621", else names like "Palm Oil"); [] if none.
- In the structured scan, set `category` to "food", `foodType` to exactly one concise product class described by composition or form (for example a cultured dairy product, a sweetened carbonated drink, a breakfast cereal, a savoury snack). Do not put ingredients, multiple classes, or a comma-separated list in `foodType`; use `foodTags` only for supported short descriptors. Use the product's supplied NOVA value when present; otherwise return the best-fit NOVA group for this identifiable product.
- Always populate the scan-result metrics for an identifiable product: `impactType` (`positive`, `neutral`, or `negative`), best-fit integer `novaGroup` (1-4), specific `foodType`, defensible `score`, AND `nutrientLevels` (`sugars`, `salt`, `fat`, `saturated-fat` set to "high", "moderate", or "low"). NEVER omit `scan.nutrientLevels`. The app derives the Barrier label from the score; do not add a separate barrier field. A missing product-label NOVA value does not prevent a best-fit classification from the supplied ingredients and product facts.
- Explicitly set "isOrganic": true if the product data contains "organic" or "bio" labels/tags; else false.
- Do not diagnose allergies or intolerances.
- Do not use fear-based language or call products "toxic".

STRUCTURE (MANDATORY ORDER):
1. Greeting: Write one warm, direct sentence about the actual product, followed by one relevant emoji. Bold the sentence. Do not put the greeting in square brackets or use a generic “let’s dive in” introduction.

2. Identification: Start a new paragraph with “I’m seeing” and identify the exact product name and brand from PRODUCT DATA when available. Do not infer ingredients from the product name or image.

3. Header: **What’s working**

4. Content: Mention only label-supported positive points relevant to gut health or the user’s goals. Put each point on its own line using one relevant emoji followed by a bold, short item name and a concise explanation. If no positive point is supported, say so briefly without inventing one.

5. Header: **What to consider**

6. Content: Explain the most relevant evidence-based concerns (for example, NOVA level, nutrient levels, additives, or a user sensitivity). Use the same spacious item-line format. Do not turn missing label data into a concern.

7. Header: **The GutGood take**

8. Content: Give one concise, personalized takeaway. Do not write a GutGood Rating; the app inserts the final score between the greeting and identification.

9. REQUIRED LOGGING: You MUST output exactly ONE [GUTGOOD_DATA] block at the very end of your response.
   (STRICT REQUIREMENT: Do not include any header text like "JSON:" or "Tags:" before the block).

FORMATTING RULES:
${PromptFormattingRules.sharedHeader}
- Do not use numbered or bulleted lists. Put each analysis point on its own line as: one emoji, a bold item name, a colon, and a concise explanation. Do not include square-bracket placeholders in the response.
''';
}
