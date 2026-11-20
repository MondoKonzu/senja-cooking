import 'package:drift/drift.dart';

import 'database.dart';
import 'photo_storage.dart';
import 'recipe_file.dart';
import 'recipe_repository.dart';
import 'settings_storage.dart';

/// Manual export of everything in the app: recipes (drafts included) with
/// their photos, tags, collections, shopping lists and settings, as one
/// file in the [RecipeFile] format. [RecipeImporter] imports it back.
class LibraryBackup {
  LibraryBackup(this._db, this._photos, this._settings)
    : _recipes = RecipeRepository(_db, _photos);

  final AppDatabase _db;
  final PhotoStorage _photos;
  final SettingsStorage _settings;
  final RecipeRepository _recipes;

  Future<Uint8List> export() async {
    final files = <String, Uint8List>{};
    final recipes = <Map<String, Object?>>[];
    final index = <int, int>{}; // recipe id -> position in `recipes`
    final ids =
        await (_db.selectOnly(_db.recipes)
              ..addColumns([_db.recipes.id])
              ..orderBy([OrderingTerm.asc(_db.recipes.id)]))
            .map((row) => row.read(_db.recipes.id)!)
            .get();
    for (final id in ids) {
      final d = await _recipes.getRecipe(id);
      if (d == null) continue;
      index[id] = recipes.length;
      recipes.add(
        await RecipeEntry.write(d, photos: _photos, files: files, state: true),
      );
    }

    final tags = await (_db.select(
      _db.tags,
    )..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
    final collections = await (_db.select(
      _db.collections,
    )..orderBy([
        (c) => OrderingTerm.asc(c.position),
        (c) => OrderingTerm.asc(c.id),
      ])).get();
    final links = await (_db.select(
      _db.recipeCollections,
    )..orderBy([(l) => OrderingTerm.asc(l.position)])).get();
    final lists = await (_db.select(
      _db.shoppingLists,
    )..orderBy([(l) => OrderingTerm.asc(l.id)])).get();
    final items = await (_db.select(
      _db.shoppingItems,
    )..orderBy([(i) => OrderingTerm.asc(i.position)])).get();

    return RecipeFile(RecipeFileKind.library, {
      'recipes': recipes,
      'tags': [for (final t in tags) t.name],
      'collections': [
        for (final c in collections)
          FileCollection(c.name, c.sortMode, const [], c.color).write([
            for (final l in links)
              if (l.collectionId == c.id) ?index[l.recipeId],
          ]),
      ],
      'shoppingLists': [
        for (final list in lists)
          {
            'name': list.name,
            'createdAt': list.createdAt.toUtc().toIso8601String(),
            'items': [
              for (final i in items)
                if (i.listId == list.id)
                  {
                    'name': i.name,
                    'quantity': ?i.quantity,
                    'unit': ?i.unit,
                    'isChecked': i.isChecked,
                    'recipe': ?index[i.sourceRecipeId],
                  },
            ],
          },
      ],
      'settings': _settings.values,
    }, files).encode();
  }
}
