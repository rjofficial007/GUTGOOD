extension StringExtensions on String {
  /// Uppercases the first non-whitespace Unicode character, leaving the
  /// remaining text and leading whitespace unchanged.
  String capitalizeFirst() {
    final content = trimLeft();
    if (content.isEmpty) return this;

    final firstCharacter = String.fromCharCode(content.runes.first);
    final start = length - content.length;
    return replaceRange(start, start + firstCharacter.length, firstCharacter.toUpperCase());
  }

  bool get isValidEmail => RegExp(
    r"^[a-zA-Z0-9.!#$%&'*+/=?^_`{|}~-]+@[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(?:\.[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)*$",
  ).hasMatch(this);
}
