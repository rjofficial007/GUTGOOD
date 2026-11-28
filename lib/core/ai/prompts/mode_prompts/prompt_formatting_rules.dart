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
  static const String boldGreeting = '(STRICT RULE: Write a real personalized greeting string wrapped in double asterisks. NEVER output literal square brackets [] or placeholder text).';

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
}
