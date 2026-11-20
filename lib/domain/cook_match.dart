import 'normalize.dart';

/// Ingredients assumed to be at home, skipped by "What can I cook?" unless
/// the user turns that off. Matched by normalized name.
final Set<String> stapleKeys = {
  for (final name in [
    'salt', 'pepper', 'black pepper', 'water', 'oil', 'olive oil',
    'extra virgin olive oil', //
    'sale', 'sale fino', 'sale grosso', 'pepe', 'pepe nero', 'acqua', 'olio',
    "olio d'oliva", "olio extravergine d'oliva", 'olio extravergine di oliva',
    'olio evo',
  ])
    normalizeIngredientName(name),
};

bool isStaple(String key) => stapleKeys.contains(key);

/// Whether an ingredient the user has ([have]) covers one a recipe needs
/// ([needed]), both normalized: every word of [have] must be in [needed],
/// so "tomat" covers "cherry tomat" but not the other way round.
bool covers(String have, String needed) {
  if (have == needed) return true;
  final words = needed.split(' ').toSet();
  return have.split(' ').every(words.contains);
}

/// How well the user's ingredients cover one recipe.
class CookMatch<T> {
  const CookMatch(this.recipe, {required this.needed, required this.missing});

  final T recipe;

  /// Distinct ingredients the recipe needs, staples excluded if skipped.
  final int needed;

  /// Normalized names of the needed ingredients the user lacks, in recipe
  /// order.
  final List<String> missing;

  int get have => needed - missing.length;
}

/// Ranks [recipes] (each with its ingredients' normalized names, in order)
/// by how much of each [haveKeys] covers: fewest missing first, then most
/// covered, then input order. Recipes sharing nothing with [haveKeys] are
/// left out, as are those missing more than [maxMissing] (null: no limit).
List<CookMatch<T>> matchRecipes<T>(
  Iterable<(T, List<String>)> recipes,
  Set<String> haveKeys, {
  bool skipStaples = true,
  int? maxMissing,
}) {
  if (haveKeys.isEmpty) return [];
  final matches = <(int, CookMatch<T>)>[];
  for (final (index, (recipe, keys)) in recipes.indexed) {
    final needed = {
      for (final k in keys)
        if (!skipStaples || !isStaple(k)) k,
    };
    if (needed.isEmpty) continue;
    final missing = [
      for (final k in needed)
        if (!haveKeys.any((h) => covers(h, k))) k,
    ];
    if (missing.length == needed.length) continue;
    if (maxMissing != null && missing.length > maxMissing) continue;
    matches.add(
        (index, CookMatch(recipe, needed: needed.length, missing: missing)));
  }
  matches.sort((a, b) {
    final (ai, am) = a;
    final (bi, bm) = b;
    var c = am.missing.length.compareTo(bm.missing.length);
    if (c == 0) c = bm.have.compareTo(am.have);
    return c == 0 ? ai.compareTo(bi) : c;
  });
  return [for (final (_, m) in matches) m];
}

/// The "What can I cook?" picks: ingredients the user has, by normalized
/// name with the name to show, in the order they were added.
class CookSearch {
  const CookSearch({
    this.have = const {},
    this.skipStaples = true,
    this.maxMissing,
  });

  final Map<String, String> have;
  final bool skipStaples;

  /// Null: any number of missing ingredients.
  final int? maxMissing;

  /// Adds [name] unless an ingredient with the same normalized name is
  /// already there.
  CookSearch add(String name) {
    name = name.trim();
    final key = normalizeIngredientName(name);
    if (key.isEmpty || have.containsKey(key)) return this;
    return _copy(have: {...have, key: name});
  }

  CookSearch remove(String key) =>
      _copy(have: {...have}..remove(key));

  CookSearch withSkipStaples(bool skip) => _copy(skipStaples: skip);

  CookSearch withMaxMissing(int? max) =>
      CookSearch(have: have, skipStaples: skipStaples, maxMissing: max);

  CookSearch _copy({Map<String, String>? have, bool? skipStaples}) =>
      CookSearch(
        have: have ?? this.have,
        skipStaples: skipStaples ?? this.skipStaples,
        maxMissing: maxMissing,
      );
}
