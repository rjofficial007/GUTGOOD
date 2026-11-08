library;

import 'package:gutgood/core/utils/gut_score_utils.dart';

/// Post-processing for AI-authored narrative text before it is displayed or
/// persisted to chat.
///
/// Two rules, both driven by product reality rather than prompt obedience:
///
/// 1. **No bracket-wrapped emoji** (`[🫐]`). Models love decorating item
///    lines with them; prompts keep drifting back, so we strip them here,
///    once, universally.
/// 2. **The final scan rating is injected locally.** This keeps the chat line
///    synchronized with the score stored on the scan, whether that score came
///    from the food-photo model or the product scoring engine.
class NarrativeText {
  NarrativeText._();

  static final RegExp _existingRatingLine = RegExp(
    r'^[^\n]*GutGood Rating:[^\n]*(?:\n|$)',
    caseSensitive: false,
    multiLine: true,
  );
  static final RegExp _identificationLine = RegExp(
    r"^[^\n]*(?:I'm seeing|I’m seeing)[^\n]*$",
    caseSensitive: false,
    multiLine: true,
  );
  static final RegExp _inlineIdentificationAfterRating = RegExp(
    r"(GutGood Rating:[^\n]*?)(?:[ \t]*\n[ \t]*|[ \t]+)(I(?:'|’)m seeing\b)",
    caseSensitive: false,
  );
  static final RegExp _swapHeading = RegExp(
    r'(?:\*\*|__)?\s*Would I swap anything\?(?:\*\*|__)?',
    caseSensitive: false,
  );

  /// Matches whitespace + one or more emoji-ish codepoints (pictographs,
  /// ZWJ chains, variation selectors, skin tones) inside square brackets,
  /// e.g. `[🫐]`, `[🧇‍🥞]`.
  static final RegExp _emojiBrackets = RegExp(
    r'\[(?:[\u{1F000}-\u{1FAFF}\u{2600}-\u{27BF}\u{2B00}-\u{2BFF}\u{1F3FB}-\u{1F3FF}\u{200D}\u{FE0F}\s]+)\]\s*',
    unicode: true,
  );

  /// Removes bracket-wrapped emoji decorations and tidies the whitespace
  /// they leave behind. Standalone emoji (e.g. a greeting's 🥞) are kept —
  /// only the bracket form was flagged as noise.
  static String sanitize(String text) => text
      .replaceAll(_emojiBrackets, '')
      .replaceAll(RegExp(r'[ \t]{2,}'), ' ')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();

  /// Removes any model-authored rating line when this response does not have
  /// a supported score or the active intent is score-free.
  static String withoutRating(String text) =>
      sanitize(text).replaceAll(_existingRatingLine, '').trim();

  /// The canonical rating line — single source for the prose version of the
  /// deterministic engine score.
  static String ratingLine(int score) =>
      '**GutGood Rating: $score/100 — ${GutScoreBand.fromScore(score).label}**';

  /// Meal-photo rating used in chat narratives, matching the prompt's 0–100
  /// score format and the structured scan score shown elsewhere in the app.
  static String _mealRatingLine(int score) => '**GutGood Rating: $score/100**';

  static String _ensureSwapHeadingParagraph(String text) {
    final heading = _swapHeading.firstMatch(text);
    if (heading == null) return text;

    final before = text.substring(0, heading.start).trim();
    final after = text.substring(heading.end).trim();
    return <String>[
      if (before.isNotEmpty) before,
      '**Would I swap anything?**',
      if (after.isNotEmpty) after,
    ].join('\n\n');
  }

  /// Keeps the scan greeting and rating visually prominent even when the
  /// model omits Markdown emphasis in its response.
  static String emphasizeScanLead(String text) {
    // Ensure this section title has its own paragraph even when the model
    // joins it to the previous sentence or an older saved response lacks spacing.
    final swapFormattedText = _ensureSwapHeadingParagraph(text);

    // Markdown treats a single newline as a soft break, so an identification
    // that follows the rating on the same line can appear inline. Separate it
    // into its own paragraph for consistent chat rendering.
    final normalizedText = swapFormattedText.replaceAllMapped(
      _inlineIdentificationAfterRating,
      (match) => '${match.group(1)}\n\n${match.group(2)}',
    );
    final lines = normalizedText.split('\n');
    final ratingIndex = lines.indexWhere(
      (line) => line.contains('GutGood Rating:'),
    );
    if (ratingIndex == -1) return normalizedText;

    final greetingIndex = lines.indexWhere((line) => line.trim().isNotEmpty);
    if (greetingIndex == -1) return normalizedText;

    String bold(String line) {
      final trimmed = line.trim();
      if (trimmed.startsWith('**') && trimmed.endsWith('**')) return line;
      return line.replaceFirst(trimmed, '**$trimmed**');
    }

    lines[greetingIndex] = bold(lines[greetingIndex]);
    lines[ratingIndex] = bold(lines[ratingIndex]);
    return lines.join('\n');
  }

  /// Places the finalized scan rating after the greeting, replacing any
  /// model-authored rating and bolding only the food list in the identification line.
  static String injectRating(String text, int score) {
    final sanitized = withoutRating(text);
    final normalized = sanitized.replaceFirstMapped(_identificationLine, (
      match,
    ) {
      final line = match.group(0)!.replaceAll('**', '').trim();
      final identification = RegExp(
        r"^(?:Identification:\s*)?(I'm seeing|I’m seeing)\s*(.*)$",
        caseSensitive: false,
      ).firstMatch(line);
      if (identification == null) return match.group(0)!;

      final lead = identification.group(1)!;
      final items = identification
          .group(2)!
          .trim()
          .replaceFirst(RegExp(r'[.!?]+$'), '')
          .trim();
      if (items.isEmpty) return line;
      return '$lead **$items.**';
    });
    final lines = normalized.split('\n');
    final greetingIndex = lines.indexWhere((line) => line.trim().isNotEmpty);
    if (greetingIndex >= 0) {
      lines
        ..insert(greetingIndex + 1, '')
        ..insert(greetingIndex + 2, _mealRatingLine(score));
      return lines.join('\n');
    }
    return _mealRatingLine(score);
  }
}
