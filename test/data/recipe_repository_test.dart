import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senja/data/collection_repository.dart';
import 'package:senja/data/database.dart';
import 'package:senja/data/label_repository.dart';
import 'package:senja/data/photo_storage.dart';
import 'package:senja/data/recipe_repository.dart';
import 'package:senja/domain/recipe_filter.dart';
import 'package:senja/domain/recipe_input.dart';
import 'package:senja/domain/season.dart';
import 'package:senja/domain/units.dart';

void main() {
  late AppDatabase db;
  late RecipeRepository repo;
  late Directory tmp;
  late PhotoStorage photos;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    tmp = Directory.systemTemp.createTempSync('recipes_test');
    photos = PhotoStorage(Directory('${tmp.path}/photos'));
    repo = RecipeRepository(db, photos);
  });
  tearDown(() async {
    await db.close();
    tmp.deleteSync(recursive: true);
  });

  /// Imports a dummy file, as picking a photo would.
  Future<String> addPhoto() async {
    final source = File('${tmp.path}/picked.jpg')..writeAsBytesSync([1, 2, 3]);
    return photos.import(source.path);
  }

  const carbonara = RecipeInput(
    title: 'Carbonara',
    prepMinutes: 10,
    cookMinutes: 15,
    ingredients: [
      IngredientInput(name: 'Spaghetti', quantity: 320, unit: Unit.g),
      IngredientInput(name: 'Eggs', quantity: 4),
      IngredientInput(name: 'Pepper', note: 'freshly ground'),
    ],
    steps: ['Boil the pasta', 'Mix eggs and cheese'],
    tools: ['Large pot', 'Pan'],
  );

  test('save inserts a draft with ordered, normalized children', () async {
    final id = await repo.save(null, carbonara);
    final d = (await repo.getRecipe(id))!;

    expect(d.recipe.title, 'Carbonara');
    expect(d.recipe.isDraft, isTrue);
    expect(d.totalMinutes, 25);
    expect(d.ingredients.map((i) => i.name), ['Spaghetti', 'Eggs', 'Pepper']);
    expect(d.ingredients.first.unit, 'g');
    expect(d.ingredients[1].normalizedName, 'egg');
    expect(d.ingredients[2].quantity, isNull);
    expect(d.steps.map((s) => s.body), [
      'Boil the pasta',
      'Mix eggs and cheese',
    ]);
    expect(d.tools.map((t) => t.name), ['Large pot', 'Pan']);
  });

  test('save on an existing recipe replaces its children', () async {
    final id = await repo.save(null, carbonara);
    final again = await repo.save(
      id,
      const RecipeInput(
        title: 'Carbonara',
        ingredients: [IngredientInput(name: 'Guanciale')],
        steps: ['Fry'],
      ),
    );

    expect(again, id);
    final d = (await repo.getRecipe(id))!;
    expect(d.ingredients.map((i) => i.name), ['Guanciale']);
    expect(d.steps.map((s) => s.body), ['Fry']);
    expect(d.tools, isEmpty);
    expect(d.recipe.prepMinutes, isNull);
  });

  test('round trips through toInput', () async {
    final id = await repo.save(null, carbonara);
    final input = (await repo.getRecipe(id))!.toInput();
    expect(input.ingredients.first.unit, Unit.g);
    expect(input.ingredients[2].note, 'freshly ground');
    expect(input.steps, carbonara.steps);
    expect(input.tools, carbonara.tools);
  });

  test('publish validates and moves the recipe out of drafts', () async {
    final empty = await repo.save(null, const RecipeInput(title: 'Soon'));
    expect(await repo.publish(empty), PublishProblem.missingContent);

    final id = await repo.save(null, carbonara);
    expect(await repo.publish(id), isNull);

    expect((await repo.watchRecipes(drafts: false).first).map((r) => r.recipe.id), [
      id,
    ]);
    expect((await repo.watchRecipes(drafts: true).first).map((r) => r.recipe.id), [
      empty,
    ]);
  });

  test('unpublish moves a recipe back to drafts and keeps its collections',
      () async {
    final collections = CollectionRepository(db);
    final xmas = (await LabelRepository(db)
        .create(LabelKind.collection, 'Christmas'))!;
    final id = await repo.save(null, carbonara);
    await repo.publish(id);
    await collections.add(xmas, [id]);

    await repo.unpublish(id);
    expect((await repo.getRecipe(id))!.recipe.isDraft, isTrue);
    expect((await repo.watchRecipes(drafts: true).first).map((r) => r.recipe.id),
        [id]);
    expect(await repo.watchSearchIndex().first, isEmpty);
    expect(await collections.manualOrder(xmas), isEmpty);

    expect(await repo.publish(id), isNull);
    expect(await collections.manualOrder(xmas), [id]);
  });

  test('published recipes are sorted by title, ignoring case', () async {
    for (final t in ['pesto', 'Carbonara', 'amatriciana']) {
      final id = await repo.save(null, RecipeInput(title: t, steps: ['x']));
      await repo.publish(id);
    }
    final titles = (await repo.watchRecipes(drafts: false).first).map(
      (r) => r.recipe.title,
    );
    expect(titles, ['amatriciana', 'Carbonara', 'pesto']);
  });

  test('watchRecipe emits updates and null after delete', () async {
    final id = await repo.save(null, carbonara);
    final events = <RecipeDetails?>[];
    final sub = repo.watchRecipe(id).listen(events.add);
    await pumpEventQueue();

    await repo.save(id, const RecipeInput(title: 'Gricia'));
    await pumpEventQueue();
    await repo.delete(id);
    await pumpEventQueue();
    await sub.cancel();

    expect(events.first!.recipe.title, 'Carbonara');
    expect(events.any((e) => e?.recipe.title == 'Gricia'), isTrue);
    expect(events.last, isNull);
  });

  test('photos are stored in order, first one as cover', () async {
    final a = await addPhoto();
    final b = await addPhoto();
    final id = await repo.save(
      null,
      RecipeInput(title: 'Pizza', photos: [b, a]),
    );

    final d = (await repo.getRecipe(id))!;
    expect(d.photos.map((p) => p.path), [b, a]);
    expect(d.photos.map((p) => p.isCover), [true, false]);
    expect(d.toInput().photos, [b, a]);

    final summaries = await repo.watchRecipes(drafts: true).first;
    expect(summaries.single.coverPath, b);
  });

  test('saving without a photo deletes its file', () async {
    final a = await addPhoto();
    final b = await addPhoto();
    final id = await repo.save(
      null,
      RecipeInput(title: 'Pizza', photos: [a, b]),
    );

    await repo.save(id, RecipeInput(title: 'Pizza', photos: [b]));

    expect(photos.file(a).existsSync(), isFalse);
    expect(photos.file(b).existsSync(), isTrue);
  });

  test('photo files are kept until the delete is finished', () async {
    final a = await addPhoto();
    final id = await repo.save(null, RecipeInput(title: 'Pizza', photos: [a]));

    final snapshot = (await repo.delete(id))!;
    expect(await db.select(db.photos).get(), isEmpty);
    expect(photos.file(a).existsSync(), isTrue, reason: 'undo is possible');

    await repo.finishDelete(snapshot);
    expect(photos.file(a).existsSync(), isFalse);
  });

  test('deleteAll and restoreAll handle several recipes', () async {
    final a = await addPhoto();
    final pizza =
        await repo.save(null, RecipeInput(title: 'Pizza', photos: [a]));
    final pasta = await repo.save(null, carbonara);
    final kept = await repo.save(null, const RecipeInput(title: 'Soup'));

    final snapshots = await repo.deleteAll([pizza, pasta, pasta, 999]);
    expect(snapshots.map((d) => d.recipe.id), [pizza, pasta]);
    expect((await db.select(db.recipes).get()).map((r) => r.id), [kept]);
    expect(photos.file(a).existsSync(), isTrue, reason: 'undo is possible');

    await repo.restoreAll(snapshots);
    expect((await repo.getRecipe(pasta))!.ingredients, hasLength(3));
    expect((await repo.getRecipe(pizza))!.photos.single.path, a);
  });

  test('restore undoes a delete with the same ids', () async {
    final labels = LabelRepository(db);
    final collections = CollectionRepository(db);
    final xmas = (await labels.create(LabelKind.collection, 'Christmas'))!;
    final gone = (await labels.create(LabelKind.collection, 'Gone'))!;
    final a = await addPhoto();
    final id = await repo.save(
      null,
      RecipeInput(
        title: 'Panettone',
        ingredients: const [IngredientInput(name: 'Flour', quantity: 500)],
        steps: const ['Knead'],
        tools: const ['Tall mould', 'Skewers'],
        photos: [a],
        tags: const ['Sweet'],
      ),
    );
    await repo.publish(id);
    final other = await repo
        .save(null, const RecipeInput(title: 'Pandoro', steps: ['Bake']));
    await repo.publish(other);
    await collections.add(xmas, [id]);
    await collections.add(xmas, [other]);
    await collections.add(gone, [id]);
    final before = (await repo.getRecipe(id))!;

    final snapshot = (await repo.delete(id))!;
    await labels.delete(LabelKind.collection, gone);
    await repo.restore(snapshot);
    await repo.finishDelete(snapshot);

    final after = (await repo.getRecipe(id))!;
    expect(after.recipe, before.recipe);
    expect(after.ingredients, before.ingredients);
    expect(after.steps, before.steps);
    expect(after.tools, before.tools);
    expect(after.tools, hasLength(2));
    expect(after.photos, before.photos);
    expect(after.tags, before.tags);
    expect(after.collections.map((c) => c.id), [xmas]);
    expect(
        (await collections.watch(xmas).first)!.recipes.map((s) => s.recipe.id),
        [other, id],
        reason: 'back at its place in the manual order');
    expect(photos.file(a).existsSync(), isTrue,
        reason: 'finishDelete keeps files of restored recipes');
  });

  test('deleteUnusedPhotos keeps only referenced files', () async {
    final used = await addPhoto();
    final orphan = await addPhoto();
    await repo.save(null, RecipeInput(title: 'Pizza', photos: [used]));

    await repo.deleteUnusedPhotos();

    expect(await photos.list(), [used]);
    expect(photos.file(orphan).existsSync(), isFalse);
  });

  group('tags and collections', () {
    late LabelRepository labels;
    setUp(() => labels = LabelRepository(db));

    test('save creates new tags and reuses existing ones', () async {
      await labels.create(LabelKind.tag, 'Vegetarian');
      final id = await repo.save(
        null,
        const RecipeInput(title: 'Pesto', tags: ['vegetarian', 'Quick', 'quick']),
      );

      final d = (await repo.getRecipe(id))!;
      expect(d.tags.map((t) => t.name), ['Quick', 'Vegetarian']);
      expect(await db.select(db.tags).get(), hasLength(2));
    });

    test('saving again replaces tags but keeps collections', () async {
      final xmas = (await labels.create(LabelKind.collection, 'Christmas'))!;
      final id = await repo.save(
        null,
        const RecipeInput(title: 'Panettone', tags: ['sweet'], steps: ['x']),
      );
      await repo.publish(id);
      await CollectionRepository(db).add(xmas, [id]);
      await repo.save(id, const RecipeInput(title: 'Panettone', steps: ['x']));

      final d = (await repo.getRecipe(id))!;
      expect(d.tags, isEmpty);
      expect(d.collections.map((c) => c.name), ['Christmas']);
    });
  });

  test('markOpened counts without touching updatedAt', () async {
    final id = await repo.save(null, carbonara);
    final before = (await repo.getRecipe(id))!.recipe;
    await repo.markOpened(id);
    await repo.markOpened(id);
    final after = (await repo.getRecipe(id))!.recipe;
    expect(after.openCount, 2);
    expect(after.updatedAt, before.updatedAt);
    expect(before.lastOpenedAt, isNull);
    expect(after.lastOpenedAt, isNotNull);

    await repo.clearRecentlyOpened();
    final cleared = (await repo.getRecipe(id))!.recipe;
    expect(cleared.lastOpenedAt, isNull);
    expect(cleared.openCount, 2, reason: 'the count stays');
  });

  test('seasons and favorite are stored', () async {
    final id = await repo.save(
      null,
      const RecipeInput(title: 'Gazpacho', seasons: {Season.summer}),
    );
    await repo.setFavorite(id, true);

    final d = (await repo.getRecipe(id))!;
    expect(d.seasons, {Season.summer});
    expect(d.recipe.isFavorite, isTrue);
  });

  test('search index covers published recipes only', () async {
    final xmas = (await LabelRepository(db).create(
      LabelKind.collection,
      'Christmas',
    ))!;
    final id = await repo.save(
      null,
      RecipeInput(
        title: 'Pasta al pomodoro',
        ingredients: const [IngredientInput(name: 'Tomatoes')],
        tags: const ['Quick'],
        seasons: const {Season.summer},
        prepMinutes: 5,
        cookMinutes: 10,
      ),
    );
    await repo.save(null, const RecipeInput(title: 'Draft pasta'));
    await repo.publish(id);
    await CollectionRepository(db).add(xmas, [id]);

    final index = await repo.watchSearchIndex().first;
    expect(index, hasLength(1));
    final f = index.single.fields;
    expect(f.collectionIds, {xmas});
    expect(f.tagIds, hasLength(1));
    expect(f.totalMinutes, 15);
    expect(const RecipeFilter(query: 'tomato').matches(f), isTrue);
    expect(const RecipeFilter(query: 'quick').matches(f), isTrue);
    expect(const RecipeFilter(query: 'basil').matches(f), isFalse);
  });
}

