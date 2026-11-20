import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../domain/collection_sort.dart';

part 'database.g.dart';

class Recipes extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text().withDefault(const Constant(''))();
  TextColumn get description => text().nullable()();
  IntColumn get servings => integer().nullable()();
  IntColumn get prepMinutes => integer().nullable()();
  IntColumn get cookMinutes => integer().nullable()();

  /// Set only when the user overrides the computed prep + cook total.
  IntColumn get totalMinutesOverride => integer().nullable()();
  TextColumn get notes => text().nullable()();
  TextColumn get source => text().nullable()();

  /// Bitmask of [Season] values; 0 means no season chosen.
  IntColumn get seasons => integer().withDefault(const Constant(0))();
  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();
  BoolColumn get isDraft => boolean().withDefault(const Constant(true))();

  /// How many times the recipe's page was opened, for sorting collections.
  IntColumn get openCount => integer().withDefault(const Constant(0))();

  /// When the recipe's page was last opened, in milliseconds since the
  /// epoch (dates are only stored to the second, too coarse to order
  /// recipes opened one after the other), for "Recently opened" on Home;
  /// null when never (or since the history was cleared).
  IntColumn get lastOpenedAt => integer().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  /// Random and stable, written to recipe files so a re-imported recipe
  /// can be recognized. The database fills it in on insert.
  TextColumn get uid => text()
      .unique()
      .withDefault(const CustomExpression('(lower(hex(randomblob(16))))'))();
}

class Ingredients extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get recipeId =>
      integer().references(Recipes, #id, onDelete: KeyAction.cascade)();

  /// Null for "to taste" ingredients, which are never scaled.
  RealColumn get quantity => real().nullable()();

  /// A [Unit.code], or null for a plain count without unit.
  TextColumn get unit => text().nullable()();
  TextColumn get name => text()();
  TextColumn get normalizedName => text()();
  TextColumn get note => text().nullable()();
  IntColumn get position => integer()();
}

class Steps extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get recipeId =>
      integer().references(Recipes, #id, onDelete: KeyAction.cascade)();
  TextColumn get body => text()();
  IntColumn get position => integer()();
}

/// Tools a recipe needs, such as "24 cm cake tin", in the recipe's order.
class RecipeTools extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get recipeId =>
      integer().references(Recipes, #id, onDelete: KeyAction.cascade)();
  TextColumn get name => text()();
  IntColumn get position => integer()();
}

class Photos extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get recipeId =>
      integer().references(Recipes, #id, onDelete: KeyAction.cascade)();

  /// Relative to [PhotoStorage.root], since the app directory can move on iOS.
  /// The photo at position 0 is the cover.
  TextColumn get path => text()();
  BoolColumn get isCover => boolean().withDefault(const Constant(false))();
  IntColumn get position => integer()();
}

class Tags extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().unique()();
}

class Collections extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().unique()();
  TextColumn get sortMode => textEnum<CollectionSort>()
      .withDefault(Constant(CollectionSort.manual.name))();

  /// The user's order of collections (Home, the collections page and
  /// everywhere they're listed). New ones get a smaller value, so they show
  /// first; positions can be negative.
  IntColumn get position => integer().withDefault(const Constant(0))();

  /// The color chosen by the user, as opaque ARGB (0xFFRRGGBB); null picks
  /// one from the id (`KitchenColors.collectionGlaze`).
  IntColumn get color => integer().nullable()();
}

class RecipeTags extends Table {
  IntColumn get recipeId =>
      integer().references(Recipes, #id, onDelete: KeyAction.cascade)();
  IntColumn get tagId =>
      integer().references(Tags, #id, onDelete: KeyAction.cascade)();

  @override
  Set<Column> get primaryKey => {recipeId, tagId};
}

class RecipeCollections extends Table {
  IntColumn get recipeId =>
      integer().references(Recipes, #id, onDelete: KeyAction.cascade)();
  IntColumn get collectionId =>
      integer().references(Collections, #id, onDelete: KeyAction.cascade)();

  /// Manual order within the collection, ascending. Recipes added later get
  /// a smaller value so they show at the top; values can be negative.
  IntColumn get position => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {recipeId, collectionId};
}

class ShoppingLists extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class ShoppingItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get listId =>
      integer().references(ShoppingLists, #id, onDelete: KeyAction.cascade)();
  TextColumn get name => text()();
  TextColumn get normalizedName => text()();
  RealColumn get quantity => real().nullable()();
  TextColumn get unit => text().nullable()();
  BoolColumn get isChecked => boolean().withDefault(const Constant(false))();
  IntColumn get sourceRecipeId => integer()
      .nullable()
      .references(Recipes, #id, onDelete: KeyAction.setNull)();
  IntColumn get position => integer()();
}

@DriftDatabase(
  tables: [
    Recipes,
    Ingredients,
    Steps,
    RecipeTools,
    Photos,
    Tags,
    Collections,
    RecipeTags,
    RecipeCollections,
    ShoppingLists,
    ShoppingItems,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
      : super(executor ?? driftDatabase(name: 'recipes'));

  @override
  int get schemaVersion => 7;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.addColumn(recipes, recipes.openCount);
            await m.addColumn(collections, collections.sortMode);
            await m.addColumn(recipeCollections, recipeCollections.position);
            // Only published recipes can be in a collection now.
            await customStatement(
                'DELETE FROM recipe_collections WHERE recipe_id IN '
                '(SELECT id FROM recipes WHERE is_draft = 1)');
            // Start the manual order alphabetically, as collections were
            // shown before.
            await customStatement(
                'UPDATE recipe_collections SET position = ('
                'SELECT COUNT(*) FROM recipe_collections o '
                'JOIN recipes r ON r.id = o.recipe_id '
                'WHERE o.collection_id = recipe_collections.collection_id '
                'AND r.title < (SELECT title FROM recipes '
                'WHERE id = recipe_collections.recipe_id) COLLATE NOCASE)');
          }
          if (from < 3) {
            // SQLite can't add a unique column with a non-constant default,
            // so the table is rebuilt; each row gets its own uid.
            // The rebuild uses today's table, so columns added to recipes
            // later are new here too.
            await m.alterTable(TableMigration(recipes,
                newColumns: [recipes.uid, recipes.lastOpenedAt]));
          }
          if (from < 4) {
            await m.addColumn(collections, collections.color);
          }
          if (from < 5) {
            await m.addColumn(collections, collections.position);
            // Keep the alphabetical order they were shown in so far.
            await customStatement(
                'UPDATE collections SET position = (SELECT COUNT(*) '
                'FROM collections o WHERE o.name < collections.name '
                'COLLATE NOCASE)');
          }
          if (from >= 3 && from < 6) {
            await m.addColumn(recipes, recipes.lastOpenedAt);
          }
          if (from < 7) {
            await m.createTable(recipeTools);
          }
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );
}
