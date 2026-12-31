import 'dart:io';

import 'package:drift/drift.dart' show OrderingTerm, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senja/data/collection_repository.dart';
import 'package:senja/data/database.dart';
import 'package:senja/data/label_repository.dart';
import 'package:senja/data/library_backup.dart';
import 'package:senja/data/photo_storage.dart';
import 'package:senja/data/recipe_file.dart';
import 'package:senja/data/recipe_import.dart';
import 'package:senja/data/recipe_repository.dart';
import 'package:senja/data/settings_storage.dart';
import 'package:senja/data/shopping_repository.dart';
import 'package:senja/domain/collection_sort.dart';
import 'package:senja/domain/recipe_input.dart';
import 'package:senja/domain/units.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Directory tmp;

  setUp(() => tmp = Directory.systemTemp.createTempSync('backup_test'));
  tearDown(() => tmp.deleteSync(recursive: true));

  /// A separate app install: its own database, photos and settings.
  ({
    AppDatabase db,
    PhotoStorage photos,
    SettingsStorage settings,
    RecipeRepository recipes,
    LibraryBackup backup,
    RecipeImporter importer,
  })
  device(String name) {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final photos = PhotoStorage(Directory('${tmp.path}/$name/photos'));
    final settings = SettingsStorage();
    return (
      db: db,
      photos: photos,
      settings: settings,
      recipes: RecipeRepository(db, photos),
      backup: LibraryBackup(db, photos, settings),
      importer: RecipeImporter(db, photos, settings),
    );
  }

  test('a restored library matches the exported one', () async {
    final old = device('old');
    final source = File('${tmp.path}/picked.jpg')..writeAsBytesSync([7, 8]);
    final photo = await old.photos.import(source.path);
    final pesto = await old.recipes.save(
      null,
      RecipeInput(
        title: 'Pesto',
        ingredients: const [
          IngredientInput(name: 'Basil', quantity: 50, unit: Unit.g),
        ],
        photos: [photo],
        tags: const ['Green'],
      ),
    );
    await old.recipes.publish(pesto);
    await old.recipes.setFavorite(pesto, true);
    await old.recipes.markOpened(pesto);
    await old.recipes.save(
      null,
      const RecipeInput(title: 'Idea', tags: ['Later']),
    );
    final labels = LabelRepository(old.db);
    await labels.create(LabelKind.tag, 'Unused');
    final summer = (await labels.create(LabelKind.collection, 'Summer'))!;
    await CollectionRepository(old.db).add(summer, [pesto]);
    await CollectionRepository(old.db)
        .setSortMode(summer, CollectionSort.mostOpened);
    await CollectionRepository(old.db).setColor(summer, 0xFF9C3D63);
    // Created later, so first, then moved after Summer.
    final winter = (await labels.create(LabelKind.collection, 'Winter'))!;
    await CollectionRepository(old.db).reorderCollections([summer, winter]);
    final shopping = ShoppingRepository(old.db);
    final list = (await shopping.createList('Weekend'))!;
    await shopping.addItems(list, [
      ShoppingItemInput(
        'Basil',
        quantity: 50,
        unit: Unit.g,
        sourceRecipeId: pesto,
      ),
      const ShoppingItemInput('Bread'),
    ]);
    final bread = (await shopping.watchItems(list).first).last;
    await shopping.setChecked(bread.id, true);
    await old.settings.setString('hemisphere', 'south');

    final bytes = await old.backup.export();
    expect(RecipeFile.decode(bytes).files, isNotEmpty);

    final fresh = device('new');
    // Whatever was on the new device is replaced.
    final gone = await fresh.recipes.save(
      null,
      const RecipeInput(title: 'Old stuff'),
    );
    await fresh.settings.setString('themeMode', 'dark');
    await fresh.settings.setBool(tutorialSeenKey, true);
    await fresh.importer.run(RecipeFile.decode(bytes), ImportMode.replace);

    final db = fresh.db;
    final recipes = await (db.select(
      db.recipes,
    )..orderBy([(r) => OrderingTerm.asc(r.title)])).get();
    expect(recipes.map((r) => r.title), ['Idea', 'Pesto']);
    expect(await fresh.recipes.getRecipe(gone), isNull);
    final p = (await fresh.recipes.getRecipe(
      recipes.firstWhere((r) => r.title == 'Pesto').id,
    ))!;
    expect(p.recipe.isDraft, isFalse);
    expect(p.recipe.uid, (await old.recipes.getRecipe(pesto))!.recipe.uid);
    expect(p.recipe.isFavorite, isTrue);
    expect(p.recipe.openCount, 1);
    expect(p.recipe.lastOpenedAt, isNotNull);
    expect(p.tags.map((t) => t.name), ['Green']);
    expect(p.ingredients.single.normalizedName, 'basil');
    expect(fresh.photos.file(p.photos.single.path).readAsBytesSync(), [7, 8]);
    final idea = recipes.firstWhere((r) => r.title == 'Idea');
    expect(idea.isDraft, isTrue);
    expect((await db.select(db.tags).get()).map((t) => t.name).toSet(), {
      'Green',
      'Later',
      'Unused',
    });

    expect(
        [for (final l in await LabelRepository(db)
            .watch(LabelKind.collection).first) l.name],
        ['Summer', 'Winter'],
        reason: 'the order is kept');
    final collection = await (db.select(db.collections)
          ..where((c) => c.name.equals('Summer')))
        .getSingle();
    expect(collection.sortMode, CollectionSort.mostOpened);
    expect(collection.color, 0xFF9C3D63);
    final contents = (await CollectionRepository(db)
        .watch(collection.id)
        .first)!;
    expect(contents.recipes.map((r) => r.recipe.id), [p.recipe.id]);

    final [restoredList] = await db.select(db.shoppingLists).get();
    expect(restoredList.name, 'Weekend');
    final items = await ShoppingRepository(db)
        .watchItems(restoredList.id)
        .first;
    expect(items.map((i) => (i.name, i.quantity, i.unit, i.isChecked)), [
      ('Basil', 50, 'g', false),
      ('Bread', null, null, true),
    ]);
    expect(items.first.sourceRecipeId, p.recipe.id);

    expect(fresh.settings.getString('hemisphere'), 'south');
    expect(fresh.settings.getString('themeMode'), isNull);
    expect(fresh.settings.getBool(tutorialSeenKey), isTrue,
        reason: 'an older backup does not bring the tutorial back');
  });
}
