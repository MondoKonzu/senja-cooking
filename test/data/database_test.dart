import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senja/data/database.dart';
import 'package:senja/domain/collection_sort.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<int> addRecipe(String title) => db
      .into(db.recipes)
      .insert(RecipesCompanion.insert(title: Value(title)));

  test('new recipes are drafts by default', () async {
    final id = await addRecipe('Carbonara');
    final r = await (db.select(db.recipes)..where((t) => t.id.equals(id)))
        .getSingle();
    expect(r.isDraft, isTrue);
    expect(r.seasons, 0);
  });

  test('deleting a recipe cascades to its children', () async {
    final id = await addRecipe('Carbonara');
    await db.into(db.ingredients).insert(IngredientsCompanion.insert(
        recipeId: id, name: 'Eggs', normalizedName: 'egg', position: 0));
    await db.into(db.steps).insert(
        StepsCompanion.insert(recipeId: id, body: 'Boil water', position: 0));
    final tagId =
        await db.into(db.tags).insert(TagsCompanion.insert(name: 'quick'));
    await db
        .into(db.recipeTags)
        .insert(RecipeTagsCompanion.insert(recipeId: id, tagId: tagId));

    await (db.delete(db.recipes)..where((t) => t.id.equals(id))).go();

    expect(await db.select(db.ingredients).get(), isEmpty);
    expect(await db.select(db.steps).get(), isEmpty);
    expect(await db.select(db.recipeTags).get(), isEmpty);
    expect(await db.select(db.tags).get(), hasLength(1),
        reason: 'tags outlive recipes');
  });

  test('deleting a tag or collection never deletes recipes', () async {
    final id = await addRecipe('Panettone');
    final colId = await db
        .into(db.collections)
        .insert(CollectionsCompanion.insert(name: 'Christmas'));
    await db.into(db.recipeCollections).insert(
        RecipeCollectionsCompanion.insert(recipeId: id, collectionId: colId));

    await db.delete(db.collections).go();

    expect(await db.select(db.recipes).get(), hasLength(1));
    expect(await db.select(db.recipeCollections).get(), isEmpty);
  });

  test('shopping items keep existing when their recipe is deleted', () async {
    final id = await addRecipe('Pesto');
    final listId = await db
        .into(db.shoppingLists)
        .insert(ShoppingListsCompanion.insert(name: 'Weekend'));
    await db.into(db.shoppingItems).insert(ShoppingItemsCompanion.insert(
        listId: listId,
        name: 'Basil',
        normalizedName: 'basil',
        position: 0,
        sourceRecipeId: Value(id)));

    await (db.delete(db.recipes)..where((t) => t.id.equals(id))).go();

    final items = await db.select(db.shoppingItems).get();
    expect(items, hasLength(1));
    expect(items.single.sourceRecipeId, isNull);
  });

  test('migration from v1 keeps published collection links in title order',
      () async {
    final old = AppDatabase(NativeDatabase.memory(setup: (raw) {
      for (final sql in _v1Schema) {
        raw.execute(sql);
      }
      raw.execute('PRAGMA user_version = 1');
      raw.execute("INSERT INTO recipes (id, title, is_draft) VALUES "
          "(1, 'pesto', 0), (2, 'Carbonara', 0), (3, 'Draft', 1)");
      raw.execute("INSERT INTO collections (id, name) VALUES (1, 'Pasta')");
      raw.execute('INSERT INTO recipe_collections (recipe_id, collection_id) '
          'VALUES (1, 1), (2, 1), (3, 1)');
    }));
    addTearDown(old.close);

    final links = await (old.select(old.recipeCollections)
          ..orderBy([(l) => OrderingTerm.asc(l.position)]))
        .get();
    expect(links.map((l) => (l.recipeId, l.position)), [(2, 0), (1, 1)],
        reason: 'the draft is dropped, the rest ordered by title');
    final collection = await old.select(old.collections).getSingle();
    expect(collection.sortMode, CollectionSort.manual);
    expect(collection.color, isNull, reason: 'automatic until picked');
    final recipes = await old.select(old.recipes).get();
    expect(recipes.map((r) => r.openCount), [0, 0, 0]);
  });

  test('migration from v2 gives every recipe its own uid', () async {
    final old = AppDatabase(NativeDatabase.memory(setup: (raw) {
      for (final sql in _v2Schema) {
        raw.execute(sql);
      }
      raw.execute('PRAGMA user_version = 2');
      raw.execute("INSERT INTO recipes (id, title, is_draft, open_count) "
          "VALUES (1, 'Pesto', 0, 3), (2, 'Soup', 1, 0)");
      raw.execute("INSERT INTO ingredients (recipe_id, name, normalized_name, "
          "position) VALUES (1, 'Basil', 'basil', 0)");
      raw.execute("INSERT INTO collections (id, name) VALUES "
          "(1, 'soups'), (2, 'Pasta'), (3, 'baking')");
    }));
    addTearDown(old.close);

    final recipes = await old.select(old.recipes).get();
    expect(recipes.map((r) => (r.id, r.title, r.openCount)),
        [(1, 'Pesto', 3), (2, 'Soup', 0)]);
    expect(recipes.map((r) => r.uid).toSet(), hasLength(2));
    expect(recipes.first.uid, matches(RegExp(r'^[0-9a-f]{32}$')));
    expect(await old.select(old.ingredients).get(), hasLength(1));
    final collections = await (old.select(old.collections)
          ..orderBy([(c) => OrderingTerm.asc(c.position)]))
        .get();
    expect(collections.map((c) => (c.name, c.position)),
        [('baking', 0), ('Pasta', 1), ('soups', 2)],
        reason: 'the order starts alphabetical, as shown before');
    final id = await old
        .into(old.recipes)
        .insert(RecipesCompanion.insert(title: const Value('New')));
    final added = await (old.select(old.recipes)..where((r) => r.id.equals(id)))
        .getSingle();
    expect(recipes.map((r) => r.uid), isNot(contains(added.uid)));
  });

  test('migration from v5 adds an empty open history', () async {
    final old = AppDatabase(NativeDatabase.memory(setup: (raw) {
      raw.execute(_v5Recipes);
      raw.execute('PRAGMA user_version = 5');
      raw.execute("INSERT INTO recipes (id, title, is_draft, open_count, uid) "
          "VALUES (1, 'Pesto', 0, 3, 'abc')");
    }));
    addTearDown(old.close);

    final recipe = await old.select(old.recipes).getSingle();
    expect((recipe.title, recipe.openCount, recipe.uid), ('Pesto', 3, 'abc'));
    expect(recipe.lastOpenedAt, isNull);
  });

  test('migration from v6 adds an empty tools table', () async {
    final old = AppDatabase(NativeDatabase.memory(setup: (raw) {
      raw.execute(_v5Recipes);
      raw.execute('ALTER TABLE recipes ADD COLUMN last_opened_at INTEGER NULL');
      raw.execute('PRAGMA user_version = 6');
      raw.execute("INSERT INTO recipes (id, title, is_draft, uid) "
          "VALUES (1, 'Cake', 0, 'abc')");
    }));
    addTearDown(old.close);

    expect(await old.select(old.recipeTools).get(), isEmpty);
    await old.into(old.recipeTools).insert(
        RecipeToolsCompanion.insert(recipeId: 1, name: 'Tin', position: 0));
    await (old.delete(old.recipes)..where((r) => r.id.equals(1))).go();
    expect(await old.select(old.recipeTools).get(), isEmpty,
        reason: 'tools cascade on recipe delete');
  });

  test('new recipes get distinct uids', () async {
    await addRecipe('A');
    await addRecipe('B');
    final uids = (await db.select(db.recipes).get()).map((r) => r.uid);
    expect(uids.toSet(), hasLength(2));
  });
}

/// The recipes table, one child and collections, as schema version 2 created
/// them.
/// The recipes table as schema versions 3 to 5 created it.
const _v5Recipes =
    '''CREATE TABLE "recipes" ("id" INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, "title" TEXT NOT NULL DEFAULT '', "description" TEXT NULL, "servings" INTEGER NULL, "prep_minutes" INTEGER NULL, "cook_minutes" INTEGER NULL, "total_minutes_override" INTEGER NULL, "notes" TEXT NULL, "source" TEXT NULL, "seasons" INTEGER NOT NULL DEFAULT 0, "is_favorite" INTEGER NOT NULL DEFAULT 0 CHECK ("is_favorite" IN (0, 1)), "is_draft" INTEGER NOT NULL DEFAULT 1 CHECK ("is_draft" IN (0, 1)), "open_count" INTEGER NOT NULL DEFAULT 0, "created_at" INTEGER NOT NULL DEFAULT (CAST(strftime('%s', CURRENT_TIMESTAMP) AS INTEGER)), "updated_at" INTEGER NOT NULL DEFAULT (CAST(strftime('%s', CURRENT_TIMESTAMP) AS INTEGER)), "uid" TEXT NOT NULL UNIQUE DEFAULT (lower(hex(randomblob(16)))))''';

const _v2Schema = [
  '''CREATE TABLE "recipes" ("id" INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, "title" TEXT NOT NULL DEFAULT '', "description" TEXT NULL, "servings" INTEGER NULL, "prep_minutes" INTEGER NULL, "cook_minutes" INTEGER NULL, "total_minutes_override" INTEGER NULL, "notes" TEXT NULL, "source" TEXT NULL, "seasons" INTEGER NOT NULL DEFAULT 0, "is_favorite" INTEGER NOT NULL DEFAULT 0 CHECK ("is_favorite" IN (0, 1)), "is_draft" INTEGER NOT NULL DEFAULT 1 CHECK ("is_draft" IN (0, 1)), "open_count" INTEGER NOT NULL DEFAULT 0, "created_at" INTEGER NOT NULL DEFAULT (CAST(strftime('%s', CURRENT_TIMESTAMP) AS INTEGER)), "updated_at" INTEGER NOT NULL DEFAULT (CAST(strftime('%s', CURRENT_TIMESTAMP) AS INTEGER)))''',
  '''CREATE TABLE "ingredients" ("id" INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, "recipe_id" INTEGER NOT NULL REFERENCES recipes (id) ON DELETE CASCADE, "quantity" REAL NULL, "unit" TEXT NULL, "name" TEXT NOT NULL, "normalized_name" TEXT NOT NULL, "note" TEXT NULL, "position" INTEGER NOT NULL)''',
  '''CREATE TABLE "collections" ("id" INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, "name" TEXT NOT NULL UNIQUE, "sort_mode" TEXT NOT NULL DEFAULT 'manual')''',
];

/// The tables touched by the v2 migration, as schema version 1 created them.
const _v1Schema = [
  '''CREATE TABLE "recipes" ("id" INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, "title" TEXT NOT NULL DEFAULT '', "description" TEXT NULL, "servings" INTEGER NULL, "prep_minutes" INTEGER NULL, "cook_minutes" INTEGER NULL, "total_minutes_override" INTEGER NULL, "notes" TEXT NULL, "source" TEXT NULL, "seasons" INTEGER NOT NULL DEFAULT 0, "is_favorite" INTEGER NOT NULL DEFAULT 0 CHECK ("is_favorite" IN (0, 1)), "is_draft" INTEGER NOT NULL DEFAULT 1 CHECK ("is_draft" IN (0, 1)), "created_at" INTEGER NOT NULL DEFAULT (CAST(strftime('%s', CURRENT_TIMESTAMP) AS INTEGER)), "updated_at" INTEGER NOT NULL DEFAULT (CAST(strftime('%s', CURRENT_TIMESTAMP) AS INTEGER)))''',
  '''CREATE TABLE "collections" ("id" INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, "name" TEXT NOT NULL UNIQUE)''',
  '''CREATE TABLE "recipe_collections" ("recipe_id" INTEGER NOT NULL REFERENCES recipes (id) ON DELETE CASCADE, "collection_id" INTEGER NOT NULL REFERENCES collections (id) ON DELETE CASCADE, PRIMARY KEY ("recipe_id", "collection_id"))''',
];
