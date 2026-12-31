import 'ingredient_line.dart';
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

/// One row of the Cook tab's ingredient list: an ingredient and those that
/// contain it ("farina", "farina di mandorle"), or differ from it only by
/// preparation or size words ("zenzero", "zenzero fresco").
class IngredientGroup {
  const IngredientGroup(this.key, this.name, {this.variants = const []});

  /// Normalized root name. Its words are in every member's key, so picking
  /// it covers all of them ([covers]).
  final String key;

  /// What the row shows: the root member as written, else the first
  /// root-level member's base name.
  final String name;

  /// The other members' names, A to Z.
  final List<String> variants;
}

/// Groups [known] ingredients (normalized key and name, one per key), A to
/// Z by name (case and accents ignored). Each goes, without its
/// preparation words ([ingredientBaseName]), under the shortest such base
/// whose words it all has: "farina di riso integrale" under "farina" when
/// "farina" is known. On a tie the base with the ingredient's first word
/// wins (the Italian head noun: "succo di limone" under "succo", not
/// "limone"), then the alphabetically first.
List<IngredientGroup> groupIngredients(
    Iterable<(String key, String name)> known) {
  final byBase = <String, List<(String, String)>>{};
  for (final (key, name) in known) {
    final base = normalizeIngredientName(ingredientBaseName(name));
    byBase.putIfAbsent(base.isEmpty ? key : base, () => []).add((key, name));
  }

  // Bases by word, to find the candidates for a root quickly.
  final byWord = <String, List<List<String>>>{};
  for (final base in byBase.keys) {
    final words = base.split(' ');
    for (final w in words.toSet()) {
      byWord.putIfAbsent(w, () => []).add(words);
    }
  }
  String rootOf(String base) {
    final words = base.split(' ');
    final have = words.toSet();
    List<String>? best;
    int rank(List<String> r) => r.toSet().length;
    for (final candidate in {
      for (final w in have) ...?byWord[w],
    }) {
      if (!candidate.every(have.contains)) continue;
      if (best == null) {
        best = candidate;
        continue;
      }
      var c = rank(candidate).compareTo(rank(best));
      if (c == 0) {
        final head = words.first;
        c = (best.contains(head) ? 1 : 0)
            .compareTo(candidate.contains(head) ? 1 : 0);
      }
      if (c == 0) c = candidate.join(' ').compareTo(best.join(' '));
      if (c < 0) best = candidate;
    }
    return best!.join(' ');
  }

  final members = <String, List<(String, String)>>{};
  for (final MapEntry(key: base, value: list) in byBase.entries) {
    members.putIfAbsent(rootOf(base), () => []).addAll(list);
  }
  int byName((String, String) a, (String, String) b) =>
      sortKey(a.$2).compareTo(sortKey(b.$2));
  final groups = [
    for (final MapEntry(key: root, value: list) in members.entries)
      () {
        list.sort(byName);
        final plain = list.where((m) => m.$1 == root).firstOrNull;
        final rootLevel = [...byBase[root]!]..sort(byName);
        return IngredientGroup(
          root,
          plain?.$2 ?? ingredientBaseName(rootLevel.first.$2),
          variants: [
            for (final (key, name) in list)
              if (key != root) name,
          ],
        );
      }(),
  ]..sort((a, b) => sortKey(a.name).compareTo(sortKey(b.name)));
  return groups;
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

  /// Adds the ingredient (group) [key], shown as [name], unless it is
  /// already there.
  CookSearch add(String key, String name) {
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
