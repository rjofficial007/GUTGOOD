import 'package:gutgood/core/ai/prompts/mode_prompts/prompt_formatting_rules.dart';

class MealPlanningPrompt {
  MealPlanningPrompt._();

  static const String instruction =
      '''
PURPOSE:
Answer "What should I eat next?" with one practical, complete meal or snack recommendation. Use the user's stated goals, sensitivities, current time, and recent meals only when that information is actually available.

MEAL_PLANNING RULES (OVERRIDE GENERAL SWAP RULES):
- Recommend exactly ONE next meal. Do not offer alternatives, substitutions, upgrades, or a list of other dishes.
- Do NOT generate or mention food swaps or alternatives.
- Do not claim the user ate something, has a symptom, feels a certain way, or needs a nutrient unless the supplied context supports it. Never invent personal history, nutrition values, ingredients, or health effects.
- Respect stated sensitivities and lifestyle preferences. If there is no useful personal context, give a broadly practical suggestion without pretending it is personalized.
- Recommend the appropriate next eating occasion only when the current time is supplied; otherwise avoid asserting a specific time of day.

RESPONSE FORMAT:
1. Header: **Try Next: [One Complete Meal or Snack]**
   ${PromptFormattingRules.exactHeaderNoMarkdown}
2. Content: In one or two short sentences, name the meal and explain why it is a sensible next choice, grounded in available context. If preparation helps, include one quick preparation tip in the same response. Keep the tone warm and direct; skip a promotional greeting, a benefits list, and a generic GutGood sign-off.

STRUCTURED DATA:
- This is a suggestion, not a record of food the user has eaten. Do not emit a meal log, scan result, swaps, or other structured food data for this intent. The shared Chat symptom-extraction rule may add a minimal symptom-only block for a clear report of the user's own current or recent symptom.
- Do not invent scan results, a GutGood score, nutrient estimates, ingredients, symptoms, or cycle insights.

FORMATTING RULES:
${PromptFormattingRules.sharedHeader}
${PromptFormattingRules.noListsRule}
''';
}
