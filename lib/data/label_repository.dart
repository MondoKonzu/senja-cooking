import 'package:drift/drift.dart';

import 'database.dart';

/// Tags and collections behave the same: a unique name, linked to recipes
/// many-to-many. Deleting one only removes the links, never recipes.
enum LabelKind { tag, collection }

class Label {
  const Label(this.id, this.name, this.recipeCount, [this.color]);

  final int id;
  final String name;

  /// A collection's chosen color (see `Collections.color`); always null
  /// for tags.
  final int? color;

  /// Includes drafts for tags. Collections only hold published recipes.
  final int recipeCount;
}

class LabelRepository {
  LabelRepository(this._db);

  final AppDatabase _db;

  TableInfo<Table, dynamic> _table(LabelKind kind) => switch (kind) {
    LabelKind.tag => _db.tags,
    LabelKind.collection => _db.collections,
  };

  TableInfo<Table, dynamic> _links(LabelKind kind) => switch (kind) {
    LabelKind.tag => _db.recipeTags,
    LabelKind.collection => _db.recipeCollections,
  };

  String _linkColumn(LabelKind kind) => switch (kind) {
    LabelKind.tag => _db.recipeTags.tagId.name,
    LabelKind.collection => _db.recipeCollections.collectionId.name,
  };

  /// Tags by name, ignoring case; collections in the user's order
  /// (`Collections.position`).
  Stream<List<Label>> watch(LabelKind kind) {
    final table = _table(kind).actualTableName;
    final links = _links(kind).actualTableName;
    final color = kind == LabelKind.collection ? 'l.color' : 'NULL';
    return _db
        .customSelect(
          'SELECT l.id, l.name, $color AS color, COUNT(j.recipe_id) AS n '
          'FROM $table l '
          'LEFT JOIN $links j ON j.${_linkColumn(kind)} = l.id '
          'GROUP BY l.id ORDER BY '
          '${kind == LabelKind.collection ? 'l.position, ' : ''}'
          'l.name COLLATE NOCASE',
          readsFrom: {_table(kind), _links(kind)},
        )
        .watch()
        .map(
          (rows) => [
            for (final row in rows)
              Label(
                row.read<int>('id'),
                row.read<String>('name'),
                row.read<int>('n'),
                row.read<int?>('color'),
              ),
          ],
        );
  }

  /// Ids of the published recipes with the label, by title.
  Future<List<int>> publishedRecipeIds(LabelKind kind, int id) async {
    final rows = await _db
        .customSelect(
          'SELECT r.id FROM ${_db.recipes.actualTableName} r '
          'JOIN ${_links(kind).actualTableName} j ON j.recipe_id = r.id '
          'WHERE j.${_linkColumn(kind)} = ? AND NOT r.is_draft '
          'ORDER BY r.title COLLATE NOCASE',
          variables: [Variable.withInt(id)],
        )
        .get();
    return [for (final row in rows) row.read<int>('id')];
  }

  /// Returns the new id, or null if the name is blank or already taken
  /// (ignoring case). A new collection goes first, or after all the others
  /// when [last] (imports, which keep the file's order).
  Future<int?> create(LabelKind kind, String name, {bool last = false}) async {
    name = name.trim();
    if (name.isEmpty || await _exists(kind, name)) return null;
    final table = _table(kind).actualTableName;
    if (kind == LabelKind.tag) {
      return _db.customInsert(
        'INSERT INTO $table (name) VALUES (?)',
        variables: [Variable.withString(name)],
        updates: {_table(kind)},
      );
    }
    final position = last
        ? '(SELECT COALESCE(MAX(position) + 1, 0) FROM $table)'
        : '(SELECT COALESCE(MIN(position) - 1, 0) FROM $table)';
    return _db.customInsert(
      'INSERT INTO $table (name, position) VALUES (?, $position)',
      variables: [Variable.withString(name)],
      updates: {_table(kind)},
    );
  }

  /// Returns false if the name is blank or used by another label.
  Future<bool> rename(LabelKind kind, int id, String name) async {
    name = name.trim();
    if (name.isEmpty || await _exists(kind, name, exceptId: id)) return false;
    await _db.customUpdate(
      'UPDATE ${_table(kind).actualTableName} SET name = ? WHERE id = ?',
      variables: [Variable.withString(name), Variable.withInt(id)],
      updates: {_table(kind)},
      updateKind: UpdateKind.update,
    );
    return true;
  }

  /// Links to recipes are removed by cascade.
  Future<void> delete(LabelKind kind, int id) => _db.customUpdate(
    'DELETE FROM ${_table(kind).actualTableName} WHERE id = ?',
    variables: [Variable.withInt(id)],
    updates: {_table(kind), _links(kind)},
    updateKind: UpdateKind.delete,
  );

  Future<bool> _exists(LabelKind kind, String name, {int? exceptId}) async {
    final rows = await _db
        .customSelect(
          'SELECT 1 FROM ${_table(kind).actualTableName} '
          'WHERE lower(name) = lower(?) AND id IS NOT ?',
          variables: [Variable.withString(name), Variable(exceptId)],
        )
        .get();
    return rows.isNotEmpty;
  }
}
