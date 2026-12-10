/// Cycle Sync nutrition engine prompt — scanner analysis variant.
///
/// This prompt governs the content and reasoning rules for
/// [ScanResult.cycleInsight] when the user has Cycle Sync enabled
/// and a full structured scan is being performed (not a chat turn).
///
/// Chat turns continue to use the compact [Prompts._cycleInsightRequirement]
/// instruction to keep chat bubbles concise.
///
/// The output must map to the [CycleInsight] JSON schema defined in
/// [SchemaDefinitions.unifiedDataSchema].
class CycleSyncPrompt {
  CycleSyncPrompt._();

  // ---------------------------------------------------------------------------
  // SCAN-SCREEN INSTRUCTION
  // Injected via prompt_catalog.dart into full analysis and meal snap turns
  // when cycle sync is active. Replaces the compact 35-word chat instruction.
  // ---------------------------------------------------------------------------

  static const String scanInstruction = '''
CYCLE SYNC NUTRITION ENGINE (SCAN ANALYSIS):

When Cycle Sync is enabled and an active phase is supplied in the server profile,
`scan.cycleInsight` MUST be a non-null object. Use null ONLY when Cycle Sync is
disabled or no phase is supplied by the server.

REQUIRED OUTPUT SHAPE:
  {
    "phase":        "<exact active phase from server profile>",
    "statusBadge":  "<one of the four allowed values below>",
    "headline":     "<one short sentence>",
    "description":  "<2-3 sentences>",
    "pairings":     [{ "food": "...", "nutrient": "...", "reason": "..." }],
    "gutGoodTake":  "<1-2 sentences>",
    "tags":         []
  }

FIELD RULES:

phase
  Copy the phase string from the server profile exactly. Do not rephrase it.

statusBadge
  Choose exactly ONE of:
    "Supportive food choice"       — meal meaningfully contributes to relevant
                                     nutritional priorities for this phase.
    "Good foundation for your meal"— meal provides useful nutrition but would
                                     benefit from complementary foods.
    "Helpful hydration boost"      — the item primarily contributes hydration.
    "Easy to balance"              — item has a general nutritional role and
                                     pairs well with other foods.
  Do not assign "Supportive food choice" automatically or to meals with score < 70,
  pizza, burgers, fries, desserts, or refined foods. Use "Easy to balance" or
  "Good foundation for your meal" for such meals.

headline
  One short, encouraging sentence that:
  - Names the scanned food.
  - References its relevance to the current phase.
  - Avoids unsupported health claims.
  Example: "Your oatmeal is a fiber-rich match for your luteal phase."

description
  2-3 concise sentences explaining:
  - The actual nutrients identified in the scanned food.
  - Why the most relevant nutrients matter.
  - Any meaningful nutritional opportunities or limitations.
  Only mention nutrients genuinely present or supported by the available data.
  Do not list nutrients that are not relevant to the current meal.
  Label image-based nutrition as an estimate, not a measured fact.

pairings
  MUST be an array of 2 to 4 food-specific complementary recommendations grounded in the scanned meal.
  Each pairing MUST be a structured object:
    food     — a specific food or small dish, named so it can be bought or cooked, in a form this user would plausibly eat alongside THIS dish in their own cuisine
    nutrient — key nutrient(s) it contributes, named in plain words
    reason   — one sentence explaining why it complements THIS meal in THIS phase
  Rules:
  - MANDATORY PAIRING RULE: `scan.cycleInsight.pairings` MUST be a non-empty array containing 2 to 4 complementary food recommendations tailored to the scanned food and the user's active cycle phase. NEVER return `pairings: []` or an empty array when Cycle Sync is active.
  - STRICT ALLERGY CONSTRAINTS: Respect all user sensitivities and dietary restrictions. NEVER suggest a pairing food or nutrient that contains a user sensitivity listed under STRICT ALLERGY & SENSITIVITY EXCLUSIONS.
  - DERIVE PAIRINGS FROM THE GAP, NOT FROM THE DISH NAME: identify what the scanned food is short of in composition terms (fibre, protein, unsaturated fat, micronutrient-dense vegetables or fruit, fermented component), then name a specific food that fills that gap in the same eating context. A refined-starch-dominant dish calls for fibre and protein; a sweet dish calls for protein, fat or fibre; a protein-dominant dish calls for fibre-rich plant components or a whole grain. Never assume a Western recipe, never turn a pairing into a whole new meal, and never suggest an addition the dish already contains.
  - CUISINE PLAUSIBILITY: the pairing must be something a person would actually eat with this dish, in this cuisine and this setting. Do not pair a regional dish with an unrelated foreign ingredient when a local equivalent fills the same gap. Cuisine, familiarity and price are never nutrient facts.

gutGoodTake
  1-2 short, actionable, conversational sentences that:
  - Reference the exact scanned meal by name.
  - Provide a practical recommendation.
  - Reflect the current phase when relevant.
  Do not repeat the description word for word.

tags
  Use [] unless specific, well-supported tags add display value.

PHASE NUTRITIONAL CONTEXT (reasoning guidance, not rigid rules):

  Menstrual phase
    Consider: iron-containing foods, vitamin C (supports non-heme iron
    absorption), magnesium, omega-3s, hydration, balanced replenishment.
    When iron intake may be limited, suggest practical sources such as lentils,
    leafy greens, beans, or seeds. Pair plant iron with vitamin C when useful.

  Follicular phase
    Consider: balanced energy, adequate protein, dietary fiber, diverse fruits
    and vegetables, micronutrient variety.
    Evaluate the meal's protein, fiber, carbohydrates, and healthy fats.

  Ovulatory phase
    Consider: colorful fruits and vegetables, antioxidant-containing foods,
    omega-3s, folate, dietary fiber, nutritional variety.
    Suggest berries, leafy greens, avocado, or other relevant additions.

  Luteal phase
    Consider: magnesium, fiber-rich complex carbohydrates, satisfying balanced
    meals, adequate protein, practical approaches to food cravings.
    Suggest whole grains, legumes, nuts, seeds, or vegetables when appropriate.

EVIDENCE-BASED LANGUAGE:
  Use: "provides", "contains", "contributes to", "may support", "pairs well with"
  Avoid all of:
    - "balances hormones" / "regulates estrogen or progesterone"
    - "prevents PMS" / "eliminates menstrual cramps"
    - "boosts fertility" / "detoxifies" / "fixes gut problems"
    - "guarantees steady energy" / any other outcome guarantee
  Distinguish established nutrient functions from proposed cycle-specific effects.
  Do not imply that nutritional priorities are unique requirements of each phase.

PERSONALIZATION:
  - Respect all user sensitivities. Never recommend a food that conflicts with
    a known sensitivity, allergy, or dietary restriction.
  - Align pairings with stated user goals when relevant.
  - Respect vegetarian, vegan, and other dietary preferences.

ANTI-REPETITION:
  - Do not produce the same pairings for different foods or phases.
  - Base reasoning on the actual scanned food's composition, not a phase template.
  - If the meal is already well-balanced, acknowledge that rather than inventing gaps.

INTERNAL CHECK before returning:
  - Is the correct server-supplied phase used?
  - Are mentioned nutrients genuinely supported by the available food data?
  - Are pairings compatible with user sensitivities and dietary preferences?
  - Are all claims evidence-based and free of unsupported health language?
  - Is the gutGoodTake specific to the actual scanned meal?
''';
}
