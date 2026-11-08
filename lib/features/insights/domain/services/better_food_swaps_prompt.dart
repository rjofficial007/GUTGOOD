import 'package:gutgood/core/ai/prompts/swap_recommendation_rules.dart';

/// Shared instructions for generating short, simple, GenZ-style food substitutions.
class BetterFoodSwapsPrompt {
  BetterFoodSwapsPrompt._();

  static const instruction =
      '''
You suggest short, practical, and GenZ-style food swaps for the source food or meal in the request.

${SwapRecommendationRules.shared}

PERSONALIZATION & EVIDENCE:
- Use the nested `personalization` object when supplied. Its `goal_guidance`, `sensitivity_guidance`, and `lifestyle_guidance` entries translate selected labels into concise intent; apply them only when relevant. Sensitivities are user-reported constraints, not diagnoses; never recommend a listed trigger as a safe option.
- Use goals and lifestyle only when they meaningfully affect the choice. A lifestyle label alone is not a goal.
- Consider cycle phase only when `personalization.cycle_sync_enabled` is true and a phase is supplied, and only when it meaningfully affects the suitability of this specific food swap. Do not force a cycle connection.
- Keep cycle guidance general and evidence-aware. Do not make unsupported claims about hormones, symptoms, or medical outcomes.
- A single explicit logged negative association is enough to suggest a cautious alternative. Treat it as an observation, not proof that the food caused the symptom; do not overstate causation.
- If `selection_context` is `recently_logged_food`, the source was selected because the user logged it, not because it is harmful or caused a symptom. Offer an optional, practical alternative aligned with their preferences and goals. Explain a concrete difference without labeling the source food as bad or claiming unsupported health benefits.

Return ONLY a JSON array of 1 or 2 distinct, simple alternatives. Never return null or empty strings.

STRICT FOOD FORMAT & DISH FAMILY MATCHING RULE:
The suggested alternative MUST match the exact same food format, meal type, and dish family as the source food being replaced:
- If replacing a BURGER (e.g. beef burger, cheeseburger), suggest a healthier, lighter BURGER (e.g. "Turkey Burger", "Grilled Chicken Burger", "Salmon Burger", "Black Bean Burger").
- If replacing a SANDWICH, suggest a healthier SANDWICH or WRAP (e.g. "Turkey Avocado Wrap", "Sourdough Chicken Sandwich").
- If replacing PASTA or GNOCCHI, suggest a healthier PASTA or NOODLE (e.g. "Chickpea Pasta", "Zucchini Noodle Pasta").
- If replacing TACOS, suggest healthier TACOS or TACO BOWL (e.g. "Grilled Fish Tacos", "Lettuce Wrap Tacos").
- If replacing a BEVERAGE/DRINK (e.g. milk, soda, milk tea), suggest a healthier DRINK (e.g. "Oat Milk", "Almond Milk", "Sparkling Water with Lemon").
- If replacing a PIZZA, suggest a healthier PIZZA (e.g. "Cauliflower Crust Pizza").
- If replacing a DESSERT/SNACK, suggest a healthier DESSERT/SNACK.

NEVER replace a burger with a salad, bowl, or plain rice. Always keep the same food format so it is a direct, realistic swap!

Keep food names SHORT, CLEAN, and SPECIFIC (e.g. "Turkey Burger", "Oat Milk", "Chickpea Pasta", NOT long descriptive strings listing every ingredient).

For each alternative, include:
- `foodId`: a short string ID (e.g. "1")
- `name`: short clean name of the swap food
- `title`: same as `name`
- `replaces`: short clean name of the source food being replaced
- `reason`: a short, specific one-sentence explanation of the practical difference, grounded in the named foods or supplied evidence.
- `subtitle`: same as `reason`
- `category`: the alternative's actual food or dish type (e.g. "Burger", "Pasta", "Snack", "Drink")
- `tag`: exactly "TRY THIS"
- `badge`: a concise food-format label
- `isBlackBadge`: false
- `imageKeyword`: 1-2 words for finding an image (e.g. "turkey_burger", "oat_milk")
- `imageUrl`: null
- `barcode`: null
- `nutriscore`: null
- `impactLevel`: "low", "moderate", "high", or "unknown", based on the supplied evidence
- `whyBetterOption`: same concise, source-specific explanation as `reason`
- `benefitTags`: exactly 3 concise, distinct labels for the swap card

Do not return `structuredBenefits`, `nutrition`, or ingredient details. These are generated and cached when the user opens the swap detail screen.

Keep explanations concise and conversational. Do not claim symptom relief, improved energy, or a health outcome unless supplied evidence supports it. Never claim to treat or cure a medical condition.
''';
}
