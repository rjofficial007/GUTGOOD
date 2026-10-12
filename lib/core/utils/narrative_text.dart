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

  static final RegExp _existingRatingLine = RegExp(r'^[^\n]*GutGood Rating:[^\n]*(?:\n|$)', caseSensitive: false, multiLine: true);
  static final RegExp _identificationLine = RegExp(r"^[^\n]*(?:I'm seeing|I’m seeing)[^\n]*$", caseSensitive: false, multiLine: true);

  /// Matches whitespace + one or more emoji-ish codepoints (pictographs,
  /// ZWJ chains, variation selectors, skin tones) inside square brackets,
  /// e.g. `[🫐]`, `[🧇‍🥞]`.
  static final RegExp _emojiBrackets = RegExp(r'\[(?:[\u{1F000}-\u{1FAFF}\u{2600}-\u{27BF}\u{2B00}-\u{2BFF}\u{1F3FB}-\u{1F3FF}\u{200D}\u{FE0F}\s]+)\]\s*', unicode: true);

  /// Removes bracket-wrapped emoji decorations and tidies the whitespace
  /// they leave behind. Standalone emoji (e.g. a greeting's 🥞) are kept —
  /// only the bracket form was flagged as noise.
  static String sanitize(String text) => text.replaceAll(_emojiBrackets, '').replaceAll(RegExp(r'[ \t]{2,}'), ' ').replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();

  /// The canonical rating line — single source for the prose version of the
  /// deterministic engine score.
  static String ratingLine(int score) => '**GutGood Rating: $score/100 — ${GutScoreBand.fromScore(score).label}**';

  /// Compact meal-photo rating used in chat narratives. Structured scan scores
  /// stay on the 0–100 scale; only this prose line is shown out of 10.
  static String _mealRatingLine(int score) => '**GutGood Rating: ${(score / 10).toStringAsFixed(1)}/10**';

  /// Keeps the scan greeting and rating visually prominent even when the
  /// model omits Markdown emphasis in its response.
  static String emphasizeScanLead(String text) {
    final lines = text.split('\n');
    final ratingIndex = lines.indexWhere((line) => line.contains('GutGood Rating:'));
    if (ratingIndex == -1) return text;

    final greetingIndex = lines.indexWhere((line) => line.trim().isNotEmpty);
    if (greetingIndex == -1) return text;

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
  /// model-authored rating and normalizing the complete identification line.
  static String injectRating(String text, int score) {
    final sanitized = sanitize(text).replaceAll(_existingRatingLine, '').trim();
    final normalized = sanitized.replaceFirstMapped(_identificationLine, (match) {
      final sentence = match.group(0)!.replaceAll('**', '').trim();
      return '**$sentence**';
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
