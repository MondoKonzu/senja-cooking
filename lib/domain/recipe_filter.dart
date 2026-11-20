import 'normalize.dart';
import 'season.dart';

/// What search and filters look at for one published recipe.
class SearchFields {
  SearchFields({
    required String title,
    required Iterable<String> ingredientKeys,
    required Iterable<String> tagNames,
    required this.tagIds,
    required this.collectionIds,
    required this.seasonMask,
    required this.totalMinutes,
    required this.isFavorite,
  }) : _text = [
          normalizeIngredientName(title),
          ...ingredientKeys,
          ...tagNames.map(normalizeIngredientName),
        ].join(' | ');

  /// Title, ingredients and tags as one normalized string, so search ignores
  /// case, accents and plurals the same way ingredient matching does.
  final String _text;
  final Set<int> tagIds;
  final Set<int> collectionIds;
  final int seasonMask;
  final int? totalMinutes;
  final bool isFavorite;
}

/// Search text plus filters. All conditions must hold.
class RecipeFilter {
  const RecipeFilter({
    this.query = '',
    this.tagIds = const {},
    this.collectionId,
    this.season,
    this.maxMinutes,
    this.favoritesOnly = false,
  });

  final String query;

  /// The recipe must have every one of these tags.
  final Set<int> tagIds;
  final int? collectionId;

  /// Recipes marked for this season or for all year. Recipes with no
  /// season set never match.
  final Season? season;

  /// Recipes without a known total time never match.
  final int? maxMinutes;
  final bool favoritesOnly;

  bool get isActive =>
      query.trim().isNotEmpty ||
      tagIds.isNotEmpty ||
      collectionId != null ||
      season != null ||
      maxMinutes != null ||
      favoritesOnly;

  RecipeFilter copyWith({
    String? query,
    Set<int>? tagIds,
    Object? collectionId = _keep,
    Object? season = _keep,
    Object? maxMinutes = _keep,
    bool? favoritesOnly,
  }) =>
      RecipeFilter(
        query: query ?? this.query,
        tagIds: tagIds ?? this.tagIds,
        collectionId: collectionId == _keep
            ? this.collectionId
            : collectionId as int?,
        season: season == _keep ? this.season : season as Season?,
        maxMinutes:
            maxMinutes == _keep ? this.maxMinutes : maxMinutes as int?,
        favoritesOnly: favoritesOnly ?? this.favoritesOnly,
      );

  bool matches(SearchFields f) {
    if (favoritesOnly && !f.isFavorite) return false;
    if (collectionId != null && !f.collectionIds.contains(collectionId)) {
      return false;
    }
    if (!f.tagIds.containsAll(tagIds)) return false;
    if (season != null && f.seasonMask & season!.bit == 0) return false;
    if (maxMinutes != null &&
        (f.totalMinutes == null || f.totalMinutes! > maxMinutes!)) {
      return false;
    }
    // Every word must appear somewhere, so typing more narrows the results.
    // Substring matching also finds words that are still being typed.
    final words = normalizeIngredientName(query).split(' ');
    return words.every((w) => w.isEmpty || f._text.contains(w));
  }
}

const _keep = Object();
