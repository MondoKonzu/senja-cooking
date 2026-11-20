import 'package:drift/native.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:senja/data/collection_repository.dart';
import 'package:senja/data/database.dart';
import 'package:senja/data/label_repository.dart';

void main() {
  late AppDatabase db;
  late LabelRepository labels;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    labels = LabelRepository(db);
  });
  tearDown(() => db.close());

  for (final kind in LabelKind.values) {
    group(kind.name, () {
      test('create rejects blank and duplicate names, ignoring case',
          () async {
        expect(await labels.create(kind, '  '), isNull);
        final id = await labels.create(kind, ' Christmas ');
        expect(id, isNotNull);
        expect(await labels.create(kind, 'christmas'), isNull);

        final all = await labels.watch(kind).first;
        expect(all.single.name, 'Christmas');
        expect(all.single.recipeCount, 0);
      });

      test('rename keeps names unique but allows changing case', () async {
        final a = (await labels.create(kind, 'Quick'))!;
        await labels.create(kind, 'Easy');

        expect(await labels.rename(kind, a, 'easy'), isFalse);
        expect(await labels.rename(kind, a, 'QUICK'), isTrue);
        expect(await labels.rename(kind, a, 'Fast'), isTrue);

        final names = (await labels.watch(kind).first).map((l) => l.name);
        expect(names, ['Easy', 'Fast']);
      });

      test('delete removes the label', () async {
        final id = (await labels.create(kind, 'Old'))!;
        await labels.delete(kind, id);
        expect(await labels.watch(kind).first, isEmpty);
      });
    });
  }

  test('counts recipes per label', () async {
    final tag = (await labels.create(LabelKind.tag, 'quick'))!;
    await labels.create(LabelKind.tag, 'unused');
    for (final title in ['A', 'B']) {
      final r = await db
          .into(db.recipes)
          .insert(RecipesCompanion.insert(title: Value(title)));
      await db
          .into(db.recipeTags)
          .insert(RecipeTagsCompanion.insert(recipeId: r, tagId: tag));
    }
    final counts = {
      for (final l in await labels.watch(LabelKind.tag).first)
        l.name: l.recipeCount,
    };
    expect(counts, {'quick': 2, 'unused': 0});
  });

  test('published recipe ids, by title', () async {
    final tag = (await labels.create(LabelKind.tag, 'quick'))!;
    final ids = <String, int>{};
    for (final (title, draft) in [('b', false), ('A', false), ('c', true)]) {
      ids[title] = await db.into(db.recipes).insert(RecipesCompanion.insert(
          title: Value(title), isDraft: Value(draft)));
      await db.into(db.recipeTags).insert(
          RecipeTagsCompanion.insert(recipeId: ids[title]!, tagId: tag));
    }
    expect(await labels.publishedRecipeIds(LabelKind.tag, tag),
        [ids['A'], ids['b']]);
  });

  test('tags are listed by name, collections in the user order', () async {
    for (final name in ['b', 'A', 'c']) {
      await labels.create(LabelKind.tag, name);
      await labels.create(LabelKind.collection, name);
    }
    Future<List<String>> names(LabelKind kind) async =>
        [for (final l in await labels.watch(kind).first) l.name];
    expect(await names(LabelKind.tag), ['A', 'b', 'c']);
    expect(await names(LabelKind.collection), ['c', 'A', 'b'],
        reason: 'new collections go first');

    await labels.create(LabelKind.collection, 'Imported', last: true);
    expect(await names(LabelKind.collection), ['c', 'A', 'b', 'Imported']);

    final ids = {
      for (final l in await labels.watch(LabelKind.collection).first)
        l.name: l.id,
    };
    await CollectionRepository(db).reorderCollections(
        [ids['Imported']!, ids['b']!, ids['c']!, ids['A']!]);
    expect(await names(LabelKind.collection), ['Imported', 'b', 'c', 'A']);
  });
}
