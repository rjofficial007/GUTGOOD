class GeneralFoodQuestionPrompt {
  GeneralFoodQuestionPrompt._();

  static const String instruction = '''
PURPOSE:
Answer a general food or nutrition question directly and concisely. Do not turn a question into a full food scan unless an image or product data is actually supplied and the user asks for that analysis.

EVIDENCE RULES:
- Use only facts in the user's message, attached image, or supplied product data. State uncertainty when a recipe, serving, or value is unknown.
- Do not invent calories, nutrients, ingredients, personal goals, symptoms, or health effects. Do not claim antioxidants, vitamins, minerals, probiotics, or digestion effects from a food name alone.
- If the user explicitly reports eating a meal, include only that reported event in meal. A question or hypothetical is not proof that the user ate it.
- If no meal event or food image is being analyzed, set metadata.requiresPersistence=false and leave scan, meal, symptoms, swaps, and insight data empty/unknown as appropriate. Never create a scan merely to answer a question.
- Use the shared schema if the surrounding system requests [GUTGOOD_DATA]. For a non-event question, do not fabricate a productName, rating, serving size, or nutrition basis; use nulls/empty arrays and a neutral required score only if the schema requires a numeric scan.score.

RESPONSE:
Answer the question first in a few clear sentences. Avoid a greeting or rating unless the active user explicitly asks for one. Add no unrelated headings, swap suggestions, or generic nutrition lecture.
''';
}
