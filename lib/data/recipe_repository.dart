import 'package:drift/drift.dart';

import '../domain/normalize.dart';
import '../domain/recipe_filter.dart';
import '../domain/recipe_input.dart';
import '../domain/season.dart';
import '../domain/units.dart';
import 'database.dart';
import 'photo_storage.dart';

/// A recipe together with its ordered children, tags and collections.
class RecipeDetails {
  const RecipeDetails({
    required this.recipe,
    required this.ingredients,
    required this.steps,
    required this.tools,
    required this.photos,
    required this.tags,
    required this.collections,
    required this.collectionLinks,
  });

  final Recipe recipe;
  final List<Ingredient> ingredients;
  final List<Step> steps;
  final List<RecipeTool> tools;

  /// The first one is the cover.
  final List<Photo> photos;

  /// Both sorted by name.
  final List<Tag> tags;
  final List<Collection> collections;

  /// With each link's position, so [RecipeRepository.restore] can put the
  /// recipe back where it was in every collection.
  final List<RecipeCollection> collectionLinks;

  Set<Season> get seasons => Season.fromMask(recipe.seasons);

  int? get totalMinutes => recipe.totalMinutes;

  RecipeInput toInput() => RecipeInput(
        title: recipe.title,
        description: recipe.description,
        servings: recipe.servings,
        prepMinutes: recipe.prepMinutes,
        cookMinutes: recipe.cookMinutes,
        totalMinutesOverride: recipe.totalMinutesOverride,
        notes: recipe.notes,
        source: recipe.source,
        ingredients: [
          for (final i in ingredients)
            IngredientInput(
              name: i.name,
              quantity: i.quantity,
              unit: Unit.fromCode(i.unit),
              note: i.note,
            ),
        ],
        steps: [for (final s in steps) s.body],
        tools: [for (final t in tools) t.name],
        photos: [for (final p in photos) p.path],
        tags: [for (final t in tags) t.name],
        seasons: seasons,
      );
}

/// What the recipe list shows: the recipe and its cover photo, if any.
class RecipeSummary {
  const RecipeSummary(this.recipe, this.coverPath);

  final Recipe recipe;
  final String? coverPath;
}

/// A published recipe as search and filters see it.
class RecipeSearchEntry {
  const RecipeSearchEntry(this.summary, this.fields, this.ingredients);

  final RecipeSummary summary;
  final SearchFields fields;

  /// In recipe order, for "What can I cook?".
  final List<Ingredient> ingredients;
}

extension RecipeTotal on Recipe {
  int? get totalMinutes => totalMinutesFor(
      prep: prepMinutes, cook: cookMinutes, override: totalMinutesOverride);
}

class RecipeRepository {
  RecipeRepository(this._db, this._photos);

  final AppDatabase _db;
  final PhotoStorage _photos;

  /// Published recipes by title, or drafts by most recently edited.
  Stream<List<RecipeSummary>> watchRecipes({required bool drafts}) =>
      _summaries(drafts: drafts).watch().map(_toSummaries);

  JoinedSelectStatement<HasResultSet, dynamic> _summaries(
      {required bool drafts}) {
    final r = _db.recipes;
    final query = _db.select(r).join([
      leftOuterJoin(_db.photos,
          _db.photos.recipeId.equalsExp(r.id) & _db.photos.isCover),
    ])
      ..where(r.isDraft.equals(drafts))
      ..orderBy([
        drafts
            ? OrderingTerm.desc(r.updatedAt)
            : OrderingTerm.asc(r.title.collate(Collate.noCase)),
      ]);
    return query;
  }

  List<RecipeSummary> _toSummaries(List<TypedResult> rows) => [
        for (final row in rows)
          RecipeSummary(row.readTable(_db.recipes),
              row.readTableOrNull(_db.photos)?.path),
      ];

  /// Published recipes by title, with what search and filters need.
  Stream<List<RecipeSearchEntry>> watchSearchIndex() => _db
      .customSelect('SELECT 1', readsFrom: _allTables)
      .watch()
      .asyncMap((_) => _searchIndex());

  Future<List<RecipeSearchEntry>> _searchIndex() async {
    final summaries = _toSummaries(await _summaries(drafts: false).get());
    // Loading everything and grouping in memory is fine for a personal
    // recipe collection, and keeps matching rules in Dart.
    final ingredients = <int, List<Ingredient>>{};
    final allIngredients = await (_db.select(_db.ingredients)
          ..orderBy([(i) => OrderingTerm.asc(i.position)]))
        .get();
    for (final i in allIngredients) {
      (ingredients[i.recipeId] ??= []).add(i);
    }
    final tagNames = {
      for (final t in await _db.select(_db.tags).get()) t.id: t.name,
    };
    final tags = <int, Set<int>>{};
    for (final link in await _db.select(_db.recipeTags).get()) {
      (tags[link.recipeId] ??= {}).add(link.tagId);
    }
    final collections = <int, Set<int>>{};
    for (final link in await _db.select(_db.recipeCollections).get()) {
      (collections[link.recipeId] ??= {}).add(link.collectionId);
    }
    return [
      for (final s in summaries)
        RecipeSearchEntry(
          s,
          SearchFields(
            title: s.recipe.title,
            ingredientKeys: [
              for (final i in ingredients[s.recipe.id] ?? const <Ingredient>[])
                i.normalizedName,
            ],
            tagNames: [for (final t in tags[s.recipe.id] ?? {}) tagNames[t]!],
            tagIds: tags[s.recipe.id] ?? const {},
            collectionIds: collections[s.recipe.id] ?? const {},
            seasonMask: s.recipe.seasons,
            totalMinutes: s.recipe.totalMinutes,
            isFavorite: s.recipe.isFavorite,
          ),
          ingredients[s.recipe.id] ?? const [],
        ),
    ];
  }

  Set<ResultSetImplementation<dynamic, dynamic>> get _allTables => {
        _db.recipes,
        _db.ingredients,
        _db.steps,
        _db.recipeTools,
        _db.photos,
        _db.tags,
        _db.collections,
        _db.recipeTags,
        _db.recipeCollections,
      };

  /// Re-emits whenever the recipe or its children change, and emits null
  /// once the recipe is deleted.
  Stream<RecipeDetails?> watchRecipe(int id) => _db
      .customSelect('SELECT 1', readsFrom: _allTables)
      .watch()
      .asyncMap((_) => getRecipe(id));

  Future<RecipeDetails?> getRecipe(int id) async {
    final r = await (_db.select(_db.recipes)..where((r) => r.id.equals(id)))
        .getSingleOrNull();
    if (r == null) return null;
    final tags = _db.select(_db.tags).join([
      innerJoin(_db.recipeTags, _db.recipeTags.tagId.equalsExp(_db.tags.id)),
    ])
      ..where(_db.recipeTags.recipeId.equals(id))
      ..orderBy([OrderingTerm.asc(_db.tags.name.collate(Collate.noCase))]);
    final collections = _db.select(_db.collections).join([
      innerJoin(_db.recipeCollections,
          _db.recipeCollections.collectionId.equalsExp(_db.collections.id)),
    ])
      ..where(_db.recipeCollections.recipeId.equals(id))
      ..orderBy(
          [OrderingTerm.asc(_db.collections.name.collate(Collate.noCase))]);
    final links = _db.select(_db.recipeCollections)
      ..where((l) => l.recipeId.equals(id));
    return RecipeDetails(
      recipe: r,
      ingredients: await _ingredients(id),
      steps: await _steps(id),
      tools: await _tools(id),
      photos: await _photoRows(id),
      tags: [for (final row in await tags.get()) row.readTable(_db.tags)],
      collections: [
        for (final row in await collections.get())
          row.readTable(_db.collections),
      ],
      collectionLinks: await links.get(),
    );
  }

  /// Inserts a new recipe when [id] is null, otherwise overwrites the
  /// existing one, replacing its ingredients, steps, tools, photos and
  /// tags.
  /// Returns the id. Tags are matched by name ignoring case and created when
  /// new. Photo files no longer used by the recipe are deleted afterwards,
  /// unless [keepOldPhotos] (when saving inside a transaction that may still
  /// roll back; see [deletePhotosIfUnused]). Draft status, collections and
  /// the open count are left unchanged; see [publish], [unpublish] and
  /// [CollectionRepository].
  Future<int> save(int? id, RecipeInput input,
      {bool keepOldPhotos = false}) async {
    final c = input.cleaned();
    final oldPhotos = id == null
        ? const <String>{}
        : {for (final p in await _photoRows(id)) p.path};
    final recipeId = await _db.transaction(() async {
      final companion = RecipesCompanion(
        title: Value(c.title),
        description: Value(c.description),
        servings: Value(c.servings),
        prepMinutes: Value(c.prepMinutes),
        cookMinutes: Value(c.cookMinutes),
        totalMinutesOverride: Value(c.totalMinutesOverride),
        notes: Value(c.notes),
        source: Value(c.source),
        seasons: Value(Season.toMask(c.seasons)),
        updatedAt: Value(DateTime.now()),
      );
      final recipeId = id ?? await _db.into(_db.recipes).insert(companion);
      if (id != null) {
        await (_db.update(_db.recipes)..where((r) => r.id.equals(id)))
            .write(companion);
        await _deleteChildRows(id);
      }
      final tagIds = [for (final name in c.tags) await _tagId(name)];
      await _db.batch((b) {
        b.insertAll(_db.ingredients, [
          for (final (pos, i) in c.ingredients.indexed)
            IngredientsCompanion.insert(
              recipeId: recipeId,
              name: i.name,
              normalizedName: normalizeIngredientName(i.name),
              quantity: Value(i.quantity),
              unit: Value(i.unit?.code),
              note: Value(i.note),
              position: pos,
            ),
        ]);
        b.insertAll(_db.steps, [
          for (final (pos, body) in c.steps.indexed)
            StepsCompanion.insert(
                recipeId: recipeId, body: body, position: pos),
        ]);
        b.insertAll(_db.recipeTools, [
          for (final (pos, name) in c.tools.indexed)
            RecipeToolsCompanion.insert(
                recipeId: recipeId, name: name, position: pos),
        ]);
        b.insertAll(_db.photos, [
          for (final (pos, path) in c.photos.indexed)
            PhotosCompanion.insert(
              recipeId: recipeId,
              path: path,
              isCover: Value(pos == 0),
              position: pos,
            ),
        ]);
        b.insertAll(_db.recipeTags, [
          for (final tagId in tagIds)
            RecipeTagsCompanion.insert(recipeId: recipeId, tagId: tagId),
        ]);
      });
      return recipeId;
    });
    if (!keepOldPhotos) {
      await _photos.delete(oldPhotos.difference(c.photos.toSet()));
    }
    return recipeId;
  }

  /// Removes the rows [save] rewrites. Collection links are left alone.
  Future<void> _deleteChildRows(int recipeId) async {
    await (_db.delete(_db.ingredients)
          ..where((i) => i.recipeId.equals(recipeId)))
        .go();
    await (_db.delete(_db.steps)..where((s) => s.recipeId.equals(recipeId)))
        .go();
    await (_db.delete(_db.recipeTools)
          ..where((t) => t.recipeId.equals(recipeId)))
        .go();
    await (_db.delete(_db.photos)..where((p) => p.recipeId.equals(recipeId)))
        .go();
    await (_db.delete(_db.recipeTags)
          ..where((t) => t.recipeId.equals(recipeId)))
        .go();
  }

  /// Turns a draft into a published recipe if it passes validation.
  /// Returns the problem otherwise and leaves the draft untouched.
  Future<PublishProblem?> publish(int id) async {
    final details = await getRecipe(id);
    if (details == null) throw StateError('Recipe $id not found');
    final problem = details.toInput().publishProblem;
    if (problem != null) return problem;
    await (_db.update(_db.recipes)..where((r) => r.id.equals(id))).write(
        RecipesCompanion(
            isDraft: const Value(false), updatedAt: Value(DateTime.now())));
    return null;
  }

  /// Moves a published recipe back to the drafts. Its collection links stay
  /// (collections only show published recipes), so publishing it again
  /// brings it back where it was.
  Future<void> unpublish(int id) =>
      (_db.update(_db.recipes)..where((r) => r.id.equals(id))).write(
          RecipesCompanion(
              isDraft: const Value(true), updatedAt: Value(DateTime.now())));

  Future<void> setFavorite(int id, bool isFavorite) =>
      (_db.update(_db.recipes)..where((r) => r.id.equals(id)))
          .write(RecipesCompanion(isFavorite: Value(isFavorite)));

  /// Counts a visit to the recipe's page. Leaves [Recipe.updatedAt] alone.
  /// Counts an opening and remembers when, for "Recently opened".
  Future<void> markOpened(int id) =>
      (_db.update(_db.recipes)..where((r) => r.id.equals(id))).write(
        RecipesCompanion.custom(
          openCount: _db.recipes.openCount + const Constant(1),
          lastOpenedAt: Variable(DateTime.now().millisecondsSinceEpoch),
        ),
      );

  /// Empties "Recently opened"; open counts stay.
  Future<void> clearRecentlyOpened() =>
      _db.update(_db.recipes).write(
        const RecipesCompanion(lastOpenedAt: Value(null)),
      );

  /// Deletes the recipe and returns what it was, for [restore]. Child rows
  /// (ingredients, steps, photos, tag and collection links) are removed by
  /// cascade. Photo files are kept so the delete can be undone: call
  /// [finishDelete] once it can't be anymore. If that never happens (e.g.
  /// the app is killed), [deleteUnusedPhotos] removes them at next start.
  Future<RecipeDetails?> delete(int id) async {
    final snapshot = await getRecipe(id);
    await (_db.delete(_db.recipes)..where((r) => r.id.equals(id))).go();
    return snapshot;
  }

  /// Undoes [delete], keeping the same ids and collection positions. Tags
  /// and collections deleted in the meantime are skipped.
  Future<void> restore(RecipeDetails d) => _db.transaction(() async {
        await _db.into(_db.recipes).insert(d.recipe);
        final tagIds = await _existing(_db.tags, _db.tags.id,
            d.tags.map((t) => t.id));
        final collectionIds = (await _existing(_db.collections,
                _db.collections.id, d.collectionLinks.map((l) => l.collectionId)))
            .toSet();
        await _db.batch((b) {
          b.insertAll(_db.ingredients, d.ingredients);
          b.insertAll(_db.steps, d.steps);
          b.insertAll(_db.recipeTools, d.tools);
          b.insertAll(_db.photos, d.photos);
          b.insertAll(_db.recipeTags, [
            for (final t in tagIds)
              RecipeTagsCompanion.insert(recipeId: d.recipe.id, tagId: t),
          ]);
          b.insertAll(_db.recipeCollections, [
            for (final l in d.collectionLinks)
              if (collectionIds.contains(l.collectionId)) l,
          ]);
        });
      });

  /// [delete] for several recipes at once, in one transaction. Returns the
  /// snapshots of the recipes that existed, for [restoreAll].
  Future<List<RecipeDetails>> deleteAll(Iterable<int> ids) =>
      _db.transaction(() async => [
            for (final id in ids.toSet())
              ?await delete(id),
          ]);

  /// Undoes [deleteAll].
  Future<void> restoreAll(List<RecipeDetails> snapshots) =>
      _db.transaction(() async {
        for (final d in snapshots) {
          await restore(d);
        }
      });

  /// Deletes the photo files of a deleted recipe, unless it was restored.
  Future<void> finishDelete(RecipeDetails d) =>
      deletePhotosIfUnused(d.photos.map((p) => p.path));

  /// Deletes the photo files among [paths] that no recipe refers to.
  Future<void> deletePhotosIfUnused(Iterable<String> paths) async {
    paths = paths.toSet().toList();
    if (paths.isEmpty) return;
    final stillUsed = {
      for (final p in await (_db.select(_db.photos)
            ..where((p) => p.path.isIn(paths)))
          .get())
        p.path,
    };
    await _photos.delete(paths.where((p) => !stillUsed.contains(p)));
  }

  Future<List<int>> _existing(
      TableInfo<Table, dynamic> table, Column<int> id, Iterable<int> ids) {
    if (ids.isEmpty) return Future.value(const []);
    return (_db.selectOnly(table)
          ..addColumns([id])
          ..where(id.isIn(ids)))
        .map((row) => row.read(id)!)
        .get();
  }

  /// Deletes photo files no recipe refers to, e.g. picked in an editor that
  /// was closed before saving. Run at startup, when no editor is open.
  Future<void> deleteUnusedPhotos() async {
    final used = {for (final p in await _db.select(_db.photos).get()) p.path};
    final stored = await _photos.list();
    await _photos.delete(stored.where((path) => !used.contains(path)));
  }

  /// The id of the tag called [name] (ignoring case), created if needed.
  Future<int> _tagId(String name) async {
    final existing = await (_db.select(_db.tags)
          ..where((t) => t.name.lower().equals(name.toLowerCase()))
          ..limit(1))
        .getSingleOrNull();
    return existing?.id ??
        await _db.into(_db.tags).insert(TagsCompanion.insert(name: name));
  }

  Future<List<Ingredient>> _ingredients(int recipeId) =>
      (_db.select(_db.ingredients)
            ..where((i) => i.recipeId.equals(recipeId))
            ..orderBy([(i) => OrderingTerm.asc(i.position)]))
          .get();

  Future<List<Photo>> _photoRows(int recipeId) => (_db.select(_db.photos)
        ..where((p) => p.recipeId.equals(recipeId))
        ..orderBy([(p) => OrderingTerm.asc(p.position)]))
      .get();

  Future<List<Step>> _steps(int recipeId) => (_db.select(_db.steps)
        ..where((s) => s.recipeId.equals(recipeId))
        ..orderBy([(s) => OrderingTerm.asc(s.position)]))
      .get();

  Future<List<RecipeTool>> _tools(int recipeId) =>
      (_db.select(_db.recipeTools)
            ..where((t) => t.recipeId.equals(recipeId))
            ..orderBy([(t) => OrderingTerm.asc(t.position)]))
          .get();
}
