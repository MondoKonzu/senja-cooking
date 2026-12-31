import 'package:drift/drift.dart';

import '../domain/normalize.dart';
import '../domain/shopping.dart';
import '../domain/units.dart';
import 'database.dart';

/// A shopping list with how many of its items are still to buy.
class ShoppingListSummary {
  const ShoppingListSummary(this.list, {required this.toBuy});

  final ShoppingList list;
  final int toBuy;
}

/// Something to put on a list, from a recipe or typed by hand.
class ShoppingItemInput {
  const ShoppingItemInput(
    this.name, {
    this.quantity,
    this.unit,
    this.sourceRecipeId,
    this.isChecked = false,
  });

  final String name;

  /// Null for "some".
  final double? quantity;

  /// Null for a plain count.
  final Unit? unit;
  final int? sourceRecipeId;

  /// Already in the cart, e.g. from an imported list. Never merged.
  final bool isChecked;
}

/// Several named shopping lists. Adding an item that is already on the list
/// (same normalized name, not checked off) adds up the quantities when
/// [mergeAmounts] can, instead of adding a second line. Checked items are
/// added as they are.
class ShoppingRepository {
  ShoppingRepository(this._db);

  final AppDatabase _db;

  /// Oldest first.
  Stream<List<ShoppingListSummary>> watchLists() => _db
      .customSelect(
        'SELECT l.*, (SELECT COUNT(*) FROM shopping_items i '
        'WHERE i.list_id = l.id AND NOT i.is_checked) AS to_buy '
        'FROM shopping_lists l ORDER BY l.created_at, l.id',
        readsFrom: {_db.shoppingLists, _db.shoppingItems},
      )
      .watch()
      .map((rows) => [
            for (final row in rows)
              ShoppingListSummary(
                _db.shoppingLists.map(row.data),
                toBuy: row.read<int>('to_buy'),
              ),
          ]);

  /// Returns the new id, or null if the name is blank or already used
  /// (ignoring case).
  Future<int?> createList(String name) async {
    name = name.trim();
    if (name.isEmpty || await _nameTaken(name)) return null;
    return _db
        .into(_db.shoppingLists)
        .insert(ShoppingListsCompanion.insert(name: name));
  }

  /// Returns false if the name is blank or used by another list.
  Future<bool> renameList(int id, String name) async {
    name = name.trim();
    if (name.isEmpty || await _nameTaken(name, exceptId: id)) return false;
    await (_db.update(_db.shoppingLists)..where((l) => l.id.equals(id)))
        .write(ShoppingListsCompanion(name: Value(name)));
    return true;
  }

  /// Its items are removed by cascade.
  Future<void> deleteList(int id) =>
      (_db.delete(_db.shoppingLists)..where((l) => l.id.equals(id))).go();

  /// Items to buy in the order added, then checked ones.
  Stream<List<ShoppingItem>> watchItems(int listId) =>
      (_db.select(_db.shoppingItems)
            ..where((i) => i.listId.equals(listId))
            ..orderBy([
              (i) => OrderingTerm.asc(i.isChecked),
              (i) => OrderingTerm.asc(i.position),
            ]))
          .watch();

  /// Adds [items] to the list, merging with what is already there.
  Future<void> addItems(int listId, List<ShoppingItemInput> items) =>
      _db.transaction(() async {
        for (final item in items) {
          final name = item.name.trim();
          if (name.isEmpty) continue;
          final key = normalizeIngredientName(name);
          final amount = (quantity: item.quantity, unit: item.unit);
          final existing = item.isChecked
              ? const <ShoppingItem>[]
              : await (_db.select(_db.shoppingItems)
                    ..where((i) =>
                        i.listId.equals(listId) &
                        i.normalizedName.equals(key) &
                        i.isChecked.equals(false))
                    ..orderBy([(i) => OrderingTerm.asc(i.position)]))
                  .get();
          final merged = [
            for (final e in existing)
              if (mergeAmounts(
                      (quantity: e.quantity, unit: Unit.fromCode(e.unit)),
                      amount)
                  case final m?)
                (e, m),
          ].firstOrNull;
          if (merged case (final e, final m)) {
            await (_db.update(_db.shoppingItems)
                  ..where((i) => i.id.equals(e.id)))
                .write(ShoppingItemsCompanion(
              quantity: Value(m.quantity),
              unit: Value(m.unit?.code),
            ));
          } else {
            await _db.into(_db.shoppingItems).insert(
                  ShoppingItemsCompanion.insert(
                    listId: listId,
                    name: name,
                    normalizedName: key,
                    quantity: Value(item.quantity),
                    unit: Value(item.unit?.code),
                    sourceRecipeId: Value(item.sourceRecipeId),
                    isChecked: Value(item.isChecked),
                    position: await _nextPosition(listId),
                  ),
                );
          }
        }
      });

  Future<void> setChecked(int id, bool checked) =>
      (_db.update(_db.shoppingItems)..where((i) => i.id.equals(id)))
          .write(ShoppingItemsCompanion(isChecked: Value(checked)));

  /// Overwrites the item as typed, without merging.
  Future<void> updateItem(int id, ShoppingItemInput item) =>
      (_db.update(_db.shoppingItems)..where((i) => i.id.equals(id))).write(
        ShoppingItemsCompanion(
          name: Value(item.name.trim()),
          normalizedName: Value(normalizeIngredientName(item.name)),
          quantity: Value(item.quantity),
          unit: Value(item.unit?.code),
        ),
      );

  /// Returns the deleted item for [restore].
  Future<ShoppingItem?> deleteItem(int id) => _db.transaction(() async {
        final item = await (_db.select(_db.shoppingItems)
              ..where((i) => i.id.equals(id)))
            .getSingleOrNull();
        if (item != null) {
          await (_db.delete(_db.shoppingItems)..where((i) => i.id.equals(id)))
              .go();
        }
        return item;
      });

  /// Removes the checked items and returns them for [restore].
  Future<List<ShoppingItem>> clearChecked(int listId) =>
      _db.transaction(() async {
        Expression<bool> checked($ShoppingItemsTable i) =>
            i.listId.equals(listId) & i.isChecked.equals(true);
        final items =
            await (_db.select(_db.shoppingItems)..where(checked)).get();
        await (_db.delete(_db.shoppingItems)..where(checked)).go();
        return items;
      });

  /// Puts deleted items back where they were (undo). Items whose list was
  /// deleted meanwhile are dropped, and a deleted source recipe is
  /// forgotten.
  Future<void> restore(List<ShoppingItem> items) => _db.transaction(() async {
        for (final item in items) {
          final listExists = await (_db.select(_db.shoppingLists)
                ..where((l) => l.id.equals(item.listId)))
              .getSingleOrNull();
          if (listExists == null) continue;
          final recipeId = item.sourceRecipeId;
          final recipeExists = recipeId != null &&
              await (_db.select(_db.recipes)
                        ..where((r) => r.id.equals(recipeId)))
                      .getSingleOrNull() !=
                  null;
          await _db.into(_db.shoppingItems).insert(
              item.copyWith(
                  sourceRecipeId: Value(recipeExists ? recipeId : null)),
              mode: InsertMode.insertOrReplace);
        }
      });

  Future<int> _nextPosition(int listId) async {
    final max = _db.shoppingItems.position.max();
    final row = await (_db.selectOnly(_db.shoppingItems)
          ..addColumns([max])
          ..where(_db.shoppingItems.listId.equals(listId)))
        .getSingle();
    return (row.read(max) ?? -1) + 1;
  }

  Future<bool> _nameTaken(String name, {int? exceptId}) async {
    final rows = await _db
        .customSelect(
          'SELECT 1 FROM shopping_lists '
          'WHERE lower(name) = lower(?) AND id IS NOT ?',
          variables: [Variable.withString(name), Variable(exceptId)],
        )
        .get();
    return rows.isNotEmpty;
  }
}
