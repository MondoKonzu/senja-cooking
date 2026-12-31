import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senja/data/database.dart';
import 'package:senja/data/photo_storage.dart';
import 'package:senja/data/recipe_repository.dart';
import 'package:senja/data/shopping_repository.dart';
import 'package:senja/domain/recipe_input.dart';
import 'package:senja/domain/units.dart';

void main() {
  late AppDatabase db;
  late ShoppingRepository shopping;
  late int list;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    shopping = ShoppingRepository(db);
    list = (await shopping.createList('Weekend'))!;
  });
  tearDown(() => db.close());

  Future<List<String>> items([int? listId]) async => [
        for (final i in await shopping.watchItems(listId ?? list).first)
          '${i.quantity} ${i.unit} ${i.name}${i.isChecked ? ' (x)' : ''}',
      ];

  test('list names are unique ignoring case', () async {
    expect(await shopping.createList(' weekend '), isNull);
    expect(await shopping.createList(''), isNull);
    final other = (await shopping.createList('Christmas'))!;
    expect(await shopping.renameList(other, 'WEEKEND'), isFalse);
    expect(await shopping.renameList(other, 'Dinner'), isTrue);
    expect([for (final s in await shopping.watchLists().first) s.list.name],
        ['Weekend', 'Dinner']);
  });

  test('identical items merge, converting units', () async {
    await shopping.addItems(list, [
      const ShoppingItemInput('Flour', quantity: 500, unit: Unit.g),
      const ShoppingItemInput('eggs', quantity: 2),
      const ShoppingItemInput('olive oil', quantity: 2, unit: Unit.tbsp),
    ]);
    await shopping.addItems(list, [
      const ShoppingItemInput('flour', quantity: 1, unit: Unit.kg),
      const ShoppingItemInput('Egg', quantity: 3),
      const ShoppingItemInput('olive oil', quantity: 1, unit: Unit.tsp),
      const ShoppingItemInput('basil'),
      const ShoppingItemInput('  '),
    ]);
    expect(await items(), [
      '1.5 kg Flour',
      '5.0 null eggs',
      '2.0 tbsp olive oil',
      '1.0 tsp olive oil',
      'null null basil',
    ]);
  });

  test('checked items are added as they are, never merged', () async {
    await shopping.addItems(list, [
      const ShoppingItemInput('milk', quantity: 1, unit: Unit.l),
    ]);
    await shopping.addItems(list, [
      const ShoppingItemInput('milk',
          quantity: 1, unit: Unit.l, isChecked: true),
      const ShoppingItemInput('milk', quantity: 1, unit: Unit.l),
    ]);
    expect(await items(), ['2.0 l milk', '1.0 l milk (x)']);
  });

  test('checked items are not merged into and sort last', () async {
    await shopping.addItems(list, [
      const ShoppingItemInput('milk', quantity: 1, unit: Unit.l),
      const ShoppingItemInput('bread'),
    ]);
    final milk = (await shopping.watchItems(list).first).first;
    await shopping.setChecked(milk.id, true);
    await shopping.addItems(list, [
      const ShoppingItemInput('milk', quantity: 500, unit: Unit.ml),
    ]);
    expect(await items(),
        ['null null bread', '500.0 ml milk', '1.0 l milk (x)']);
    expect((await shopping.watchLists().first).single.toBuy, 2);
  });

  test('deleted and cleared items can be restored', () async {
    await shopping.addItems(list, [
      const ShoppingItemInput('a'),
      const ShoppingItemInput('b'),
      const ShoppingItemInput('c'),
    ]);
    final [a, b, _] = await shopping.watchItems(list).first;
    await shopping.setChecked(a.id, true);
    await shopping.setChecked(b.id, true);

    final cleared = await shopping.clearChecked(list);
    expect(cleared, hasLength(2));
    expect(await items(), ['null null c']);
    await shopping.restore(cleared);
    expect(await items(), ['null null c', 'null null a (x)', 'null null b (x)']);

    final deleted = (await shopping.deleteItem(a.id))!;
    await shopping.restore([deleted]);
    expect(await items(), hasLength(3));
  });

  test('restore survives a deleted list or recipe', () async {
    final tmp = Directory.systemTemp.createTempSync('shopping_test');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final recipes = RecipeRepository(db, PhotoStorage(tmp));
    final recipe = await recipes.save(null, const RecipeInput(title: 'Pesto'));
    final other = (await shopping.createList('Other'))!;
    await shopping.addItems(list,
        [ShoppingItemInput('basil', sourceRecipeId: recipe)]);
    await shopping.addItems(other, [const ShoppingItemInput('salt')]);
    final basil = (await shopping.deleteItem(
        (await shopping.watchItems(list).first).single.id))!;
    final salt = (await shopping.deleteItem(
        (await shopping.watchItems(other).first).single.id))!;

    await recipes.delete(recipe);
    await shopping.deleteList(other);
    await shopping.restore([basil, salt]);
    final restored = (await shopping.watchItems(list).first).single;
    expect(restored.sourceRecipeId, isNull);
  });

  test('editing an item renames its matching key', () async {
    await shopping.addItems(list, [const ShoppingItemInput('tomato')]);
    final item = (await shopping.watchItems(list).first).single;
    await shopping.updateItem(item.id,
        const ShoppingItemInput('Potatoes', quantity: 1, unit: Unit.kg));
    await shopping.addItems(
        list, [const ShoppingItemInput('potato', quantity: 500, unit: Unit.g)]);
    expect(await items(), ['1.5 kg Potatoes']);
  });
}
