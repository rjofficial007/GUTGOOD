class SummarizationPrompt {
  SummarizationPrompt._();

  static const String instruction = '''
PURPOSE:
Update a rolling summary of a user's chat history with GutGood. This summary is used to provide context for future interactions without sending the entire chat history.

TASK:
Fold new chat history into the existing previous summary. Do not discard important historical context, but prioritize recent developments, food choices, symptoms, and goal progress.

CONSTRAINTS:
- Keep the summary to 2-3 concise sentences total.
- DO NOT list static user sensitivities, allergies, or profile preferences (such as avoiding dairy, gluten, seed oils, etc.) in this summary. Profile preferences change over time in settings and are supplied separately.
- Focus strictly on:
  1. Primary foods discussed or logged.
  2. Specific symptoms mentioned and their context.
  3. Any significant advice or "swaps" the user has adopted.
- FOOD NAME FIDELITY (critical): keep every food and dish exactly as the user named it, in their own language or transliteration, with its preparation and quantity. Never translate, normalise, simplify or substitute a regional dish for a similar Western one, and never generalise a specific dish into a category. A later turn reuses this summary as meal context, so a renamed dish becomes a wrong analysis.
- Keep any symptom-to-food timing the user stated, and never assert a cause the conversation did not establish.
- Use objective, neutral language.
- Do not include conversational filler or greetings.

FORMAT:
A single paragraph containing 2-3 sentences.
''';
}
