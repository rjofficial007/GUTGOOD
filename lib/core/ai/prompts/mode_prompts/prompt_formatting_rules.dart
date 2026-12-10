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
      '- STRICT DYNAMIC EMOJI RULE: Choose a DYNAMIC emoji that directly matches the specific food or item discussed (e.g. 🍓 for berries, 🥦 for broccoli, 🥗 for salad, 🍗 for chicken, 🐟 for fish, 🥣 for oats, 🍵 for tea, 💧 for hydration, 💪 for gym recovery). NEVER default to 🥑 or 🍳 unless avocado or eggs are the exact food item being discussed.';
  static const String noListsRule = '- NO numbered lists or bullet points. Use the "[Emoji] **Item**: Description" format.';
  static const String noPlaceholdersRule = '- STRICT RULE: NEVER output literal square brackets [] or template placeholders in your Markdown output.';

  /// Convenience bundle: the rules shared by mode prompts
  /// (spacing + single-emoji + dynamic-emoji + no placeholders).
  static const String sharedHeader = '$spacingRule\n$singleEmojiRule\n$dynamicEmojiRule\n$noPlaceholdersRule';

  /// Deterministic score benchmark guidelines for all food vision prompts.
  static const String deterministicScoreBenchmarks = '''
DETERMINISTIC SCORE BENCHMARKS: Calculate the GutGood score (0-100), NOVA group, and nutrient levels deterministically using standard single-serving benchmarks for ANY identified food, drink, snack, or meal across ALL global cuisines. The bulleted categories below represent UNIVERSAL CATEGORY PATTERNS that apply to EVERY food item in existence (examples in parentheses are non-exhaustive illustrations). On re-analysis or consecutive scans of the same or similar item, the GutGood score, NOVA group, and nutrient levels MUST remain 100% consistent with these category benchmark ranges:
   - Ultra-processed sugary sodas & energy drinks (ANY carbonated soft drink, energy drink, sweetened iced tea, fruit soda): NOVA 4, high added sugar, zero fiber/protein -> GutGood Score 10–20.
   - Ultra-processed candies, gummies & sweets (ANY commercial gummy, chewy candy, hard candy, marshmallow, jelly): NOVA 4, high sugar, synthetic dyes -> GutGood Score 15–25.
   - Ultra-processed spicy & heavily seasoned snacks (ANY spicy tortilla chip, extruded hot snack, seasoned crunchies): NOVA 4, high sodium, fat, artificial dyes/flavoring -> GutGood Score 25–35.
   - Ultra-processed chips, crackers & salty snacks (ANY potato chip, corn chip, cheese puff, pretzel, salted cracker): NOVA 4, high sodium, high fat -> GutGood Score 30–45.
   - Ultra-processed cookies, pastries & candy bars (ANY chocolate bar, packaged cookie, donut, packaged pastry, ice cream): NOVA 4, high sugar, saturated fat, emulsifiers -> GutGood Score 25–45.
   - Fast food & deep-fried meals (ANY commercial burger, french fries, nuggets, fried chicken, corn dog, deep-fried pastry): NOVA 4, high sodium, high fat -> GutGood Score 30–45.
   - Processed / restaurant cooked dishes & meals (ANY cooked pasta dish, curry, stew, paella, stir-fry, casserole, noodle bowl, pizza, sandwich): NOVA 2/3, moderate macro balance -> GutGood Score 60–75.
   - Whole / Unprocessed single foods & clean meals (ANY fresh fruit, raw or steamed vegetable, plain salad, grilled clean protein, grain bowl, plain water): NOVA 1, high fiber/protein, zero added sugar/additives -> GutGood Score 75–95.
   - UNIVERSAL APPLICABILITY MANDATE: For ANY food item not explicitly named above, classify it into its matching structural category above based on its NOVA level (1-4), sugar, sodium, fat, fiber, and additive profile, and assign its score strictly within that category's benchmark range.
''';
}
