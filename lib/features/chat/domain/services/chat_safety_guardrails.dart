/// Removes standalone disclaimer paragraphs from assistant responses.
///
/// Medical safety guidance remains in the prompt; this keeps the repetitive
/// AI-not-a-doctor footer out of the user-facing chat response.
abstract final class ChatSafetyGuardrails {
  const ChatSafetyGuardrails._();

  static final RegExp _disclaimerHeading = RegExp(
    r'^\s*\*{0,2}Disclaimer:\*{0,2}',
    caseSensitive: false,
  );

  /// Returns [text] without paragraphs that start with "Disclaimer:".
  static String apply(String text) {
    final paragraphs = text.split(RegExp(r'\n\s*\n'));
    final kept = paragraphs
        .where((paragraph) => !_disclaimerHeading.hasMatch(paragraph))
        .toList();
    return kept.join('\n\n');
  }
}
