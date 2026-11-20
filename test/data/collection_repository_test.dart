import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senja/data/collection_repository.dart';
import 'package:senja/data/database.dart';
import 'package:senja/data/label_repository.dart';
import 'package:senja/data/photo_storage.dart';
import 'package:senja/data/recipe_repository.dart';
import 'package:senja/domain/collection_sort.dart';
import 'package:senja/domain/recipe_input.dart';

void main() {
  late AppDatabase db;
  late RecipeRepository recipes;
  late CollectionRepository collections;
  late Directory tmp;
  late int xmas;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    tmp = Directory.systemTemp.createTempSync('collections_test');
    recipes = RecipeRepository(db, PhotoStorage(tmp));
    collections = CollectionRepository(db);
    xmas = (await LabelRepository(db).create(LabelKind.collection, 'Xmas'))!;
  });
  tearDown(() async {
    await db.close();
    tmp.deleteSync(recursive: true);
  });

  Future<int> published(String title) async {
    final id = await recipes.save(null, RecipeInput(title: title, steps: ['x']));
    await recipes.publish(id);
    return id;
  }

  Future<List<String>> titles() async => [
        for (final s in (await collections.watch(xmas).first)!.recipes)
          s.recipe.title,
      ];

  test('new recipes go to the top, in the order given', () async {
    final a = await published('Panettone');
    final b = await published('Pandoro');
    final c = await published('Torrone');

    expect(await collections.add(xmas, [a]), 1);
    expect(await collections.add(xmas, [b, c]), 2);
    expect(await titles(), ['Pandoro', 'Torrone', 'Panettone']);
  });

  test('drafts, duplicates and unknown ids are skipped', () async {
    final a = await published('Panettone');
    final draft = await recipes.save(null, const RecipeInput(title: 'Soon'));

    await collections.add(xmas, [a]);
    expect(await collections.add(xmas, [a, a, draft, 999]), 0);
    expect(await titles(), ['Panettone']);
  });

  test('a recipe can be in many collections', () async {
    final other =
        (await LabelRepository(db).create(LabelKind.collection, 'Sweets'))!;
    final a = await published('Panettone');
    await collections.add(xmas, [a]);
    await collections.add(other, [a]);

    final d = (await recipes.getRecipe(a))!;
    expect(d.collections.map((c) => c.name), ['Sweets', 'Xmas']);
  });

  test('sort modes', () async {
    final a = await published('b Pandoro');
    final b = await published('a Torrone');
    final c = await published('C Panettone');
    await collections.add(xmas, [a, b, c]);
    await recipes.markOpened(c);
    await recipes.markOpened(c);
    await recipes.markOpened(a);

    expect(await titles(), ['b Pandoro', 'a Torrone', 'C Panettone']);

    await collections.setSortMode(xmas, CollectionSort.alphabetical);
    expect(await titles(), ['a Torrone', 'b Pandoro', 'C Panettone']);

    await collections.setSortMode(xmas, CollectionSort.mostOpened);
    expect(await titles(), ['C Panettone', 'b Pandoro', 'a Torrone']);
  });

  test('reorder stores the manual order', () async {
    final a = await published('Panettone');
    final b = await published('Pandoro');
    await collections.add(xmas, [a, b]);

    await collections.reorder(xmas, [b, a]);
    expect(await titles(), ['Pandoro', 'Panettone']);

    final c = await published('Torrone');
    await collections.add(xmas, [c]);
    expect(await titles(), ['Torrone', 'Pandoro', 'Panettone']);
  });

  test('remove can be undone at the same place', () async {
    final a = await published('Panettone');
    final b = await published('Pandoro');
    final c = await published('Torrone');
    await collections.add(xmas, [a, b, c]);

    final link = (await collections.remove(xmas, b))!;
    expect(await titles(), ['Panettone', 'Torrone']);
    expect(await collections.remove(xmas, b), isNull);

    await collections.restore(link);
    expect(await titles(), ['Panettone', 'Pandoro', 'Torrone']);
  });

  test('watch emits null once the collection is deleted', () async {
    await LabelRepository(db).delete(LabelKind.collection, xmas);
    expect(await collections.watch(xmas).first, isNull);
  });
}
