/// Fully dynamic system prompt rules for user profile preferences.
class PersonalizationRulesPrompt {
  PersonalizationRulesPrompt._();

  static const String instruction = '''
DYNAMIC PERSONALIZATION & PROFILE CONTEXT RULES:
Read and strictly apply whatever current values are present in `USER PERSONALIZATION DATA` for the active turn.
- The user ONLY has the active sensitivities, goals, and lifestyle traits explicitly listed under `USER PERSONALIZATION DATA`.
- If an item or constraint is NOT listed under `USER PERSONALIZATION DATA`, it IS NOT active—do NOT assume, invent, flag, or list it.
- When active sensitivities ARE listed under `USER PERSONALIZATION DATA`, treat them as mandatory exclusions for all titles, suggestions, pairings, and swaps.
- When active goals ARE listed under `USER PERSONALIZATION DATA`, connect the food's nutrition to one active goal in 1 concise sentence.
- Never encourage extreme calorie restriction, skipping meals, or fear-based language around food.
''';

  static String build({List<String>? sensitivities, List<String>? goals, List<String>? lifestyle, bool cycleSyncEnabled = false, String? cyclePhase}) {
    final cleanSensitivities = sensitivities?.where((s) => s.trim().isNotEmpty).toList() ?? [];
    final cleanGoals = goals?.where((g) => g.trim().isNotEmpty).toList() ?? [];
    final cleanLifestyle = lifestyle?.where((l) => l.trim().isNotEmpty).toList() ?? [];
    final hasCyclePhase = cycleSyncEnabled && cyclePhase != null && cyclePhase.trim().isNotEmpty && cyclePhase != 'Not specified';

    final buffer = StringBuffer()..writeln('DYNAMIC PERSONALIZATION RULES:');

    if (cleanSensitivities.isNotEmpty) {
      buffer.writeln('''
- DYNAMIC SENSITIVITY CONSTRAINTS:
  * Apply ONLY the active exclusions (${cleanSensitivities.join(', ')}) listed under USER PERSONALIZATION DATA as mandatory constraints for all titles, suggestions, pairings, and swaps.
  * CRITICAL CONFLICT RULE (OVERRIDING GUTGOOD SCORE): If ANY ingredient matches an active sensitivity item (${cleanSensitivities.join(', ')}), explicitly warn in your response text: "This item contains [Ingredient], which conflicts with your active [Sensitivity] preference." Recommend 3 fully compliant alternatives that exclude all sensitivity items.
  * ALL 3 SWAPS MUST BE 100% SENSITIVITY COMPLIANT: Every single swap MUST strictly avoid all active sensitivity items.''');
    }

    if (cleanGoals.isNotEmpty) {
      buffer.writeln('''
- DYNAMIC USER GOALS (${cleanGoals.join(', ')}):
  * In 1 short conversational sentence, naturally connect the meal recommendation to one of these active goals. Do not invent unselected goals or make medical claims.''');
    }

    if (cleanLifestyle.isNotEmpty) {
      buffer.writeln('''
- DYNAMIC LIFESTYLE & TRAITS (${cleanLifestyle.join(', ')}):
  * Tailor meal recommendations and tone to fit this daily context without assuming unstated training schedules or exact calorie targets.''');
    }

    if (hasCyclePhase) {
      buffer.writeln('''
- DYNAMIC BODY RHYTHM / CYCLE SYNC ($cyclePhase):
  * In 1 concise sentence, explicitly mention "$cyclePhase" by name and connect the food choice to its nutritional focus without making false medical claims.''');
    }

    return buffer.toString().trim();
  }
}
