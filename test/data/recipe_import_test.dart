import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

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

  setUp(() => tmp = Directory.systemTemp.createTempSync('import_test'));
  tearDown(() => tmp.deleteSync(recursive: true));

  /// A separate app install.
  _Device device(String name) {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    return _Device(
      db,
      PhotoStorage(Directory('${tmp.path}/$name/photos')),
      SettingsStorage(),
    );
  }

  const pesto = RecipeInput(title: 'Pesto', steps: ['Blend']);
  const carbonara = RecipeInput(title: 'Carbonara', steps: ['Mix']);

  test('a shared collection is recreated with its order and sort mode',
      () async {
    final friend = device('friend');
    final p = await friend.published(pesto);
    final c = await friend.published(carbonara);
    final pasta = await friend.collection('Pasta', [p, c]);
    await friend.collections.setSortMode(pasta, CollectionSort.mostOpened);
    await friend.collections.setColor(pasta, 0xFFB5482A);
    final file = await friend.shareCollection(pasta);

    final me = device('me');
    final preview = await me.importer.preview(file);
    expect(preview.recipes, 2);
    expect(preview.matching, 0);
    expect(preview.collections, ['Pasta']);
    expect(preview.existingCollections, 0);
    expect(preview.asksMode, isTrue);

    final result = await me.importer.run(file, ImportMode.merge);
    expect((result.added, result.updated, result.unchanged), (2, 0, 0));
    final [collection] = await me.db.select(me.db.collections).get();
    expect(collection.name, 'Pasta');
    expect(collection.sortMode, CollectionSort.mostOpened);
    expect(collection.color, 0xFFB5482A);
    expect(await me.collections.manualOrder(collection.id), result.recipeIds);
    expect(await me.titles(), ['Carbonara', 'Pesto']);
    for (final id in result.recipeIds) {
      expect((await me.recipes.getRecipe(id))!.recipe.isDraft, isFalse);
    }
  });

  group('importing a file again', () {
    late _Device me;
    late RecipeFile file;
    late int pasta;

    setUp(() async {
      me = device('me');
      final p = await me.published(pesto);
      final c = await me.published(carbonara);
      pasta = await me.collection('Pasta', [p, c]);
      file = await me.shareCollection(pasta);
      final preview = await me.importer.preview(file);
      expect(preview.matching, 2);
      expect(preview.existingCollections, 1);
    });

    test('duplicate adds copies and a renamed collection', () async {
      final result = await me.importer.run(file, ImportMode.duplicate);
      expect(result.added, 2);
      expect(await me.titles(),
          ['Carbonara', 'Carbonara', 'Pesto', 'Pesto']);
      final names = [
        for (final c in await me.db.select(me.db.collections).get()) c.name,
      ];
      expect(names, ['Pasta', 'Pasta (imported)']);
      final uids = (await me.db.select(me.db.recipes).get()).map((r) => r.uid);
      expect(uids.toSet(), hasLength(4));

      await me.importer.run(file, ImportMode.duplicate);
      expect(
        [for (final c in await me.db.select(me.db.collections).get()) c.name],
        ['Pasta', 'Pasta (imported)', 'Pasta (imported 2)'],
      );
    });

    test('merge and replace change nothing', () async {
      for (final mode in [ImportMode.merge, ImportMode.replace]) {
        final result = await me.importer.run(file, mode);
        expect(result.added, 0, reason: '$mode');
        expect(await me.titles(), ['Carbonara', 'Pesto']);
        expect(await me.db.select(me.db.collections).get(), hasLength(1));
        expect(await me.collections.manualOrder(pasta), hasLength(2));
      }
    });
  });

  group('a recipe edited on another phone', () {
    late _Device me;
    late _Device friend;
    late int myPesto;
    late int myCarbonara;
    late int myPasta;

    setUp(() async {
      me = device('me');
      myPesto = await me.published(pesto);
      myCarbonara = await me.published(carbonara);
      await me.recipes.setFavorite(myPesto, true);
      myPasta = await me.collection('Pasta', [myPesto]);

      // The friend got it from me, then changed it.
      friend = device('friend');
      final shared = await me.shareCollection(myPasta);
      final [theirPesto] =
          (await friend.importer.run(shared, ImportMode.merge)).recipeIds;
      await friend.recipes.save(
        theirPesto,
        const RecipeInput(title: 'Pesto', steps: ['Blend', 'Add cheese']),
      );
      final theirCarbonara = await friend.published(carbonara);
      final [theirPasta] = await friend.db.select(friend.db.collections).get();
      await friend.collections.add(theirPasta.id, [theirCarbonara]);
    });

    test('merge keeps both, marking the imported one', () async {
      final file = await friend.shareCollection(
          (await friend.db.select(friend.db.collections).getSingle()).id);
      final result = await me.importer
          .run(file, ImportMode.merge, copySuffix: 'importata');
      // Carbonara matches by title and is the same.
      expect((result.added, result.updated, result.unchanged), (1, 0, 1));
      expect(await me.titles(), ['Carbonara', 'Pesto', 'Pesto (importata)']);
      final mine = (await me.recipes.getRecipe(myPesto))!;
      expect(mine.steps.map((s) => s.body), ['Blend']);
      final copy = (await me.db.select(me.db.recipes).get())
          .firstWhere((r) => r.title == 'Pesto (importata)');
      // The new ones are added after mine.
      expect(await me.collections.manualOrder(myPasta),
          [myPesto, myCarbonara, copy.id]);
    });

    test('replace overwrites mine, keeping my favorite', () async {
      final file = await friend.shareCollection(
          (await friend.db.select(friend.db.collections).getSingle()).id);
      final result = await me.importer.run(file, ImportMode.replace);
      expect((result.added, result.updated), (0, 2));
      expect(await me.titles(), ['Carbonara', 'Pesto']);
      final mine = (await me.recipes.getRecipe(myPesto))!;
      expect(mine.steps.map((s) => s.body), ['Blend', 'Add cheese']);
      expect(mine.recipe.isFavorite, isTrue);
      // The friend's order: Carbonara was added on top.
      expect(await me.collections.manualOrder(myPasta),
          [myCarbonara, myPesto]);
    });
  });

  test('version 1 files match by title', () async {
    final me = device('me');
    final id = await me.published(pesto);
    final file = RecipeFile.decode(utf8.encode(
        '{"app": "rices_vibin", "version": 1, "kind": "recipes", '
        '"recipes": [{"title": "pesto!", "steps": ["Blend", "Serve"]}]}'));
    expect((await me.importer.preview(file)).matching, 1);
    await me.importer.run(file, ImportMode.replace);
    final d = (await me.recipes.getRecipe(id))!;
    expect(d.recipe.title, 'pesto!');
    expect(d.steps, hasLength(2));
  });

  test('library merge and duplicate keep what is here', () async {
    final old = device('old');
    final p = await old.published(pesto);
    await old.collection('Summer', [p]);
    final shopping = ShoppingRepository(old.db);
    final weekend = (await shopping.createList('Weekend'))!;
    await shopping.addItems(weekend, const [
      ShoppingItemInput('Basil', quantity: 50, unit: Unit.g),
    ]);
    await old.settings.setString('hemisphere', 'south');
    final backup = RecipeFile.decode(await old.backup.export());

    final me = device('me');
    final mine = await me.published(pesto);
    await me.collection('Summer', [mine]);
    final myShopping = ShoppingRepository(me.db);
    final myWeekend = (await myShopping.createList('weekend'))!;
    await myShopping.addItems(myWeekend, const [
      ShoppingItemInput('basil', quantity: 0.1, unit: Unit.kg),
    ]);
    await me.settings.setString('hemisphere', 'north');

    expect((await me.importer.preview(backup)).asksMode, isTrue);
    final merged = await me.importer.run(backup, ImportMode.merge);
    expect((merged.added, merged.unchanged), (0, 1));
    expect(await me.titles(), ['Pesto']);
    final [item] = await myShopping.watchItems(myWeekend).first;
    expect((item.quantity, item.unit), (150, 'g'));
    expect(await me.db.select(me.db.shoppingLists).get(), hasLength(1));
    expect(me.settings.getString('hemisphere'), 'north');

    await me.importer.run(backup, ImportMode.duplicate);
    expect(await me.titles(), ['Pesto', 'Pesto']);
    expect(
      [for (final l in await me.db.select(me.db.shoppingLists).get()) l.name],
      ['weekend', 'Weekend (imported)'],
    );
    expect(me.settings.getString('hemisphere'), 'north');
  });

  test('a broken file changes nothing', () async {
    final me = device('me');
    await me.published(pesto);
    final source = File('${tmp.path}/picked.jpg')..writeAsBytesSync([1]);
    final photo = await me.photos.import(source.path);
    await me.published(carbonara.withPhotos([photo]));
    final file = RecipeFile(RecipeFileKind.library, {
      'recipes': [
        {'title': 'New'},
      ],
      'shoppingLists': [
        {'name': 'x', 'items': 'not a list'},
      ],
    });
    for (final mode in ImportMode.values) {
      await expectLater(
        me.importer.run(file, mode),
        throwsA(isA<FormatException>()),
      );
    }
    expect(await me.titles(), ['Carbonara', 'Pesto']);
    expect(await me.photos.list(), [photo]);
  });
}

class _Device {
  _Device(this.db, this.photos, this.settings)
      : recipes = RecipeRepository(db, photos),
        collections = CollectionRepository(db),
        importer = RecipeImporter(db, photos, settings),
        backup = LibraryBackup(db, photos, settings);

  final AppDatabase db;
  final PhotoStorage photos;
  final SettingsStorage settings;
  final RecipeRepository recipes;
  final CollectionRepository collections;
  final RecipeImporter importer;
  final LibraryBackup backup;

  Future<int> published(RecipeInput input) async {
    final id = await recipes.save(null, input);
    await recipes.publish(id);
    return id;
  }

  /// A new collection with [ids], the first on top.
  Future<int> collection(String name, List<int> ids) async {
    final id = (await LabelRepository(db).create(LabelKind.collection, name))!;
    await collections.add(id, ids);
    return id;
  }

  Future<RecipeFile> shareCollection(int id) async {
    final Uint8List bytes =
        await RecipeFiles(recipes, collections, photos).export(
      await collections.manualOrder(id),
      collectionIds: [id],
    );
    return RecipeFile.decode(bytes);
  }

  Future<List<String>> titles() async => [
        for (final r in await (db.select(db.recipes)
              ..orderBy([(r) => OrderingTerm.asc(r.title)]))
            .get())
          r.title,
      ];
}
