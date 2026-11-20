/// Normalizes an ingredient name into a matching key, so that e.g.
/// "Tomatoes", "tomato" and "Pomodori" / "pomodoro" compare equal.
///
/// The key is only meant for comparison and is never shown to the user.
/// Steps: lowercase, strip accents, drop punctuation, collapse whitespace,
/// then reduce each word to a rough singular stem (English and Italian).
String normalizeIngredientName(String name) {
  final cleaned = _stripAccents(name.toLowerCase())
      .replaceAll(RegExp(r"[^a-z0-9\s]"), ' ')
      .trim()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .map(_stem);
  return cleaned.join(' ');
}

/// The key under which two recipe titles count as the same when importing:
/// case, accents, punctuation and spacing ignored, but no stemming, so
/// "Pasta e fagioli" and "pasta e fagioli!" match and "Pasta" and "Paste"
/// don't.
String titleKey(String title) => _stripAccents(title.toLowerCase())
    .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
    .trim()
    .split(RegExp(r'\s+'))
    .join(' ');

/// Orders names alphabetically for people: case and accents ignored, so
/// "Àlbicocche" sorts with "albicocche" (no stemming, unlike
/// [normalizeIngredientName]).
String sortKey(String name) => _stripAccents(name.toLowerCase().trim());

const _accents = {
  'à': 'a', 'á': 'a', 'â': 'a', 'ä': 'a', 'ã': 'a', 'å': 'a',
  'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e',
  'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i',
  'ò': 'o', 'ó': 'o', 'ô': 'o', 'ö': 'o', 'õ': 'o',
  'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u',
  'ç': 'c', 'ñ': 'n',
};

String _stripAccents(String s) {
  final buffer = StringBuffer();
  for (final rune in s.runes) {
    final ch = String.fromCharCode(rune);
    buffer.write(_accents[ch] ?? ch);
  }
  return buffer.toString();
}

String _stem(String word) {
  if (word.length <= 3 || RegExp(r'^\d+$').hasMatch(word)) return word;
  var w = word;
  // English plurals.
  if (w.endsWith('ies') && w.length > 4) {
    w = '${w.substring(0, w.length - 3)}y';
  } else if (RegExp(r'(oes|ches|shes|xes|sses)$').hasMatch(w)) {
    w = w.substring(0, w.length - 2);
  } else if (w.endsWith('s') && !w.endsWith('ss')) {
    w = w.substring(0, w.length - 1);
  }
  // Italian singular/plural differ only in the final vowel
  // (pomodoro/pomodori, patata/patate, uovo/uova), so drop it.
  // Applied to English too, which keeps both sides consistent
  // (tomato -> tomat, tomatoes -> tomato -> tomat).
  if (w.length > 3 && RegExp(r'[aeiouy]$').hasMatch(w)) {
    w = w.substring(0, w.length - 1);
  }
  return w;
}
