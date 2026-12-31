import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:senja/data/collection_repository.dart';
import 'package:senja/data/database.dart';
import 'package:senja/data/label_repository.dart';
import 'package:senja/data/photo_storage.dart';
import 'package:senja/data/recipe_file.dart';
import 'package:senja/data/recipe_import.dart';
import 'package:senja/data/recipe_repository.dart';
import 'package:senja/data/settings_storage.dart';
import 'package:senja/domain/collection_sort.dart';
import 'package:senja/domain/recipe_input.dart';
import 'package:senja/domain/season.dart';
import 'package:senja/domain/units.dart';

void main() {
  late AppDatabase db;
  late RecipeRepository repo;
  late RecipeFiles files;
  late RecipeImporter importer;
  late Directory tmp;
  late PhotoStorage photos;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    tmp = Directory.systemTemp.createTempSync('recipe_file_test');
    photos = PhotoStorage(Directory('${tmp.path}/photos'));
    repo = RecipeRepository(db, photos);
    files = RecipeFiles(repo, CollectionRepository(db), photos);
    importer = RecipeImporter(db, photos, SettingsStorage());
  });
  tearDown(() async {
    await db.close();
    tmp.deleteSync(recursive: true);
  });

  /// Imports into the same app, as new copies.
  Future<List<int>> import(Uint8List bytes) async => (await importer.run(
        RecipeFile.decode(bytes),
        ImportMode.duplicate,
      ))
          .recipeIds;

  Future<int> published(RecipeInput input) async {
    final id = await repo.save(null, input);
    await repo.publish(id);
    return id;
  }

  const carbonara = RecipeInput(
    title: 'Carbonara',
    description: 'Roman classic',
    servings: 4,
    prepMinutes: 10,
    cookMinutes: 15,
    totalMinutesOverride: 30,
    notes: 'No cream',
    source: 'Nonna',
    ingredients: [
      IngredientInput(name: 'Spaghetti', quantity: 320, unit: Unit.g),
      IngredientInput(name: 'Eggs', quantity: 4),
      IngredientInput(name: 'Pepper', note: 'freshly ground'),
    ],
    steps: ['Boil the pasta', 'Mix eggs and cheese'],
    tools: ['Large pot'],
    tags: ['Pasta', 'Quick'],
    seasons: {Season.autumn, Season.winter},
  );

  test('shared recipes import published with the same content', () async {
    final id = await published(carbonara);
    await repo.setFavorite(id, true);
    final bytes = await files.export([id]);
    expect(bytes.sublist(0, 5), utf8.encode('RCEXP'));

    final [copy] = await import(bytes);
    final d = (await repo.getRecipe(copy))!;
    expect(d.recipe.isDraft, isFalse);
    expect(d.recipe.uid, isNot((await repo.getRecipe(id))!.recipe.uid),
        reason: 'a copy in the same app gets its own uid');
    expect(d.recipe.isFavorite, isFalse);
    expect(d.recipe.title, 'Carbonara');
    expect(d.recipe.description, 'Roman classic');
    expect(d.recipe.servings, 4);
    expect(d.totalMinutes, 30);
    expect(d.recipe.notes, 'No cream');
    expect(d.recipe.source, 'Nonna');
    expect(d.seasons, {Season.autumn, Season.winter});
    expect(d.tags.map((t) => t.name), ['Pasta', 'Quick']);
    expect(d.ingredients.map((i) => (i.name, i.quantity, i.unit, i.note)), [
      ('Spaghetti', 320, 'g', null),
      ('Eggs', 4, null, null),
      ('Pepper', null, null, 'freshly ground'),
    ]);
    expect(d.ingredients[1].normalizedName, 'egg');
    expect(d.steps.map((s) => s.body), carbonara.steps);
    expect(d.tools.map((t) => t.name), carbonara.tools);
  });

  test('drafts are never exported', () async {
    final draft = await repo.save(null, carbonara);
    final pub = await published(
      const RecipeInput(title: 'Pesto', steps: ['Blend']),
    );
    final file = RecipeFile.decode(
      await files.export([draft, pub]),
    );
    expect(file.recipes.map((r) => r['title']), ['Pesto']);
  });

  test('photos are always included', () async {
    final source = File('${tmp.path}/picked.jpg')..writeAsBytesSync([1, 2, 3]);
    final photo = await photos.import(source.path);
    final id = await published(carbonara.withPhotos([photo]));

    final bytes = await files.export([id]);
    expect(bytes.sublist(0, 2), isNot(utf8.encode('PK')),
        reason: 'not a zip that other apps would unpack');
    final [copy] = await import(bytes);
    final d = (await repo.getRecipe(copy))!;
    expect(d.photos, hasLength(1));
    expect(d.photos.single.path, isNot(photo));
    expect(photos.file(d.photos.single.path).readAsBytesSync(), [1, 2, 3]);
  });

  test('a QR code export leaves the photos out', () async {
    final source = File('${tmp.path}/picked.jpg')..writeAsBytesSync([1, 2, 3]);
    final photo = await photos.import(source.path);
    final id = await published(carbonara.withPhotos([photo]));

    final bytes = await files.export([id], photos: PhotoExport.none);
    final file = RecipeFile.decode(bytes);
    expect(file.files, isEmpty);
    expect(file.recipes.single.containsKey('photos'), isFalse);
    expect(bytes.length, lessThan(1200), reason: 'fits in a QR code');
    final [copy] = await import(bytes);
    final d = (await repo.getRecipe(copy))!;
    expect(d.recipe.title, 'Carbonara');
    expect(d.photos, isEmpty);
  });

  test('an animated QR code export carries only a smaller cover', () async {
    File picked(String name, int w, int h) => File('${tmp.path}/$name')
      ..writeAsBytesSync(img.encodeJpg(img.Image(width: w, height: h)));
    final cover = await photos.import(picked('cover.jpg', 1000, 800).path);
    final other = await photos.import(picked('other.jpg', 300, 300).path);
    final id = await published(carbonara.withPhotos([cover, other]));

    final file = RecipeFile.decode(
        await files.export([id], photos: PhotoExport.cover));
    expect(file.files, hasLength(1));
    final small = img.decodeJpg(file.files.values.single)!;
    expect((small.width, small.height), (400, 320));
    final [copy] = await import(file.encode());
    final d = (await repo.getRecipe(copy))!;
    expect(d.photos, hasLength(1));
    expect(photos.file(d.photos.single.path).existsSync(), isTrue);
  });

  test('zip files from older versions still import', () async {
    final json = utf8.encode(jsonEncode({
      'app': 'rices_vibin',
      'kind': 'recipes',
      'version': 2,
      'recipes': [
        {
          'title': 'Old',
          'steps': ['Cook'],
          'photos': ['photos/a.jpg'],
        },
      ],
    }));
    final zip = ZipEncoder().encodeBytes(Archive()
      ..add(ArchiveFile.bytes(RecipeFile.jsonName, json))
      ..add(ArchiveFile.bytes('photos/a.jpg', [4, 5, 6])));
    final [id] = await import(zip);
    final d = (await repo.getRecipe(id))!;
    expect(d.recipe.title, 'Old');
    expect(photos.file(d.photos.single.path).readAsBytesSync(), [4, 5, 6]);
  });

  test('several recipes keep their order; untitled ones are skipped', () async {
    final bytes = RecipeFile(RecipeFileKind.recipes, {
      'recipes': [
        {'title': 'B'},
        {'title': '  '},
        {
          'title': 'A',
          'ingredients': [
            {'name': 'x', 'unit': 'furlong'},
          ],
        },
      ],
    }).encode();
    final ids = await import(bytes);
    expect(ids, hasLength(2));
    final b = (await repo.getRecipe(ids.first))!;
    expect(b.recipe.isDraft, isTrue, reason: "can't be published");
    final a = (await repo.getRecipe(ids.last))!;
    expect(a.recipe.title, 'A');
    expect(a.recipe.isDraft, isFalse);
    expect(a.ingredients.single.unit, isNull); // unknown units are dropped
  });

  test('unreadable files throw a FormatException and save nothing', () async {
    for (final bad in [
      'not json',
      '{"app": "other", "version": 1, "kind": "recipes"}',
      '{"app": "rices_vibin", "version": 99, "kind": "recipes"}',
      '{"app": "rices_vibin", "version": 1, "kind": "recipes", '
          '"recipes": [{"title": 5}]}',
    ]) {
      await expectLater(
        import(utf8.encode(bad)),
        throwsA(isA<FormatException>()),
        reason: bad,
      );
    }
    final valid = RecipeFile(RecipeFileKind.recipes, {
      'recipes': [
        {'title': 'A'},
      ],
    }, {
      'photos/a.jpg': Uint8List.fromList([1, 2, 3]),
    }).encode();
    for (final bad in [
      utf8.encode('PK\u0003\u0004garbage'),
      utf8.encode('RCEXP\u0001garbage'),
      valid.sublist(0, valid.length ~/ 2), // truncated
      Uint8List.fromList([...valid.sublist(0, 5), 2, ...valid.sublist(6)]),
    ]) {
      await expectLater(
        import(bad),
        throwsA(isA<FormatException>()),
        reason: '$bad',
      );
    }
    expect(await db.select(db.recipes).get(), isEmpty);
  });

  test('a shared collection carries its name, order and sort mode', () async {
    final a = await published(const RecipeInput(title: 'A', steps: ['x']));
    final b = await published(const RecipeInput(title: 'B', steps: ['x']));
    final draft = await repo.save(null, const RecipeInput(title: 'Draft'));
    final pasta = (await LabelRepository(db)
        .create(LabelKind.collection, 'Pasta'))!;
    final collections = CollectionRepository(db);
    await collections.add(pasta, [a, draft]);
    await collections.add(pasta, [b]); // on top
    await collections.setSortMode(pasta, CollectionSort.alphabetical);
    await collections.setColor(pasta, 0xFF123456);

    final file = RecipeFile.decode(await files.export(
      [b, a],
      collectionIds: [pasta],
    ));
    expect(file.recipes.map((r) => r['title']), ['B', 'A']);
    expect(file.recipes.first.containsKey('lastOpenedAt'), isFalse,
        reason: 'only backups carry the history');
    final [c] = file.collections;
    expect(c.name, 'Pasta');
    expect(c.sortMode, CollectionSort.alphabetical);
    expect(c.color, 0xFF123456);
    expect(FileCollection.read({'name': 'X', 'color': 5}, 0).color, isNull,
        reason: 'not an opaque color');
    // The manual order, though the collection shows alphabetically.
    expect(c.recipes, [0, 1]);
    expect(file.recipes.first['uid'], (await repo.getRecipe(b))!.recipe.uid);
  });

  test('version 1 files still import', () async {
    final bytes = utf8.encode(
        '{"app": "rices_vibin", "version": 1, "kind": "recipes", '
        '"recipes": [{"title": "Old", "steps": ["Cook"]}]}');
    final [id] = await import(bytes);
    expect((await repo.getRecipe(id))!.recipe.title, 'Old');
  });
}
