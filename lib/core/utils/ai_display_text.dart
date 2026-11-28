/// Removes paired tag blocks and incomplete structured tags from display text.
String stripAiStructuredDataForDisplay(String text) {
  final openingTags = RegExp(r'\[([A-Za-z][A-Za-z0-9_-]*)\]');
  final output = StringBuffer();
  var sourceIndex = 0;

  for (final opening in openingTags.allMatches(text)) {
    if (opening.start < sourceIndex) continue;

    final tag = opening.group(1)!;
    final closingTag = RegExp('\\[/${RegExp.escape(tag)}\\]', caseSensitive: false);
    Match? closing;
    for (final candidate in closingTag.allMatches(text, opening.end)) {
      closing = candidate;
      break;
    }

    // Remove any paired tag block. Known tags and underscore-style tags are
    // also hidden when incomplete, which can happen while a response streams.
    final normalizedTag = tag.toUpperCase();
    final isUnclosedStructuredTag =
        closing == null &&
        (normalizedTag.contains('_') || const {'INTENT', 'SYMPTOM', 'MEAL', 'SCAN', 'SWAPS'}.contains(normalizedTag));
    if (closing == null && !isUnclosedStructuredTag) continue;

    var visibleEnd = opening.start;
    if (closing == null) {
      while (visibleEnd > sourceIndex && '# \n\r'.contains(text[visibleEnd - 1])) {
        visibleEnd--;
      }
    }
    output.write(text.substring(sourceIndex, visibleEnd));
    sourceIndex = closing?.end ?? text.length;
    if (closing == null) break;
  }

  if (sourceIndex < text.length) output.write(text.substring(sourceIndex));
  return output.toString().replaceAll(RegExp(r'\[/[A-Za-z][A-Za-z0-9_-]*\]'), '').trim();
}
