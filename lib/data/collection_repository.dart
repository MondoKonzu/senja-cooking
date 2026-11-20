import 'package:drift/drift.dart';

import '../domain/collection_sort.dart';
import 'database.dart';
import 'recipe_repository.dart';

/// A collection with its recipes, sorted by its [Collection.sortMode].
class CollectionContents {
  const CollectionContents(this.collection, this.recipes);

  final Collection collection;
  final List<RecipeSummary> recipes;
}

/// Collections work like playlists: recipes are added and removed here,
/// never through the recipe editor. Only published recipes can be added.
/// Creating, renaming and deleting collections is in [LabelRepository].
class CollectionRepository {
  CollectionRepository(this._db);

  final AppDatabase _db;

  /// Emits null once the collection is deleted.
  Stream<CollectionContents?> watch(int id) => _db
      .customSelect('SELECT 1', readsFrom: {
        _db.collections,
        _db.recipeCollections,
        _db.recipes,
        _db.photos,
      })
      .watch()
      .asyncMap((_) => _contents(id));

  /// Null when there is no such collection.
  Future<CollectionContents?> get(int id) => _contents(id);

  Future<CollectionContents?> _contents(int id) async {
    final collection = await (_db.select(_db.collections)
          ..where((c) => c.id.equals(id)))
        .getSingleOrNull();
    if (collection == null) return null;
    final r = _db.recipes;
    final links = _db.recipeCollections;
    final title = OrderingTerm.asc(r.title.collate(Collate.noCase));
    final query = _db.select(r).join([
      innerJoin(links, links.recipeId.equalsExp(r.id)),
      leftOuterJoin(_db.photos,
          _db.photos.recipeId.equalsExp(r.id) & _db.photos.isCover),
    ])
      ..where(links.collectionId.equals(id) & r.isDraft.equals(false))
      ..orderBy(switch (collection.sortMode) {
        CollectionSort.manual => [OrderingTerm.asc(links.position), title],
        CollectionSort.alphabetical => [title],
        CollectionSort.mostOpened => [OrderingTerm.desc(r.openCount), title],
      });
    return CollectionContents(collection, [
      for (final row in await query.get())
        RecipeSummary(
            row.readTable(r), row.readTableOrNull(_db.photos)?.path),
    ]);
  }

  /// Ids of the collection's published recipes in its manual order,
  /// whatever its sort mode.
  Future<List<int>> manualOrder(int id) async {
    final r = _db.recipes;
    final links = _db.recipeCollections;
    final query = _db.selectOnly(links).join([
      innerJoin(r, r.id.equalsExp(links.recipeId)),
    ])
      ..addColumns([links.recipeId])
      ..where(links.collectionId.equals(id) & r.isDraft.equals(false))
      ..orderBy([
        OrderingTerm.asc(links.position),
        OrderingTerm.asc(r.title.collate(Collate.noCase)),
      ]);
    return query.map((row) => row.read(links.recipeId)!).get();
  }

  /// Adds the recipes at the top of the collection's manual order, keeping
  /// their order. Drafts, recipes already in it and unknown ids are skipped.
  /// Returns how many were added.
  Future<int> add(int collectionId, List<int> recipeIds) =>
      _db.transaction(() async {
        final present = {
          for (final l in await (_db.select(_db.recipeCollections)
                ..where((l) => l.collectionId.equals(collectionId)))
              .get())
            l.recipeId: l.position,
        };
        final published = {
          for (final r in await (_db.select(_db.recipes)
                ..where((r) => r.id.isIn(recipeIds) & r.isDraft.equals(false)))
              .get())
            r.id,
        };
        final toAdd = [
          for (final id in recipeIds.toSet())
            if (published.contains(id) && !present.containsKey(id)) id,
        ];
        final top = present.values.fold(0, (a, b) => a < b ? a : b);
        await _db.batch((b) => b.insertAll(_db.recipeCollections, [
              for (final (i, id) in toAdd.indexed)
                RecipeCollectionsCompanion.insert(
                  recipeId: id,
                  collectionId: collectionId,
                  position: Value(top - toAdd.length + i),
                ),
            ]));
        return toAdd.length;
      });

  /// Removes the recipe from the collection and returns the link, for
  /// [restore]. Null if it wasn't in it.
  Future<RecipeCollection?> remove(int collectionId, int recipeId) =>
      _db.transaction(() async {
        final where = _db.select(_db.recipeCollections)
          ..where((l) =>
              l.collectionId.equals(collectionId) & l.recipeId.equals(recipeId));
        final link = await where.getSingleOrNull();
        if (link != null) await _db.delete(_db.recipeCollections).delete(link);
        return link;
      });

  /// Undoes [remove] at the same position, unless the recipe or the
  /// collection is gone or the recipe was added again meanwhile.
  Future<void> restore(RecipeCollection link) => _db
      .into(_db.recipeCollections)
      .insert(link, mode: InsertMode.insertOrIgnore);

  /// Stores [recipeIds] as the collection's manual order.
  Future<void> reorder(int collectionId, List<int> recipeIds) =>
      _db.batch((b) {
        for (final (i, id) in recipeIds.indexed) {
          b.update(
            _db.recipeCollections,
            RecipeCollectionsCompanion(position: Value(i)),
            where: (l) =>
                l.collectionId.equals(collectionId) & l.recipeId.equals(id),
          );
        }
      });

  /// Puts the collections in the order of [ids] (all of them, see
  /// `Collections.position`).
  Future<void> reorderCollections(List<int> ids) => _db.batch((b) {
        for (final (i, id) in ids.indexed) {
          b.update(
            _db.collections,
            CollectionsCompanion(position: Value(i)),
            where: (c) => c.id.equals(id),
          );
        }
      });

  /// [color] is opaque ARGB (0xFFRRGGBB); null goes back to automatic.
  Future<void> setColor(int collectionId, int? color) =>
      (_db.update(_db.collections)..where((c) => c.id.equals(collectionId)))
          .write(CollectionsCompanion(color: Value(color)));

  Future<void> setSortMode(int collectionId, CollectionSort mode) =>
      (_db.update(_db.collections)..where((c) => c.id.equals(collectionId)))
          .write(CollectionsCompanion(sortMode: Value(mode)));
}
