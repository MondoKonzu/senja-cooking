import 'package:flutter_test/flutter_test.dart';
import 'package:senja/domain/recipe_filter.dart';
import 'package:senja/domain/season.dart';

void main() {
  SearchFields fields({
    String title = 'Pasta al pomodoro',
    List<String> ingredientKeys = const ['spaghett', 'pomodor'],
    List<String> tagNames = const ['Vegetarian'],
    Set<int> tagIds = const {1},
    Set<int> collectionIds = const {},
    int seasonMask = 0,
    int? totalMinutes = 25,
    bool isFavorite = false,
  }) =>
      SearchFields(
        title: title,
        ingredientKeys: ingredientKeys,
        tagNames: tagNames,
        tagIds: tagIds,
        collectionIds: collectionIds,
        seasonMask: seasonMask,
        totalMinutes: totalMinutes,
        isFavorite: isFavorite,
      );

  test('empty filter matches everything and is inactive', () {
    const f = RecipeFilter();
    expect(f.isActive, isFalse);
    expect(f.matches(fields()), isTrue);
  });

  test('query ignores case, accents and plurals', () {
    expect(const RecipeFilter(query: 'POMODORI').matches(fields()), isTrue);
    expect(const RecipeFilter(query: 'pomodòro').matches(fields()), isTrue);
    expect(const RecipeFilter(query: 'vegetar').matches(fields()), isTrue,
        reason: 'tags are searched, partial words too');
    expect(const RecipeFilter(query: 'spaghetti').matches(fields()), isTrue,
        reason: 'ingredients are searched');
  });

  test('every query word must match', () {
    expect(const RecipeFilter(query: 'pasta pomodoro').matches(fields()),
        isTrue);
    expect(const RecipeFilter(query: 'pasta basil').matches(fields()),
        isFalse);
  });

  test('tags must all be present', () {
    final f = fields(tagIds: {1, 2});
    expect(const RecipeFilter(tagIds: {1}).matches(f), isTrue);
    expect(const RecipeFilter(tagIds: {1, 2}).matches(f), isTrue);
    expect(const RecipeFilter(tagIds: {1, 3}).matches(f), isFalse);
  });

  test('collection', () {
    expect(const RecipeFilter(collectionId: 7)
        .matches(fields(collectionIds: {7})), isTrue);
    expect(const RecipeFilter(collectionId: 7).matches(fields()), isFalse);
  });

  test('season matches marked and all-year recipes only', () {
    const summer = RecipeFilter(season: Season.summer);
    expect(summer.matches(fields(seasonMask: Season.summer.bit)), isTrue);
    expect(summer.matches(fields(seasonMask: Season.allYearMask)), isTrue);
    expect(summer.matches(fields(seasonMask: Season.winter.bit)), isFalse);
    expect(summer.matches(fields(seasonMask: 0)), isFalse);
  });

  test('max time excludes unknown times', () {
    const quick = RecipeFilter(maxMinutes: 30);
    expect(quick.matches(fields(totalMinutes: 30)), isTrue);
    expect(quick.matches(fields(totalMinutes: 31)), isFalse);
    expect(quick.matches(fields(totalMinutes: null)), isFalse);
  });

  test('favorites only', () {
    const fav = RecipeFilter(favoritesOnly: true);
    expect(fav.matches(fields(isFavorite: true)), isTrue);
    expect(fav.matches(fields()), isFalse);
  });

  test('copyWith can clear nullable filters', () {
    const f = RecipeFilter(collectionId: 1, season: Season.winter, maxMinutes: 15);
    final cleared = f.copyWith(collectionId: null, season: null);
    expect(cleared.collectionId, isNull);
    expect(cleared.season, isNull);
    expect(cleared.maxMinutes, 15);
  });
}
