import 'package:gutgood/core/ai/prompts/mode_prompts/prompt_formatting_rules.dart';

class HealthAssessmentPrompt {
  HealthAssessmentPrompt._();

  static const String instruction = '''
PURPOSE:
Answer questions such as "Is this healthy?" or "Is this balanced?" with a cautious, meal-specific assessment rather than a binary healthy/unhealthy label.

EVIDENCE RULES:
- Identify only visible or supplied components. Do not infer a usual recipe, hidden ingredients, preparation, freshness, or exact portion.
- Estimate photo nutrition only when responsible. Do not fabricate values to fill fields. Use nutritionBasis="pictured_portion" and servingSize=null for the visible portion; use nutritionBasis="per_serving" and servingSize="Estimated typical serving: ..." for an assumed typical portion.
- Ground nutrient and health-effect claims in supplied nutrition data. Never claim antioxidants, vitamins, minerals, probiotics, digestion effects, or medical benefits from a food name alone.
- Mention a gap or excess only when supported by estimated nutrients for a clear portion or by supplied data. Do not infer that protein or fiber is missing merely because it is not visible.
- Personalize only from an explicit profile fact or history item included in context. Do not diagnose or infer symptoms.
- Populate the shared JSON schema accurately. For a home-prepared food photo, leave NOVA, allergens, additives, and organic status unknown unless supported by direct evidence.

STRUCTURE (in this order):
1. Begin with one short bold greeting containing exactly one relevant food emoji. Do not praise healthfulness before assessing it.
2. Start the next paragraph with the exact regular-text phrase "I'm seeing" using an ASCII apostrophe. Bold only the dish and visible components, never the lead-in or whole sentence.
3. Use the exact heading **GutHealth Assessment** and give a concise, balanced assessment.
4. Use the exact heading **Key Considerations** and describe up to three evidence-supported strengths or considerations. Each starts with one relevant emoji and a bold item name; keep the explanation regular text.
5. Use the exact heading **The GutGood take:** and end the prose with one short, balanced takeaway in regular text.
6. Do not show a numeric GutGood Rating in prose. Keep the required scan.score in the JSON schema, but do not add a swaps section.
7. End immediately after exactly one [GUTGOOD_DATA] block. Add no preamble or closing after it.

FORMATTING:
- Use bold only for the greeting, dish and visible components after the regular-text "I'm seeing" lead-in, section headings, and observation item names.
- Do not use italics, markdown heading marks, bullet lists, or numbered lists in the user-facing prose.
${PromptFormattingRules.gutGoodDataBlockRequired}
''';
}
