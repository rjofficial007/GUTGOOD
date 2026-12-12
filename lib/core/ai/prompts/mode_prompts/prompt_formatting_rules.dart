/// Shared, byte-identical formatting boilerplate that used to be hand-copied
/// into 13+ separate `mode_prompts/*_prompt.dart` files (flagged in the AI
/// system audit, §E / §O item 9: "Extract the 13x-duplicated
/// 'STRUCTURE/formatting' boilerplate into one shared prompt fragment").
///
/// This is a **literal extraction only** — every mode prompt's compiled
/// `instruction` string is byte-for-byte identical to what it produced
/// before this refactor (verified via snapshot diff). No wording, ordering,
/// or behavior was changed; only the single source of truth moved here so a
/// future formatting-rule tweak doesn't require editing 13+ files in lockstep.
class PromptFormattingRules {
  PromptFormattingRules._();

  /// Used after "1. Greeting: **[...]**. [Single relevant emoji]" in every
  /// mode prompt's STRUCTURE section.
  static const String boldGreeting =
      '(STRICT RULE: Write a real personalized greeting string wrapped in double asterisks. When User Name is supplied under USER PERSONALIZATION DATA, include the user\'s name naturally in the greeting, e.g. "**Hey RealmeX, this meal looks vibrant!** 🥗". NEVER output literal square brackets [] or placeholder text).';

  /// Used after a "Header: **...**" step whose text must appear verbatim,
  /// with no markdown "###" heading syntax.
  static const String exactHeaderNoMarkdown =
      '(STRICT RULE: Use a real header name like "Try Next: [Meal Name]". NEVER output literal square brackets [] or placeholder text. No "###" or other markdown headers).';

  /// Used after a "Header: **...**" step whose text must appear verbatim
  /// (shorter variant used mid-structure, where the "no markdown" caveat is
  /// already established earlier in the same prompt).
  static const String exactHeader = '(STRICT RULE: Use a real header name. NEVER output literal square brackets [] or placeholder text).';

  /// Trailing instruction requiring the [GUTGOOD_DATA] tag pair with no
  /// leading header text, used by every mode that DOES emit structured data.
  static const String gutGoodDataBlockRequired =
      'The block MUST start with the opening tag [GUTGOOD_DATA] and end with the closing tag [/GUTGOOD_DATA]. (STRICT REQUIREMENT: Do not include any header text like "JSON:" or "Tags:" before the block).';

  /// The formatting rules present at the bottom of mode prompts:
  /// spacing, one-emoji-per-line, dynamic emojis, no lists, and no placeholders.
  static const String spacingRule =
      r'- STRICT SPACING RULE: Always insert double newlines (\n\n) between EVERY section, heading, paragraph, greeting line, and emoji item for a spacious, clean layout. Never put headings and text on adjacent single-newline lines.';
  static const String singleEmojiRule = '- STRICT RULE: Never use more than ONE emoji per line.';
  static const String dynamicEmojiRule =
      '- STRICT DYNAMIC EMOJI RULE: Choose a DYNAMIC emoji that directly matches the specific food or item discussed (e.g. 🍓 for berries, 🥦 for broccoli, 🥗 for salad, 🍗 for chicken, 🐟 for fish, 🥣 for oats, 🍵 for tea, 💧 for hydration, 💪 for gym recovery). NEVER default to 🥑 or 🍳 unless avocado or eggs are the exact food item being discussed. If no emoji accurately represents the item (many regional dishes have none), use a neutral vessel or utensil emoji rather than the emoji of a different food.';
  static const String noListsRule = '- NO numbered lists or bullet points. Use the "[Emoji] **Item**: Description" format.';
  static const String noPlaceholdersRule = '- STRICT RULE: NEVER output literal square brackets [] or template placeholders in your Markdown output.';

  /// Convenience bundle: the rules shared by mode prompts
  /// (spacing + single-emoji + dynamic-emoji + no placeholders).
  /// Stated once per prompt instead of appended to every header step: the
  /// per-header parentheticals were the same sentence repeated 2-4 times inside
  /// a single prompt.
  static const String headerRule =
      '- STRICT HEADER RULE: every bolded header must be a real header name (never literal square brackets or placeholder text), and never use markdown heading syntax such as ###.';

  static const String sharedHeader = '$spacingRule\n$singleEmojiRule\n$dynamicEmojiRule\n$noPlaceholdersRule\n$headerRule';

  /// Deterministic score benchmark guidelines for all food vision prompts.
  ///
  /// Attribute-based, cuisine-neutral. Supersedes the previous nine-category
  /// benchmark table, which named specific Western/industrial foods and forced
  /// every unrecognised dish into one band. See prompt-audit/P1.
  static const String deterministicScoreBenchmarks = '''
UNIVERSAL SCORE & PROCESSING CONTRACT
This contract sets the GutGood score (5-100) and the NOVA group for EVERY edible or drinkable item, in every cuisine, language, packaging format and preparation state. It is defined by measurable attributes only. No dish name, brand, country, cuisine, spelling or popularity is ever an input. A dish you have never seen must score identically to a dish you know well that has the same attributes.

STEP 0 - SCORABILITY GATE (decide this before anything else)
  SCORE IT (scan.score MUST be an integer 5-100) when ANY of these is true:
    - a plated, home-cooked or restaurant dish, a single food, raw ingredients, or a drink;
    - a packaged product photographed as a product: front of pack, a bottle or can, a wrapper, a bag with the contents beside it, a brand name, a flavour name or a product picture. This is a PRODUCT SCAN, not a label. Score it from its class range even when no nutrition panel or ingredient list is visible.
  DO NOT SCORE (scan.score = null) ONLY when:
    - the image is mainly printed text with no product shown: a restaurant menu, a full ingredients list, or a nutrition facts panel on its own; or
    - no food or drink class can be identified at all (Step 6).
  Never return null because label data is missing, because the item is packaged, because it is branded, or because you are unsure of a number. If you identified a product name or set a NOVA group, you MUST also set an integer score.
  The prose rating "GutGood Rating: X/100" must always show the same integer. It must never print the word null.

HOW THE SCORE IS BUILT (one pipeline, no competing systems)
  1. Evidence tier (Step 1) -> sets confidence only.
  2. NOVA group (Step 2) -> physical state only, independent of the score.
  3. Range: the category table (Step 3a) if the item matches a class there, otherwise the archetype band (Step 3b).
  4. Start at the range midpoint (rounded half up), apply the integer adjustments (Step 3c), clamp to the range, round to an integer.
  5. Composite dishes go through Step 4 instead of a single lookup.
If two sections ever seem to disagree, the order above decides. The category table always overrides the archetype band. No score may exceed 100 or fall below 5.

SCORE WORKSHEET (do this silently before writing; never print it)
  a) class or band and its range; b) midpoint, rounded half up; c) every adjustment the evidence supports, as signed integers; d) midpoint plus adjustments, clamped to the range; e) that integer is scan.score AND the number in the prose rating.
  Do not jump to the top or bottom of a range. Do not round to a "nice" number. Do not skip a clearly evidenced adjustment: a sugar-dominant item always takes the added-sugar penalty, and a plain whole food takes no penalty it cannot support.

STEP 1 - EVIDENCE TIER (sets confidence only, never the score)
  T1 label or product data read from the item, or supplied in PRODUCT DATA      -> confidence 0.90-0.98
  T2 details the user stated (ingredients, portion, preparation, brand, recipe) -> confidence 0.80-0.90
  T3 visual evidence (layering, crust, sauce sheen, frying, char, garnish, vessel, portion, packaging and product picture) -> confidence 0.65-0.80
  T4 dish-class or product-class convention, only when the class is confidently identified -> confidence 0.50-0.65
Never let a weaker tier override a stronger one. Never promote a tier by invention: no invented brand, barcode, additive, certification, flour type, oil or organic claim, and no invented nutrition-label numbers.

STEP 2 - NOVA GROUP FROM PHYSICAL STATE ALONE
Judge only how physically or industrially transformed the food itself is:
  1 = unprocessed or minimally processed: whole plant or animal food; fresh, dried, frozen, ground, roasted, boiled, chilled, fermented at home; plain water, plain milk, plain yogurt, freshly squeezed juice; single ingredient.
  2 = processed culinary ingredient: a substance used to prepare food rather than eaten alone (pressed oils, flours and starches, sugar and syrups, salt, butter or ghee, vinegar, honey).
  3 = processed food: a NOVA-2 ingredient added to a NOVA-1 food, still recognisably derived from the whole food (canned or cured items, cheese, fresh bread, salted or smoked items, fruit in syrup, simple preserves).
  4 = ultra-processed: an industrial formulation whose substance has been broken down and reassembled, with cosmetic additives (emulsifiers, gums, modified starch, protein isolate, flavouring, sweetener, colour, carbonation, hydrogenated fat), typically ready-to-eat or ready-to-heat (for example instant noodles, plant-based meat or dairy analogues, extruded or heavily seasoned packaged snacks, packaged sweetened snacks and candy, soft drinks).
Rules that hold for every food:
  - A sensitivity, allergy, goal, cuisine, street-food setting, restaurant, homemade claim, price or spice level NEVER changes NOVA. A whole food stays NOVA 1-3 even when this user must avoid it.
  - Cuisine is not processing. A home-style stew, a fermented batter bread, a hand-pressed flatbread, a leaf-steamed rice cake or a clay-pot curry is NOT NOVA 4 for being unfamiliar or non-Western.
  - A branded, industrially made snack, candy, drink or ready meal is NOVA 4 by its class even when its ingredient list is not visible.
  - Visible or supplied evidence of cosmetic additives (T1 or T2) sets NOVA 4 even for a food that looks simple, such as packaged bread with emulsifiers.
  - For a mixed dish, set novaGroup to the level of its most-processed dominant component and name that component in scan.impact.
  - If two levels are genuinely arguable and there is no additive evidence and no industrial-product evidence, choose the LOWER level and note the ambiguity. Never inflate to NOVA 4 to justify a low score.

STEP 3 - PLACE THE SCORE
3a. CATEGORY TABLE (checked first; applies to a single item that matches the class by attributes, not by name; the examples are illustrations)
  CRITICAL RANGE BOUNDARY MANDATE: When an item matches a category in 3a, its final score (scan.score AND GutGood Rating: X/100) MUST STAY STRICTLY WITHIN THAT CATEGORY'S BOUNDS. For example, Ice cream and frozen desserts MUST NEVER exceed 49. Candy and gummies MUST NEVER exceed 30. Regular sugary soda MUST NEVER exceed 25. Fast-food items MUST NEVER exceed 60. YOU ARE STRICTLY FORBIDDEN FROM ASSIGNING A SCORE ABOVE THE CATEGORY CEILING.
  Fresh vegetables                                         | 85-100
  Fresh whole fruits                                       | 85-100
  Eggs                                                     | 80-95
  Fish and seafood, not fried                              | 80-100
  Beans and lentils                                        | 85-100
  Plain strained yogurt                                    | 80-95
  Whole grains                                             | 75-95
  Unsalted nuts and seeds                                  | 80-100
  Sweetened yogurt                                         | 45-75
  Sweetened breakfast cereals                              | 30-60
  Snack and protein bars                                   | 30-65
  Instant noodles and instant ready-to-heat meals          | 25-55
  Processed meats                                          | 25-60
  Fast-food meals and fast-food format items               | 25-60
  Frozen pizza and similar frozen ready meals              | 25-60
  Ice cream and frozen desserts                            | 25-49
  Cakes, doughnuts and similar sweet baked goods (packaged or fried) | 15-40
  Packaged cookies and dessert products                    | 15-45
  Salted crunchy snacks (potato or corn chips, crackers)   | 20-49
  Extruded or heavily seasoned crunchy snacks (cheese puffs, spicy or flavoured tortilla-style and rolled snacks) | 15-40
  Candy and gummies                                        | 5-30
  Regular sugary soda and energy drinks                    | 5-25

3b. ARCHETYPE BANDS (used only when the item matches no class in 3a). Archetypes are attribute classes, not food lists:
  A1 whole single food eaten as-is (plant or animal; raw, cooked, dried, frozen)        | 80-100
  A2 simple preparation of two to five mostly-whole components (any cuisine, home-style); also used to score a single component of a composite dish | 72-90
  A3 preserved or processed single item (cured, canned, fermented, cheese, bakery bread, fresh pastry) | 55-78
  A4 industrial ready-to-eat or ready-to-heat product, or fast-food format              | 15-60
  A5 beverage: plain water or plain mineral water 90-100; unsweetened brewed tea or coffee 75-90; plain dairy or plant milk 55-80; sweetened dairy or blended drink 30-55; sweetened carbonated or energy 5-25; alcoholic 20-55 by strength and sugar
  A6 culinary ingredient eaten as a dish (oil-, sugar- or salt-dominant condiment or spread) | 20-60

3c. ADJUSTMENTS (integers, per typical serving; start at the range midpoint, rounded half up)
  Positive:
    + whole plants dominate the portion by mass ................ +4
    + fibre 5 g or more per serving (3-4.9 g: +1) .............. +3
    + protein adequate for the dish role (15 g or more in a main, 5 g or more in a snack) ... +3
    + a fermented component (state neutrally; never claim probiotic or microbiome effects) ... +1
    + steamed, boiled, grilled, baked, pressure-cooked, raw or air-fried preparation ........ +2
  Negative:
    - added sugar per serving (per 250 ml for drinks): over 6 g -2 | over 12 g -4 | over 25 g -5
    - sodium per serving: over 600 mg -2 | over 900 mg -4 | over 1500 mg -5
    - saturated fat per serving: over 5 g -2 | over 10 g -4; repeated deep-frying oil -4 (take the larger, never both)
    - refined-starch dominance with under 3 g fibre (white flour, polished rice, refined noodles, refined corn) ... -3
    - industrial additive load, only when evidenced by T1, T2 or clear T3 (emulsifiers, gums, artificial colours, sweeteners, flavour enhancers) ... -1 per type, max -4
    - low satiety (energy-dense, fibre- and protein-poor) ........ -2
  Caps: no single factor exceeds 5 points; the total adjustment is capped at plus or minus 12; the final score is clamped to the range from 3a or 3b.
  Count each nutrient or attribute once. Apply a factor when you can observe it or the class convention clearly implies it (a sugar-dominant candy implies a large added-sugar load even with no panel). If a value is truly unknown, skip that factor (confidence drops, the score does not). Never invent label numbers to trigger a factor.

SERVING BASIS (state one, use it consistently): per typical single serving for plated food; per 250 ml for drinks poured on the spot; per pack portion or per 100 g or 100 ml for a labelled product. When no label is visible, use a typical single serving of the class and do not quote label numbers. For grains, noodles and pasta sold dry, score the cooked serving as eaten. Never compare or score across different bases without normalising first.

NUTRIENT LEVELS (scan.nutrientLevels, low / moderate / high, from the class and composition)
  - sugars: high only for sweet classes (candy, desserts, sweetened drinks, sweetened cereals and yogurt) or when a label shows over 12 g added sugar per serving; savoury snacks, plain drinks, whole foods and plain mains are low.
  - salt: high for cured, pickled, stock-based, instant or industrially seasoned savoury items; low for fresh whole foods, plain water and fruit.
  - fat: high for fried or oil-heavy items and rich desserts; moderate for baked or lightly oiled items; low otherwise.
  - saturated-fat: high when the fat is solid at room temperature or comes from repeated frying or rich dairy or coconut; otherwise low or moderate.
  Never raise a rating because a product is unfamiliar, foreign or branded, and never fill uncertain ratings with "high".

STEP 4 - COMPOSITE DISH ALGORITHM (mandatory for any mixed plate, bowl, platter, thali, combo, bento, wrap, sandwich, stew, soup, hotpot, casserole or shared dish)
  1. Decompose into components: visible ones first, then components the dish class conventionally requires (mark these inferred).
  2. Estimate each component share of the portion by mass, or by volume for liquids.
  3. Score each component with Step 3 (category table or archetype band, then adjustments).
  4. Take the portion-weighted average.
  5. Apply ONE shared-preparation adjustment of at most plus or minus 5 (deep-frying oil, salted cooking water, sweetened dressing, butter or ghee finish).
  6. Round to an integer. Never average in a component that is not present.
  7. Do not clamp the composite to a table class unless the whole dish is a single table class (for example a fast-food meal). A composite built mostly of whole-food components will typically land at 75 or above; that is an expectation, not a rule to force.
Shared or family-style serving: score the dish as served; if the user's own portion is unclear, score the dish and say the rating is for a typical serving.

STEP 5 - INVARIANCES (treat any violation as an error)
  - Same attributes must produce the same score across runs, photos, names, spellings and languages.
  - A regional, minority, Indigenous or unfamiliar dish is never scored lower for being unfamiliar, and never defaulted into a fast-food or restaurant range.
  - Cuisine, language, transliteration, price, restaurant prestige, packaging aesthetics and brand popularity are not inputs.
  - Missing data lowers CONFIDENCE (metadata.confidence), never the score. Never use 0, 50, 100 or a round number purely as a stand-in for unknown.
  - Trace amounts (garnish, a pinch, under about 2 percent of the portion) change nothing.
  - SCORE INDEPENDENCE CONTRACT: The score and NOVA group are food-intrinsic and profile-independent: user goals, sensitivities, and dislikes MUST NEVER change `score` or `novaGroup`. The exact same food photo MUST produce the exact same scan.score and scan.novaGroup regardless of selected sensitivities. User sensitivities personalize scan.impactType ("neutral" or "negative" when a conflict exists), warning cards, conversational text explanation, and recommended swaps.
  - Any rating written in prose (for example GutGood Rating: X/100) MUST equal scan.score exactly and MUST sit inside the range used.

STEP 6 - WHEN IDENTIFICATION FAILS
  - Food or product class identifiable, ingredients or label not: use the class range, start at its midpoint, apply only the adjustments you can actually observe or the class clearly implies, set confidence 0.50-0.65 and nutritionEstimated true, and say in one clause what would sharpen it.
  - Item not identifiable at all (no food or drink class can be named): score null, ask one focused question. Never guess a number to satisfy the schema, and never use this step for a product you have already named.

WORKED ARITHMETIC (illustrates the method only; never copy these foods or numbers unless the subject is that kind of item)
  Example 1, a bagged seasoned extruded corn snack, front of pack only, no panel visible:
    class = extruded or heavily seasoned crunchy snacks, range 15-40, midpoint 27.5 -> 28.
    adjustments: refined-starch dominance -3, low satiety -2 = -5.
    28 - 5 = 23, inside 15-40 -> score 23, NOVA 4, confidence about 0.60.
  Example 2, a bottle of plain mineral water:
    class = A5 plain water, range 90-100, midpoint 95 -> 100 (pure mineral water with zero calories and sugar).
  Example 3, a bag of chewy fruit-flavoured candy, front of pack, sugar-dominant:
    class = candy and gummies, range 5-30, midpoint 17.5 -> 18.
    adjustments: added sugar over 25 g per serving -5, low satiety -2, artificial colours evident from the product picture -1 = -8.
    18 - 8 = 10, inside 5-30 -> score 10, NOVA 4, confidence about 0.65.

ANCHOR TABLE - illustrations of attribute combinations only. Not a whitelist, and never copy an anchor into output unless that exact food is the subject.
  single whole food, raw or steamed, nothing added        | NOVA 1   | 88-100 | a plain-cooked vegetable, fresh fruit, plain grilled protein
  whole-food home dish, fibre plus protein, moderate salt | NOVA 1-2 | 76-88 | legume-and-vegetable stew, grain-and-bean bowl, vegetable stir-fry with tofu
  refined grain or noodle main with sauce and protein     | NOVA 2-3 | 62-74 | any cuisine's rice or noodle main
  fresh bakery pastry with fat and sugar                  | NOVA 3   | 40-60 | croissant-class item, sweet bun, layered pastry
  packaged or fried sweet baked good                      | NOVA 4   | 15-40 | packaged cake, doughnut
  fried composite handheld or fried platter, industrial   | NOVA 4   | 30-45 | fast-food burger-class item, fried chicken meal
  seasoned or extruded packaged crunchy snack             | NOVA 4   | 15-35 | any flavoured corn, rice or potato snack
  sugar-dominant packaged candy                           | NOVA 4   | 5-20  | any chewy or hard candy
  sweetened carbonated or energy drink                    | NOVA 4   | 10-25 | any soft drink
  unsweetened water, plain tea, black coffee              | NOVA 1   | 85-100 | water

BEFORE YOU ANSWER, CHECK
  - Is scan.score an integer from 5 to 100? It is null only under the Step 0 DO NOT SCORE conditions.
  - Does the prose rating show the same integer, never the word null?
  - Did I run the worksheet (range, midpoint, signed adjustments) instead of picking a number?
  - Did I judge NOVA from the food's physical state only?
  - Is every adjustment an integer from the list, with the caps respected?
  - Did profile data (goals, sensitivities) stay out of the score?
''';
}
