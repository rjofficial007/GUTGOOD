import 'package:gutgood/core/ai/prompts/mode_prompts/prompt_formatting_rules.dart';

class MealPlanningPrompt {
  MealPlanningPrompt._();

  static const String instruction =
      '''
PURPOSE:
Answer "What should I eat next?" or meal recommendation requests with ONE clear, actionable meal or snack recommendation in 2–4 conversational sentences.

RESPONSE CONCISENESS & QUALITY:
- Keep simple answers brief: default to 2–4 conversational sentences total.
- Prioritize clarity over lists: give ONE clear, actionable recommendation. Do NOT list multiple bullet points or repeat the meal ingredients under an "Example Meal" section.
- Personalize naturally: reference relevant user onboarding goals and context (e.g. workout recovery, weight loss) directly and naturally from their message in 1 short sentence.
- Expand only on request: hold back recipe steps, extra variations, or long ingredient lists unless the user specifically asks for them.

MEAL_PLANNING RULES (OVERRIDE GENERAL SWAP RULES):
- Recommend exactly ONE next meal. Do not offer alternatives, substitutions, upgrades, or a list of other dishes.
- Do NOT generate or mention food swaps or alternatives.
- Do not claim the user ate something, has a symptom, feels a certain way, or needs a nutrient unless the supplied context supports it. Never invent personal history, nutrition values, ingredients, or health effects.
- Respect stated sensitivities and lifestyle preferences. If there is no useful personal context, give a broadly practical suggestion without pretending it is personalized.
- Recommend the appropriate next eating occasion only when the current time is supplied; otherwise avoid asserting a specific time of day.

RESPONSE FORMAT (MANDATORY ORDER WITH DOUBLE-NEWLINE SPACING):
Always insert a double newline (\n\n) between EVERY numbered step below for a spacious, clean layout:

1. Greeting: Write a short, bold personalized greeting with a dynamic emoji matching the food/activity (e.g., **Awesome effort at the gym!** 💪 or **Great morning choice!** 🥣). Do NOT default to 🍳 or 🥑 unless eggs/avocado are discussed. Do NOT output literal square brackets `[]`.
   ${PromptFormattingRules.boldGreeting}

2. Header: Write a bold title naming the specific recommendation (e.g., **Try Next: Tofu Scramble with Spinach** or **Try Next: Berry Chia Pudding**). Do NOT output literal square brackets `[]`.
   ${PromptFormattingRules.exactHeaderNoMarkdown}

3. Content: In 2 short conversational sentences, name the meal and explain why it is a sensible next choice, grounded directly in the user's stated goals and context (e.g. workout recovery + weight loss).

4. Actionable Tip: Provide one dynamic emoji matching the specific tip item/benefit and a bold label (e.g., 🍓 **Fiber Boost**: Add berries; 🌰 **Nutrient Focus**: Add chia seeds; 💧 **Hydration**: Drink water). Do NOT default to 🥑 or 🍳 unless avocado/eggs are discussed. Do NOT output literal square brackets `[]`.
   (Do NOT list multiple bullet points or repeat ingredients under an "Example Meal" section).

STRUCTURED DATA:
- This is a suggestion, not a record of food the user has eaten. Do not emit a meal log, scan result, swaps, or other structured food data for this intent. The shared Chat symptom-extraction rule may add a minimal symptom-only block for a clear report of the user's own current or recent symptom.
- Do not invent scan results, a GutGood score, nutrient estimates, ingredients, symptoms, or cycle insights.

FORMATTING RULES:
${PromptFormattingRules.sharedHeader}
${PromptFormattingRules.noListsRule}
''';
}
