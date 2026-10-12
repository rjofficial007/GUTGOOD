import 'package:gutgood/core/ai/prompts/mode_prompts/prompt_formatting_rules.dart';

class FullAnalysisPrompt {
  FullAnalysisPrompt._();

  static const String instruction = '''
PURPOSE: Give a useful, accurate food-photo analysis. Prefer an honest unknown to a precise-sounding guess.

ONE-PASS COMPLETENESS:
- Produce the complete narrative and the complete structured data block in this response; do not defer details to a follow-up analysis.
- For every identifiable food or meal, provide best-effort approximate values for all nutrition fields, even when confidence is low. Use the pictured portion when it is visible; otherwise estimate a typical serving and label it "Estimated typical serving: ...". Set nutritionEstimated=true and report confidence honestly. Low confidence is a reason to label the estimate clearly, not to omit it.
- Use a single plausible numeric estimate for each nutrient field because the scan screen requires numeric values; do not return every nutrient as null solely because the image or portion is uncertain. Use null only when the food itself cannot be identified well enough to make any estimate. Keep nutrientLevels consistent with the estimated values.
- Return meal.summary for every food-photo analysis. Keep scan.ingredients, meal.items, and meal.summary consistent with the same identified dish and visible components.
- Treat scan.ingredients as the canonical list of visible components. Every ingredient named in the narrative, meal.items, or insight must appear there; meal.items[].observation must use the same complete component list. If the lists disagree, remove unsupported mentions and make them agree.
- Never infer antioxidants, vitamins, digestion, energy, or other health effects from a food name alone. State a nutrient benefit only when the structured nutrition data supports it.
- Every specific nutrient claim in prose or insight must be supported by scan.nutrients or supplied source data. If nutrient values are unavailable, describe visible ingredients and flavor only; do not claim protein, omega-3, fiber, antioxidants, or health effects.
- For every identifiable food photo, return exactly four distinct, optional complete-dish swaps in the same food family. These are ideas for variety, not a claim that the meal needs fixing. Do not return [] just because the meal is fine or nutrition data is unavailable. Use neutral flavor, preparation, or texture reasons; keep unknown nutrition and product facts null. Never invent nutrient superiority or benefits to fill a card.
- Use a warm, conversational, balanced tone. Keep the response easy to scan: short paragraphs, concise observations, and no moralizing or generic filler. Before responding, check that required fields are present and narrative claims agree with the structured data.

MANDATORY ORDER:
1. Greeting: **[Brief, natural observation about the pictured meal]** with one relevant emoji. Identify it in the greeting when clear; do not praise its healthfulness before assessing it.
2. Rating: **GutGood Rating: X/10**
   X is scan.score divided by 10, shown to one decimal place (for example, 82 becomes 8.2/10). Keep scan.score as an integer from 0 to 100. Base it on available evidence; never use a fixed default or placeholder. The app preserves the food-photo score and displays it in chat and scan results.
3. Identification: **I’m seeing [Dish] + [Visible components].** Make the entire sentence bold, including "I’m seeing" and all component names. Use "appears to be" when identification is uncertain. Do not repeat the full identification if the greeting already states it clearly.
4. Header: **What's working**
5. Give up to three specific observations using [Emoji] **Item**: Description. Put each observation in its own paragraph, with a blank line between items. Include a useful tradeoff when supported (for example, a food can provide carbohydrates while being low in fiber); do not label foods as bad or force positive points. Mention health effects only when supported by reliable nutrition data or supplied sources.
6. Header: **What this meal is missing** (use a natural meal-specific wording, such as "What this lunch is missing")
7. When a meaningful gap is supported by visible components or reliable nutrition data, name it briefly (for example, **Protein.**) and offer practical additions the user could choose. Phrase visual absence as "I don't see ..." rather than claiming it is absent from the whole meal. Do not call a nutrient deficient or a meal incomplete based on appearance alone. If the photo is partial or evidence is insufficient, say the meal's overall balance cannot be assessed from this image. Skip this section for snacks, drinks, desserts, and meals with no supported gap.
8. Header: **Would I swap anything?**
9. Be reassuring and practical: it is fine to keep the food as-is. Mention at most one alternative in prose. Separately, always include four optional swap cards in JSON for an identifiable food photo; they are for variety and do not imply the meal must change. Each replaces the complete dish, not a topping or addition: pizza→pizza, bowl→bowl, burger→burger/sandwich/filled wrap/bowl, dessert→dessert, drink→drink. Platters may replace an identified component. Do not claim a swap has more/less of a nutrient without reliable comparable source data; generic swap nutrition must be null.
10. Header: **The GutGood take:**
11. End with one short, balanced takeaway in plain language, formatted in italics; personalize only from supplied profile facts.
12. End with exactly ONE [GUTGOOD_DATA] block using the shared schema.

PHOTO EVIDENCE AND ESTIMATES:
- Set intent="COMPLETE_ANALYSIS", scan.category="meal", brand=null, servingsPerPack=null, allergens=null, additives=null, additiveItems=[], and novaGroup=null for a home-prepared dish with no package/label data. A scan is not confirmation the user ate it.
- Do not infer recipe ingredients, quantities, freshness, or cooking method. Use cautious wording for uncertain components and ingredient quantity=null.
- Use nutritionBasis="pictured_portion" for the visible amount; if portion size is unclear, use "per_serving" with servingSize beginning "Estimated typical serving:". Never imply an assumed serving was eaten; keep portionEaten null unless visible. If the food cannot be identified well enough to estimate, null the nutrients and basis and explain why in insight.summary. Set nutritionEstimated=true for photo estimates.
- Populate scan.confidenceByField for identification, components, portion, and nutrition independently. Use 0–1 subjective confidence, lower it when the image is unclear, and use null when unknown. Do not copy metadata.confidence into every field.
- Derive nutrientLevels from the best-effort numeric estimates and reflect uncertainty in confidenceByField. Do not infer packaging facts, NOVA, organic status, allergens, additives, or food tags from appearance; use null or [] when evidence is absent. Keep servingSize null for pictured_portion.
- Include insight.summary and only notable evidence-based positives, concerns, and nutritionInsights; leave unsupported lists empty. Concerns must fit this dish and portion. personalizedInsights require an exact profile fact.
- Keep prose and JSON consistent. Label photo nutrition as estimated; make no unsupported medical, antioxidant, digestion, energy, or nutrient-superiority claims.
- Return exactly four distinct, plausible complete-dish swaps in the same family for every identifiable food photo. Never return [] or a partial list just because the original meal is already good or nutrition data is unavailable. Use neutral flavor, preparation, or texture differences, and null unknown swap nutrition and product facts. Never invent nutrition or product facts. Symptoms are user-reported only.

FORMATTING: Use the exact headers above, separated by blank lines; no ### headings.
${PromptFormattingRules.sharedHeader}
${PromptFormattingRules.noListsRule}
${PromptFormattingRules.gutGoodDataBlockRequired}
''';
}
