import 'package:gutgood/core/models/user/ai_preferences.dart';

/// The kind of AI task determines which user-selected profile fields are
/// relevant enough to include in a profile-aware cache key.
enum AiPersonalizationUse { general, foodAnalysis, productAnalysis, menuAnalysis, labelAnalysis, symptomAnalysis, recommendation, weightSupport, insight }

/// Compact representation of explicit user personalization for cache keys.
///
/// Profile values for AI prompts come from the server-side `aiProxy`. This
/// class only shapes client cache fingerprints so cached results still vary
/// when the profile changes.
class AiPersonalizationContext {
  const AiPersonalizationContext({this.goals = const [], this.sensitivities = const [], this.lifestyle = const [], this.cyclePhase, this.cycleSyncEnabled = false, this.aiPreferences});

  final List<String> goals;
  final List<String> sensitivities;
  final List<String> lifestyle;
  final String? cyclePhase;
  final bool cycleSyncEnabled;
  final AiPreferences? aiPreferences;

  /// Returns only the fields relevant to [use] and actually supplied by the
  /// user. A disabled or unset cycle phase is omitted entirely.
  ///
  /// Response-shaping preferences (detail level, tone, standing notes) apply
  /// to every AI response, including general chat, so they are included in
  /// every profile-aware cache key.
  Map<String, Object?> toMap({required AiPersonalizationUse use}) {
    final values = <String, Object?>{};

    if (use != AiPersonalizationUse.general) {
      const usesLifestyleAndCycle = {
        AiPersonalizationUse.foodAnalysis,
        AiPersonalizationUse.productAnalysis,
        AiPersonalizationUse.menuAnalysis,
        AiPersonalizationUse.labelAnalysis,
        AiPersonalizationUse.symptomAnalysis,
        AiPersonalizationUse.recommendation,
        AiPersonalizationUse.weightSupport,
        AiPersonalizationUse.insight,
      };

      final cleanGoals = _clean(goals);
      final cleanSensitivities = _clean(sensitivities);
      final cleanLifestyle = _clean(lifestyle);
      if (cleanGoals.isNotEmpty) values['goals'] = cleanGoals;
      if (cleanSensitivities.isNotEmpty) {
        values['sensitivities'] = cleanSensitivities;
      }
      if (usesLifestyleAndCycle.contains(use) && cleanLifestyle.isNotEmpty) {
        values['lifestyle'] = cleanLifestyle;
      }

      final phase = cyclePhase?.trim();
      final hasPhase = phase != null && phase.isNotEmpty && !{'not specified', 'unknown', 'null', 'string'}.contains(phase.toLowerCase());
      if (usesLifestyleAndCycle.contains(use) && cycleSyncEnabled && hasPhase) {
        values['cycle_sync_enabled'] = true;
        values['cycle_phase'] = phase;
      }
    }

    final prefs = aiPreferences;
    if (prefs != null) {
      final detailLevel = prefs.detailLevel.trim().toLowerCase();
      if (AiPreferences.detailLevels.contains(detailLevel)) {
        values['detail_level'] = detailLevel;
      }
      final tone = prefs.tone.trim();
      if (tone.isNotEmpty) {
        values['tone'] = _normalizeSpaces(tone).toLowerCase();
      }
      if (prefs.standingNotes.isNotEmpty) {
        values['standing_notes'] = prefs.standingNotes;
      }
    }

    return values;
  }

  /// Returns selected profile values and derived guidance for cache keys.
  Map<String, Object?> toCacheMap({required AiPersonalizationUse use}) {
    final values = toMap(use: use);
    if (values.isEmpty) return values;

    final selectedGoals = _clean(goals);
    final selectedSensitivities = _clean(sensitivities);
    final selectedLifestyle = _clean(lifestyle);

    if (selectedGoals.isNotEmpty) {
      values['goal_guidance'] = _describeSelections(selectedGoals, _goalGuidance);
    }
    if (selectedSensitivities.isNotEmpty) {
      values['sensitivity_guidance'] = _describeSelections(selectedSensitivities, _sensitivityGuidance);
    }
    if (values.containsKey('lifestyle') && selectedLifestyle.isNotEmpty) {
      values['lifestyle_guidance'] = _describeSelections(selectedLifestyle, _lifestyleGuidance);
    }
    if (values.containsKey('cycle_phase')) {
      values['cycle_guidance'] =
          'Cycle Sync is enabled for ${values['cycle_phase']}. For structured food or product analysis, always include cycleInsight with this exact phase and a food-grounded, practical note; do not claim unsupported phase-specific effects. Do not infer symptoms, cravings, hormone effects, medical needs, or phase-specific nutrient requirements.';
    }
    if (values.containsKey('detail_level')) {
      values['detail_guidance'] = _detailGuidance[values['detail_level'] as String] ?? 'Detail level: Standard. Balance clarity with useful depth.';
    }
    if (values.containsKey('tone')) {
      values['tone_guidance'] = _toneGuidance[values['tone'] as String] ?? 'Tone: ${values['tone']}.';
    }
    if (values.containsKey('standing_notes')) {
      values['standing_notes_guidance'] = 'These are the user\'s standing preferences for how you respond. Honor them wherever they apply, without overriding safety rules or inventing facts.';
    }

    return values;
  }

  static List<String> _describeSelections(Iterable<String> selected, Map<String, String> guidance) => selected
      .map((label) {
        final description = guidance[_normalize(label)];
        return description ?? '$label: Treat this as a user preference; apply it only when clearly relevant.';
      })
      .toList(growable: false);

  static String _normalize(String value) => value.trim().toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), ' ').trim();

  /// Trims and collapses whitespace. Keeps spaces so tone labels like
  /// "friendly & supportive" match the guidance map keys (server parity).
  static String _normalizeSpaces(String value) => value.trim().replaceAll(RegExp(r'\s+'), ' ');

  static const Map<String, String> _goalGuidance = {
    'better energy': 'Better energy: Favor balanced meals; frame energy effects cautiously.',
    'less bloating': 'Less bloating: Offer practical choices; never promise symptom relief.',
    'cleaner eating': 'Cleaner eating: Prefer minimally processed options when details support it.',
    'better skin': 'Better skin: Mention hydration or food quality; do not promise skin changes.',
    'gym performance': 'Gym performance: Consider protein or carbohydrates; do not assume workout timing.',
    'control cravings': 'Control cravings: Offer satisfying options; do not promise appetite control.',
    'better mood': 'Better mood: Keep guidance supportive; do not make mood-treatment claims.',
    'gut health': 'Gut health: Use supported fiber or variety details; avoid microbiome guarantees.',
    'hormone balance': 'Hormone balance: Avoid hormone claims; use supported nutrition details.',
    'weight balance': 'Weight balance: Keep advice neutral; do not promise weight loss.',
  };

  static const Map<String, String> _sensitivityGuidance = {
    'dairy': 'Dairy: Avoid milk in every form (fresh, cultured, clarified, fermented, dried, powdered), plus cheese, paneer, cream, butter and whey. Plant milks and coconut cream are not dairy.',
    'gluten': 'Gluten: Avoid wheat in every form (including atta, maida, semolina, durum, bread, pasta, noodles, pastry), plus barley, rye and malt, and brewed condiments that carry them such as soy sauce and malt vinegar. Rice, millets, buckwheat, amaranth and legume flours are not gluten grains.',
    'sugar': 'Sugar: Prefer lower-added-sugar options when reliable data is available.',
    'seed oils': 'Seed oils: Avoid identifiable seed oils; do not assume missing oils.',
    'artificial dyes': 'Artificial dyes: Avoid dyes listed in available ingredient data.',
    'fast food': 'Fast food: Do not recommend fast-food options; offer practical alternatives.',
    'spicy foods': 'Spicy foods: Avoid chilies, hot peppers, pepper sauces, wasabi, horseradish and spicy pastes such as harissa, gochujang, sambal and peri-peri.',
    'peanuts': 'Peanuts: Exclude peanuts, groundnut, peanut butter, peanut oil and satay sauce; never assure cross-contact safety.',
    'tree nuts': 'Tree nuts: Exclude tree nuts and their milks, flours, butters, pastes, pesto and praline; peanut and coconut are not tree nuts; never assure cross-contact safety.',
    'shellfish': 'Shellfish: Exclude crustaceans and molluscs (shrimp, prawn, crab, lobster, clam, mussel, oyster, squid, octopus) and their sauces and pastes.',
    'eggs': 'Eggs: Exclude eggs and egg-derived ingredients.',
    'soy': 'Soy: Exclude tofu, tempeh, edamame, soy milk, soy protein isolate, textured vegetable protein, soy sauce, miso, teriyaki and soy lecithin.',
    'fish': 'Fish: Exclude all finfish, plus fish sauce, fish paste, anchovy in dressings, Worcestershire sauce and dashi.',
    'sesame': 'Sesame: Exclude sesame seeds, tahini, sesame oil, halva, hummus and sesame-crusted breads.',
    'not sure yet': 'Not sure yet: Do not infer a sensitivity; ask if needed.',
  };

  static const Map<String, String> _lifestyleGuidance = {
    'low energy': 'Low energy: Keep guidance practical; do not diagnose fatigue or promise an energy change.',
    'stressed lately': 'Stressed lately: Prefer simple options; do not claim food treats stress.',
    'bloated often': 'Bloated often: Consider reported comfort; do not identify triggers or promise relief.',
    'late night cravings': 'Late-night cravings: Suggest convenient, satisfying options without judgment.',
    'trying to eat cleaner': 'Trying to eat cleaner: Favor minimally processed choices when supported by details.',
    'healing my gut': 'Healing my gut: Do not claim foods heal or repair the gut.',
    'gym focused': 'Gym focused: Consider meal balance; do not assume training times or needs.',
    'just curious': 'Just curious: Use a neutral tone; do not assume a health goal.',
  };

  static const Map<String, String> _detailGuidance = {
    'concise': 'Detail level: Be concise. Give short, scannable answers without elaboration unless the user asks for more.',
    'standard': 'Detail level: Standard. Balance clarity with useful depth.',
    'detailed': 'Detail level: Detailed. Provide thorough, well-structured answers with relevant context and concrete next steps.',
  };

  static const Map<String, String> _toneGuidance = {
    'friendly & supportive': 'Tone: Friendly and supportive.',
    'direct & practical': 'Tone: Direct and practical; skip pleasantries and lead with the substance.',
    'warm & encouraging': 'Tone: Warm and encouraging; validate effort without being effusive.',
    'calm & clinical': 'Tone: Calm, measured, and clinical; stay factual and restrained.',
  };

  static List<String> _clean(Iterable<String> values) {
    final seen = <String>{};
    return values.map((value) => value.trim()).where((value) => value.isNotEmpty).where((value) => seen.add(value.toLowerCase())).toList(growable: false)
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  }
}
