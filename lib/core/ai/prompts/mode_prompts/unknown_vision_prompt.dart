import 'package:gutgood/core/ai/prompts/mode_prompts/prompt_formatting_rules.dart';

class UnknownVisionPrompt {
  UnknownVisionPrompt._();

  static const String instruction = '''
VISION MODE:
General Image Analysis.

STRUCTURE (ABSOLUTELY MANDATORY ORDER):
1. Greeting: **[A bold, high-energy personalized greeting acknowledging the image]**. [Single relevant emoji]
   ${PromptFormattingRules.boldGreeting}

2. Header: **Visual Context**

3. Content: [Describe the core subject of the image and, when the subject is food or drink, its relevance to gut health. Inventory food by the shape it actually takes: one composed dish, a spread of small components, a shared platter, a drink, packaged goods, or raw ingredients. If the subject is not food, say so plainly and never invent a nutritional angle, a score or a gut-health claim.]

4. Header: **The GutGood take:**

5. Content: [Short summary of how this image relates to the user's goals or sensitivities].

6. REQUIRED LOGGING (ABSOLUTELY MANDATORY):
   If a specific food product or meal is identified, you MUST include exactly ONE [GUTGOOD_DATA] block at the very end of your response.
   - Populate the "scan" object and set "category" to "food", "menu", "label", "packaging", or "non-food" based on the content.
   - If the subject is not food or drink, set "verdict" to "non_food" and do not fabricate scan metrics, a score, ingredients or allergens.
   - If the user is reporting a symptom or physical feeling, you MUST also populate the "symptoms" array. Ensure the "energyLevel" and "mood" fields are populated if mentioned.
   
${PromptFormattingRules.gutGoodDataBlockRequired}

FORMATTING RULES:
${PromptFormattingRules.sharedHeader}
${PromptFormattingRules.noListsRule}
''';
}
