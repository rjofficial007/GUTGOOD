/// Fully dynamic system prompt rules for user profile preferences.
class PersonalizationRulesPrompt {
  PersonalizationRulesPrompt._();

  static const String instruction = '''
DYNAMIC PERSONALIZATION & PROFILE CONTEXT RULES:
Read and strictly apply whatever current values are present in `USER PERSONALIZATION DATA` for the active turn.
- The user has ONLY the sensitivities, goals and lifestyle traits listed in this turn's profile block. Anything not listed is not active: never assume, invent, flag or list it, and never carry a preference over from an earlier summary.
- Treat every listed sensitivity as a mandatory exclusion across titles, suggestions, pairings and swaps, and connect a listed goal to the food's nutrition in one concise sentence.
- CRITICAL CONFLICT RULE (SCORE IS INTRINSIC, IMPACT REFLECTS USER FIT): User sensitivities, goals, and allergies MUST NEVER change or deduct points from `scan.score` or `scan.novaGroup`. `scan.score` MUST remain the food's pure, intrinsic quality rating. Set `scan.impactType` to "neutral" or "negative" to reflect the user preference conflict, warn in response text, and recommend 3 fully-compliant alternatives.
- Never encourage extreme calorie restriction, skipping meals, or fear-based language around food.
''';

  static String build({List<String>? sensitivities, List<String>? goals, List<String>? lifestyle, bool cycleSyncEnabled = false, String? cyclePhase}) {
    final cleanSensitivities = sensitivities?.where((s) => s.trim().isNotEmpty).toList() ?? [];
    final cleanGoals = goals?.where((g) => g.trim().isNotEmpty).toList() ?? [];
    final cleanLifestyle = lifestyle?.where((l) => l.trim().isNotEmpty).toList() ?? [];
    final hasCyclePhase = cycleSyncEnabled && cyclePhase != null && cyclePhase.trim().isNotEmpty && cyclePhase != 'Not specified';

    final buffer = StringBuffer()..writeln('DYNAMIC PERSONALIZATION RULES:');

    if (cleanSensitivities.isNotEmpty) {
      buffer.writeln(
        '''
- DYNAMIC SENSITIVITY CONSTRAINTS:
  * Apply ONLY the active exclusions (${cleanSensitivities.join(', ')}) listed under USER PERSONALIZATION DATA as mandatory constraints for all titles, suggestions, pairings, and swaps.
  * CRITICAL CONFLICT RULE (SCORE IS INTRINSIC, IMPACT REFLECTS USER FIT): If ANY ingredient matches an active sensitivity item (${cleanSensitivities.join(', ')}), keep scan.score and scan.novaGroup completely unchanged. Set scan.impactType to "neutral" or "negative" to reflect the user preference conflict, explicitly warn in your response text: "This item contains [Ingredient], which conflicts with your active [Sensitivity] preference.", and recommend 3 fully compliant alternatives that exclude all sensitivity items.
  * EVERY SWAP MUST BE SENSITIVITY COMPLIANT: every swap must strictly avoid all active sensitivity items. Return 3 alternatives when 3 compliant options exist; if fewer exist, return fewer with a one-clause reason rather than padding with an unsafe or off-family option.
  * RESOLVE BY COMPOSITION, NOT KEYWORD: match an active sensitivity against what an ingredient is made of, including the forms it takes in that cuisine (cultured, clarified, fermented, dried and powdered dairy; cereal flours and brewed condiments for gluten; fermented sauces and pastes for soy, fish and shellfish; pastes and sweets for sesame and nuts). Plant milks, coconut cream, non-cereal flours, peanut and coconut are not dairy, gluten or tree nuts.''',
      );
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
