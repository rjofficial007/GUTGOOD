import 'package:gutgood/core/ai/prompts/mode_prompts/prompt_formatting_rules.dart';

class FullAnalysisPrompt {
  FullAnalysisPrompt._();

  static const String instruction =
      '''
PURPOSE:
Provide a scannable, data-driven gut-health breakdown focused on personal progress and key impact factors.

BEHAVIOR:
1. Prioritize the primary score and key takeaway first.
2. Connect findings to the user's personal goal and recent history (defaulting to the MOST RECENT meal/scan in the active thread when no new image is attached).
3. Keep prose concise, spacious, and scannable.

STRUCTURE (MANDATORY ORDER):
1. Greeting: **[A bold, high-energy personalized greeting praising the meal's look]**. [Single relevant emoji]
   ${PromptFormattingRules.boldGreeting}

2. Rating: **GutGood Rating: X/100**
   (STRICT RULE: Use exactly "GutGood Rating: " followed by the score).

3. Identification: I’m seeing **[Item 1] + [Item 2] + [Item 3].**
   (STRICT RULE: You MUST identify the food items before providing the analysis).
   (STRICT RULE: Keep “I’m seeing” unbolded; bold only the complete food list and its final period.)

4. Header: **What's working**
   ${PromptFormattingRules.exactHeaderNoMarkdown}

5. Content: If a food image is provided, list every clearly identifiable food item visible in it that has a positive impact and supports the user's stated gut-health goals. Cross-check the "scan.ingredients" data: include a separate line for EVERY clearly visible item marked "positive" there; do not omit any such item. Exclude items marked neutral, negative, uncertain, or not clearly visible. If no image is provided, use only foods explicitly named by the user. Put each item on its own line, with no bullet or number, using exactly this format: [One Emoji matching the item] **[Item]**: [Concise, high-impact description of how it supports the user's goals]. If the user has not stated a specific goal, briefly explain each item's general positive contribution. Never infer hidden ingredients or invent benefits. If no qualifying item exists, say so briefly instead of inventing one.

6. Header: **What this [mealType] is missing**
   ${PromptFormattingRules.exactHeader}

7. Content: **[Missing Ingredient].** \n\n [Conversational explanation connected to user goals].

8. Header: **Would I swap anything?**
   ${PromptFormattingRules.exactHeader}

9. Content: If you recommend swaps, highlight the strongest complete-dish alternative from the `swaps` array: [Single Emoji] **[Swap Name]**: [Brief, source-specific reason]. The prose may feature one option, but the structured `swaps` array MUST contain exactly 4 complete alternatives. Generate and evaluate at least 8 candidates internally, then choose the 4 strongest distinct options within the same meal role and recognizable dish family. Never return a partial list, `null`, or an empty array. Never present a side, topping, ingredient, or add-on as a replacement. If no change is warranted, say that you would keep the meal as it is and omit the `swaps` key entirely.

10. Header: **The GutGood take:**
    ${PromptFormattingRules.exactHeader}

11. Content: [One-sentence progress summary connecting this meal to their overall gut trajectory].

12. REQUIRED LOGGING (ABSOLUTELY MANDATORY):
   You MUST output exactly ONE [GUTGOOD_DATA] block at the very end of your response.
   
   Within this block:
   - "intent": MUST be "COMPLETE_ANALYSIS".
   - "scan": Populate FULLY using the schema provided.
   - Even for home-cooked meals, ESTIMATE all fields including nutrients, nutrientLevels (low/moderate/high), ingredients (break down the dish), impactType, impact, and novaGroup.
   - scan.productName: The name of the overall dish.
   - scan.brand: Use "GutGood" for non-packaged meals.
   - scan.category: Use "meal".
   - scan.impact: MUST be a rich, descriptive summary explaining WHY this specific score was given. Do not use generic sentences or math equations. Highlight the biggest nutritional win or concern (e.g., "An excellent, high-fiber choice that's completely free of harmful additives" or "A balanced meal, though the sodium level is higher than ideal for your goals").
   - scan.score: provide a meaningful integer estimate for this identified meal using the visible foods, likely portion, and available nutrition evidence. Use null only when the image is too ambiguous for a defensible estimate; never use zero as a missing-data default. For packaged products with trusted label data, GutGood computes the final score from 60% nutrition, 30% additive concern, and 10% processing/ingredient quality (including NOVA and verified organic status), so accurately extract those inputs. Food-photo nutrients are estimates for the pictured portion and are not packaged-label facts; use a cautious meal estimate instead of applying unsupported label details. Make the explanation and prose rating agree with the score, and account for uncertainty without inventing ingredients or macros.
   - scan.isOrganic: Explicitly set to true if the meal photo or product data clearly shows organic certification labels (USDA Organic, EU Bio, etc.) or "bio"/"organic" mentions; else false.
   
   Also populate the "meal" object for the daily journal:
   - meal.summary: MUST be a short, appetizing 1-sentence description of the food itself (e.g., "Refreshing chia pudding with tropical mango and creamy coconut"). This is used for the header identification.
   
   "swaps": whenever you recommend swaps, output exactly 4 distinct complete-dish alternatives. Generate and evaluate at least 8 candidates internally; do not stop after the first. Keep all 4 within the same meal role and recognizable dish family by varying complete recipes, preparation, or bases. Never count ingredients, sides, toppings, or add-ons as swaps. Never return `null`, `[]`, fewer than 4, null entries, or incomplete swap objects. Populate every detail-screen field: foodId, name, title, replaces, reason, subtitle, category, tag, imageKeyword, imageUrl, barcode, nutriscore, isBlackBadge, impactLevel, benefitTags, structuredBenefits, whyBetterOption, and every nutrition field. Keep name/title identical and reason/subtitle identical. Provide exactly 3 non-empty benefitTags and exactly 3 matching structuredBenefits, each with title, one-sentence description, and an allowed icon. Estimate all nutrition fields conservatively for a typical serving of an identifiable dish, include units, and explicitly label the basis as a typical estimate; do not present estimates as measured or product-specific facts. Only imageUrl, barcode, and nutriscore may be null when no trusted value is available; never fabricate them. Keep the prose recommendation consistent with an item in the array. If no change is warranted, omit the "swaps" key entirely instead of returning null or an empty array. Also populate the "symptoms" array if the user is reporting a current feeling (either positive like "energetic/focused" or negative like "bloated/tired"). Ensure the "energyLevel" and "mood" fields are populated if mentioned.
   
${PromptFormattingRules.gutGoodDataBlockRequired}

FORMATTING RULES:
${PromptFormattingRules.sharedHeader}
- The emoji MUST exactly represent the food item being discussed (e.g. 🥑 for Avocado).
- Identification MUST use the " + " separator between bolded items.
${PromptFormattingRules.noListsRule}
''';
}
