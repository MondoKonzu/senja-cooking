import 'dart:convert';

import 'package:drift/drift.dart';

import '../domain/normalize.dart';
import '../domain/recipe_input.dart';
import '../domain/season.dart';
import '../domain/units.dart';
import 'database.dart';
import 'label_repository.dart';
import 'photo_storage.dart';
import 'recipe_file.dart';
import 'recipe_repository.dart';
import 'settings_storage.dart';
import 'shopping_repository.dart';

/// How an imported file meets what is already in the app. A recipe in the
/// file matches one in the app with the same uid, or else the same title
/// (see [titleKey]).
enum ImportMode {
  /// Everything is added as new, even recipes already in the app.
  /// Collections and shopping lists whose name is taken get the copy
  /// suffix.
  duplicate,

  /// New recipes are added. A matching recipe with the same content is
  /// kept as it is; one that differs is added again, titled with the copy
  /// suffix. Collections with the same name get the file's recipes added
  /// at the end, shopping lists with the same name its unchecked items.
  merge,

  /// Matching recipes are overwritten with the file's, and collections
  /// with the same name get the file's contents and sort mode. For a
  /// library backup, everything in the app (settings included) is replaced.
  replace,
}

/// What a file would bring, to help choose an [ImportMode].
class ImportPreview {
  const ImportPreview({
    required this.kind,
    required this.recipes,
    required this.matching,
    required this.collections,
    required this.existingCollections,
  });

  final RecipeFileKind kind;

  /// Recipes with a title, the only ones imported.
  final int recipes;

  /// How many of them match a recipe in the app.
  final int matching;

  /// Names of the collections in the file.
  final List<String> collections;

  /// How many of them have the name of a collection in the app.
  final int existingCollections;

  bool get isLibrary => kind == RecipeFileKind.library;

  /// Whether to ask for an [ImportMode]: always for library backups and
  /// collections, and when a recipe is already in the app.
  bool get asksMode => isLibrary || collections.isNotEmpty || matching > 0;
}

class ImportResult {
  const ImportResult(this.recipeIds, {required this.added, this.updated = 0});

  /// The recipe each titled entry ended up as, in file order: a new one,
  /// an overwritten one or the one it matched.
  final List<int> recipeIds;
  final int added;
  final int updated;

  int get unchanged => recipeIds.length - added - updated;
}

/// Imports recipe files: shared recipes and collections, or library
/// backups. Recipes keep the file's state: shared ones are published (when
/// they pass the publish validation), a backup's drafts stay drafts.
class RecipeImporter {
  RecipeImporter(this._db, this._photos, this._settings)
    : _recipes = RecipeRepository(_db, _photos),
      _labels = LabelRepository(_db),
      _shopping = ShoppingRepository(_db);

  final AppDatabase _db;
  final PhotoStorage _photos;
  final SettingsStorage _settings;
  final RecipeRepository _recipes;
  final LabelRepository _labels;
  final ShoppingRepository _shopping;

  /// Throws a [FormatException] when the file is malformed.
  Future<ImportPreview> preview(RecipeFile file) async {
    final content = _FileContent.read(file);
    final existing = await _ExistingRecipes.load(_db);
    final taken = <int>{};
    var matching = 0;
    for (final e in content.entries.nonNulls) {
      if (existing.match(e, taken) case final id?) {
        taken.add(id);
        matching++;
      }
    }
    final names = {
      for (final c in await _db.select(_db.collections).get())
        c.name.toLowerCase(),
    };
    final collections = [
      for (final c in content.collections)
        if (c.name.isNotEmpty) c.name,
    ];
    return ImportPreview(
      kind: file.kind,
      recipes: content.entries.nonNulls.length,
      matching: matching,
      collections: collections,
      existingCollections: collections
          .where((n) => names.contains(n.toLowerCase()))
          .length,
    );
  }

  /// Imports [file] in one transaction. [copySuffix] marks copies, e.g.
  /// "Pesto (imported)". Throws a [FormatException], changing nothing,
  /// when the file is malformed.
  Future<ImportResult> run(
    RecipeFile file,
    ImportMode mode, {
    String copySuffix = 'imported',
  }) async {
    // Read everything first, so a broken file fails before any change.
    final content = _FileContent.read(file);
    final wipe =
        mode == ImportMode.replace && file.kind == RecipeFileKind.library;
    final existing = wipe
        ? _ExistingRecipes.empty()
        : await _ExistingRecipes.load(_db);

    final plans = <_Plan?>[];
    final taken = <int>{};
    for (final e in content.entries) {
      if (e == null) {
        plans.add(null);
        continue;
      }
      final match = mode == ImportMode.duplicate
          ? null
          : existing.match(e, taken);
      if (match != null) taken.add(match);
      plans.add(switch ((mode, match)) {
        (_, null) => _Add(e),
        (ImportMode.replace, final id?) => _Overwrite(e, id),
        (_, final id?) =>
          await _sameContent(id, e.input)
              ? _Keep(id)
              : _Add(e, title: '${e.input.title} ($copySuffix)'),
      });
    }

    final photos = <int, RecipeInput>{};
    try {
      for (final (i, plan) in plans.indexed) {
        if (plan case _Add(:final entry) || _Overwrite(:final entry)) {
          photos[i] = await storeEntryPhotos(entry, file, _photos);
        }
      }
    } catch (_) {
      await _photos.delete(photos.values.expand((i) => i.photos));
      rethrow;
    }
    final oldPhotos = [
      for (final p in await _db.select(_db.photos).get())
        if (wipe ||
            plans.any((plan) => plan is _Overwrite && plan.id == p.recipeId))
          p.path,
    ];

    final ids = <int?>[];
    final published = <int>{};
    var added = 0, updated = 0;
    try {
      await _db.transaction(() async {
        if (wipe) {
          await _db.delete(_db.shoppingLists).go();
          await _db.delete(_db.recipes).go();
          await _db.delete(_db.tags).go();
          await _db.delete(_db.collections).go();
        }
        final uids = {...existing.uids.keys};
        for (final (i, plan) in plans.indexed) {
          switch (plan) {
            case null:
              ids.add(null);
            case _Keep(:final id):
              ids.add(id);
              if (!existing.drafts.contains(id)) published.add(id);
            case _Add(:final entry, :final title):
              final input = photos[i]!;
              final id = await _recipes.save(
                null,
                title == null
                    ? input
                    : input.withPhotos(input.photos, title: title),
              );
              final draft = _isDraft(entry);
              // A copy of a recipe already here gets a fresh uid.
              final uid = title == null ? entry.uid : null;
              await (_db.update(
                _db.recipes,
              )..where((r) => r.id.equals(id))).write(
                RecipesCompanion(
                  isDraft: Value(draft),
                  isFavorite: Value(entry.isFavorite),
                  openCount: Value(entry.openCount),
                  lastOpenedAt: Value(entry.lastOpenedAt),
                  createdAt: Value.absentIfNull(entry.createdAt),
                  updatedAt: Value.absentIfNull(entry.updatedAt),
                  uid: uid != null && uids.add(uid)
                      ? Value(uid)
                      : const Value.absent(),
                ),
              );
              ids.add(id);
              if (!draft) published.add(id);
              added++;
            case _Overwrite(:final entry, :final id):
              await _recipes.save(id, photos[i]!, keepOldPhotos: true);
              final draft = _isDraft(entry);
              await (_db.update(_db.recipes)..where((r) => r.id.equals(id)))
                  .write(RecipesCompanion(isDraft: Value(draft)));
              if (draft) {
                // Collections only hold published recipes.
                await (_db.delete(
                  _db.recipeCollections,
                )..where((l) => l.recipeId.equals(id))).go();
              } else {
                published.add(id);
              }
              ids.add(id);
              updated++;
          }
        }

        for (final name in content.tags) {
          await _labels.create(LabelKind.tag, name);
        }
        for (final c in content.collections) {
          await _importCollection(c, mode, copySuffix, [
            for (final i in c.recipes)
              if (ids[i] case final id? when published.contains(id)) id,
          ]);
        }
        for (final list in content.lists) {
          await _importList(list, mode, copySuffix, ids);
        }
      });
    } catch (_) {
      await _photos.delete(photos.values.expand((i) => i.photos));
      rethrow;
    }
    if (wipe) {
      // An older backup must not bring the tutorial back.
      final seen = _settings.getBool(tutorialSeenKey);
      await _settings.replaceAll({
        ...content.settings,
        tutorialSeenKey: ?seen,
      });
    }
    await _recipes.deletePhotosIfUnused(oldPhotos);
    return ImportResult(ids.nonNulls.toList(), added: added, updated: updated);
  }

  /// Shared recipes are published unless they can't be.
  static bool _isDraft(RecipeEntry e) =>
      (e.isDraft ?? false) || e.input.publishProblem != null;

  Future<bool> _sameContent(int id, RecipeInput input) async {
    final d = await _recipes.getRecipe(id);
    return d != null && _contentKey(d.toInput()) == _contentKey(input);
  }

  Future<void> _importCollection(
    FileCollection c,
    ImportMode mode,
    String copySuffix,
    List<int> recipeIds,
  ) async {
    if (c.name.isEmpty) return;
    final existing =
        await (_db.select(
              _db.collections,
            )..where((t) => t.name.lower().equalsExp(Variable(c.name).lower())))
            .getSingleOrNull();
    Future<void> link(int collectionId, List<int> recipeIds, int start) =>
        _db.batch(
          (b) => b.insertAll(_db.recipeCollections, [
            for (final (i, id) in recipeIds.indexed)
              RecipeCollectionsCompanion.insert(
                recipeId: id,
                collectionId: collectionId,
                position: Value(start + i),
              ),
          ], mode: InsertMode.insertOrIgnore),
        );
    // The file's sort mode and color, where it has them.
    Future<void> settings(int collectionId) async {
      if (c.sortMode == null && c.color == null) return;
      await (_db.update(_db.collections)
            ..where((t) => t.id.equals(collectionId)))
          .write(CollectionsCompanion(
            sortMode: Value.absentIfNull(c.sortMode),
            color: Value.absentIfNull(c.color),
          ));
    }

    switch ((mode, existing)) {
      case (ImportMode.merge, final existing?):
        final links = await (_db.select(
          _db.recipeCollections,
        )..where((l) => l.collectionId.equals(existing.id))).get();
        final present = {for (final l in links) l.recipeId};
        final end = links.fold(-1, (a, l) => a > l.position ? a : l.position);
        await link(existing.id, [
          for (final id in recipeIds)
            if (!present.contains(id)) id,
        ], end + 1);
      case (ImportMode.replace, final existing?):
        await (_db.delete(
          _db.recipeCollections,
        )..where((l) => l.collectionId.equals(existing.id))).go();
        await settings(existing.id);
        await link(existing.id, recipeIds, 0);
      case _:
        final id = await _createUnique(
          (name) => _labels.create(LabelKind.collection, name, last: true),
          c.name,
          copySuffix,
        );
        await settings(id);
        await link(id, recipeIds, 0);
    }
  }

  Future<void> _importList(
    _FileList list,
    ImportMode mode,
    String copySuffix,
    List<int?> recipeIds,
  ) async {
    if (list.name.isEmpty) return;
    final existing =
        await (_db.select(_db.shoppingLists)..where(
              (l) => l.name.lower().equalsExp(Variable(list.name).lower()),
            ))
            .get();
    if (mode != ImportMode.duplicate && existing.isNotEmpty) {
      // Bought items are not brought back.
      await _shopping.addItems(existing.first.id, [
        for (final item in list.items)
          if (!item.isChecked)
            ShoppingItemInput(
              item.name,
              quantity: item.quantity,
              unit: Unit.fromCode(item.unit),
              sourceRecipeId: item.recipe == null
                  ? null
                  : recipeIds[item.recipe!],
            ),
      ]);
      return;
    }
    final listId = await _createUnique(
      (name) async {
        if (await _listNameTaken(name)) return null;
        return _db
            .into(_db.shoppingLists)
            .insert(
              ShoppingListsCompanion.insert(
                name: name,
                createdAt: Value.absentIfNull(list.createdAt),
              ),
            );
      },
      list.name,
      copySuffix,
    );
    await _db.batch(
      (b) => b.insertAll(_db.shoppingItems, [
        for (final (pos, item) in list.items.indexed)
          ShoppingItemsCompanion.insert(
            listId: listId,
            name: item.name,
            normalizedName: normalizeIngredientName(item.name),
            quantity: Value(item.quantity),
            unit: Value(Unit.fromCode(item.unit)?.code),
            isChecked: Value(item.isChecked),
            sourceRecipeId: Value(
              item.recipe == null ? null : recipeIds[item.recipe!],
            ),
            position: pos,
          ),
      ]),
    );
  }

  Future<bool> _listNameTaken(String name) async =>
      (await (_db.select(
                _db.shoppingLists,
              )..where((l) => l.name.lower().equalsExp(Variable(name).lower())))
              .get())
          .isNotEmpty;

  /// Creates something named [name], or "name (suffix)", "name (suffix 2)"
  /// and so on while [create] returns null because the name is taken.
  static Future<int> _createUnique(
    Future<int?> Function(String name) create,
    String name,
    String suffix,
  ) async {
    for (var n = 1; ; n++) {
      final candidate = switch (n) {
        1 => name,
        2 => '$name ($suffix)',
        _ => '$name ($suffix ${n - 1})',
      };
      if (await create(candidate) case final id?) return id;
    }
  }
}

/// Everything in a file, read and checked before importing.
class _FileContent {
  _FileContent(
    this.entries,
    this.tags,
    this.collections,
    this.lists,
    this.settings,
  );

  /// Null for entries without a title, so indexes match the file's.
  final List<RecipeEntry?> entries;
  final List<String> tags;
  final List<FileCollection> collections;
  final List<_FileList> lists;
  final Map<String, String> settings;

  static _FileContent read(RecipeFile file) {
    final json = file.json;
    final entries = [
      for (final r in file.recipes)
        if (RecipeEntry.read(r) case final e when e.input.title.isNotEmpty)
          e
        else
          null,
    ];
    int? recipeAt(Map<String, Object?> json) {
      final i = field<num>(json, 'recipe')?.toInt();
      return i != null && i >= 0 && i < entries.length ? i : null;
    }

    return _FileContent(
      entries,
      stringList(json, 'tags'),
      file.collections,
      [
        for (final l in objectList(json, 'shoppingLists'))
          _FileList(
            field<String>(l, 'name')?.trim() ?? '',
            dateField(l, 'createdAt'),
            [
              for (final i in objectList(l, 'items'))
                if (field<String>(i, 'name')?.trim() case final name?
                    when name.isNotEmpty)
                  (
                    name: name,
                    quantity: field<num>(i, 'quantity')?.toDouble(),
                    unit: field<String>(i, 'unit'),
                    isChecked: field<bool>(i, 'isChecked') ?? false,
                    recipe: recipeAt(i),
                  ),
            ],
          ),
      ],
      {
        for (final MapEntry(:key, :value)
            in (field<Map<String, Object?>>(json, 'settings') ?? {}).entries)
          if (value is String) key: value,
      },
    );
  }
}

class _FileList {
  const _FileList(this.name, this.createdAt, this.items);

  final String name;
  final DateTime? createdAt;
  final List<
    ({String name, double? quantity, String? unit, bool isChecked, int? recipe})
  >
  items;
}

/// The recipes in the app, for matching file entries.
class _ExistingRecipes {
  _ExistingRecipes(this.uids, this.titles, this.drafts);

  _ExistingRecipes.empty() : this({}, {}, {});

  static Future<_ExistingRecipes> load(AppDatabase db) async {
    final recipes = await (db.select(
      db.recipes,
    )..orderBy([(r) => OrderingTerm.asc(r.id)])).get();
    final titles = <String, List<int>>{};
    for (final r in recipes) {
      (titles[titleKey(r.title)] ??= []).add(r.id);
    }
    return _ExistingRecipes(
      {for (final r in recipes) r.uid: r.id},
      titles,
      {
        for (final r in recipes)
          if (r.isDraft) r.id,
      },
    );
  }

  final Map<String, int> uids;
  final Map<String, List<int>> titles;
  final Set<int> drafts;

  /// The recipe [e] matches, other than those [taken] by earlier entries.
  int? match(RecipeEntry e, Set<int> taken) {
    if (uids[e.uid] case final id? when !taken.contains(id)) return id;
    for (final id in titles[titleKey(e.input.title)] ?? const <int>[]) {
      if (!taken.contains(id)) return id;
    }
    return null;
  }
}

sealed class _Plan {}

/// Add the entry as a new recipe, with [title] for a copy.
class _Add extends _Plan {
  _Add(this.entry, {this.title});

  final RecipeEntry entry;
  final String? title;
}

/// Overwrite recipe [id] with the entry.
class _Overwrite extends _Plan {
  _Overwrite(this.entry, this.id);

  final RecipeEntry entry;
  final int id;
}

/// Leave recipe [id] as it is.
class _Keep extends _Plan {
  _Keep(this.id);

  final int id;
}

/// What makes two recipes the same when merging (photos aside).
String _contentKey(RecipeInput input) {
  final c = input.cleaned();
  return jsonEncode([
    c.title,
    c.description,
    c.servings,
    c.prepMinutes,
    c.cookMinutes,
    c.totalMinutesOverride,
    c.notes,
    c.source,
    Season.toMask(c.seasons),
    [for (final t in c.tags) t.toLowerCase()]..sort(),
    [
      for (final i in c.ingredients) [i.name, i.quantity, i.unit?.code, i.note],
    ],
    c.steps,
    c.tools,
  ]);
}
