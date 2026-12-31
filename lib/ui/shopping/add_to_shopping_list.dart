import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../data/shopping_repository.dart';
import '../../domain/shopping_markdown.dart';
import '../../l10n/app_localizations.dart';
import '../format.dart';
import '../name_dialog.dart';
import 'shopping_list_page.dart';

/// Asks for a name and creates a shopping list. Returns its id, or null
/// when cancelled.
Future<int?> createShoppingList(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final repo = ref.read(shoppingRepositoryProvider);
  int? created;
  await showNameDialog(
    context,
    title: l10n.newShoppingList,
    confirmLabel: l10n.create,
    submit: (name) async {
      created = await repo.createList(name);
      return created == null ? l10n.nameTaken : null;
    },
  );
  return created;
}

/// Puts a list read from a file ([parseShoppingMarkdown]) through
/// [addToShoppingList], proposing a new list with the file's name.
Future<void> importShoppingList(
    BuildContext context, WidgetRef ref, ShoppingMarkdown list) {
  final l10n = AppLocalizations.of(context);
  return addToShoppingList(
    context,
    ref,
    [
      for (final i in list.items)
        ShoppingItemInput(i.name,
            quantity: i.quantity, unit: i.unit, isChecked: i.checked),
    ],
    newListName: list.name ?? l10n.shoppingDefaultName,
  );
}

/// Lets the user pick a list and which of [items] to add (all ticked), then
/// adds them and offers to open the list. Without any list, a "Shopping"
/// list is created. With [newListName], a new list of that name is
/// proposed first, created on adding ("name (imported)" when taken).
Future<void> addToShoppingList(
    BuildContext context, WidgetRef ref, List<ShoppingItemInput> items,
    {String? newListName}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context);
  final added = await showModalBottomSheet<(int, String, int)>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _AddSheet(items, newListName: newListName),
  );
  if (added == null) return;
  final (listId, name, count) = added;
  messenger
    ..clearSnackBars()
    ..showSnackBar(SnackBar(
      content: Text(l10n.addedToShoppingList(count, name)),
      action: SnackBarAction(
        label: l10n.open,
        onPressed: () => navigator.push(MaterialPageRoute(
            builder: (_) => ShoppingListPage(listId: listId))),
      ),
      persist: false,
    ));
}

/// Pops with the list's id and name and how many items were added.
class _AddSheet extends ConsumerStatefulWidget {
  const _AddSheet(this.items, {this.newListName});

  final List<ShoppingItemInput> items;
  final String? newListName;

  @override
  ConsumerState<_AddSheet> createState() => _AddSheetState();
}

class _AddSheetState extends ConsumerState<_AddSheet> {
  /// Stands for "New list…" in the list picker.
  static const _newList = -1;

  /// Stands for the proposed list named [_AddSheet.newListName].
  static const _namedList = -2;

  late final _picked = {for (var i = 0; i < widget.items.length; i++) i};
  late int? _listId = widget.newListName == null ? null : _namedList;

  Future<void> _add(List<ShoppingListSummary> lists) async {
    final l10n = AppLocalizations.of(context);
    final navigator = Navigator.of(context);
    final repo = ref.read(shoppingRepositoryProvider);
    var listId = _selected(lists);
    var name = lists.where((s) => s.list.id == listId).firstOrNull?.list.name;
    if (listId == _namedList) {
      (listId, name) = await _createNamed(widget.newListName!);
    } else if (listId == null || name == null) {
      name = l10n.shoppingDefaultName;
      listId = await repo.createList(name);
      if (listId == null) return;
    }
    final chosen = [
      for (final (i, item) in widget.items.indexed)
        if (_picked.contains(i)) item,
    ];
    await repo.addItems(listId, chosen);
    ref.read(lastShoppingListProvider.notifier).set(listId);
    navigator.pop((listId, name, chosen.length));
  }

  /// Creates [name], or "name (imported)", "name (imported 2)" when taken.
  Future<(int, String)> _createNamed(String name) async {
    final l10n = AppLocalizations.of(context);
    final repo = ref.read(shoppingRepositoryProvider);
    for (var n = 1;; n++) {
      final candidate = switch (n) {
        1 => name,
        2 => '$name (${l10n.importedSuffix})',
        _ => '$name (${l10n.importedSuffix} ${n - 1})',
      };
      final id = await repo.createList(candidate);
      if (id != null) return (id, candidate);
    }
  }

  /// The chosen list, else the last one used, else the first.
  int? _selected(List<ShoppingListSummary> lists) {
    bool exists(int? id) => lists.any((s) => s.list.id == id);
    final last = ref.read(lastShoppingListProvider);
    if (_listId == _namedList || exists(_listId)) return _listId;
    if (exists(last)) return last;
    return lists.firstOrNull?.list.id;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final lists = ref.watch(shoppingListsProvider).value;
    final selected = lists == null ? null : _selected(lists);
    return SafeArea(
      child: ConstrainedBox(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
              child: Text(l10n.addToShoppingList,
                  style: theme.textTheme.titleLarge),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: l10n.shoppingList,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    value: selected,
                    isExpanded: true,
                    hint: Text(l10n.shoppingDefaultName),
                    items: [
                      if (widget.newListName case final name?)
                        DropdownMenuItem(
                          value: _namedList,
                          child: Text(l10n.newShoppingListNamed(name)),
                        ),
                      for (final s in lists ?? const <ShoppingListSummary>[])
                        DropdownMenuItem(
                            value: s.list.id, child: Text(s.list.name)),
                      DropdownMenuItem(
                        value: _newList,
                        child: Text('${l10n.newShoppingList}…'),
                      ),
                    ],
                    onChanged: (id) async {
                      if (id != _newList) return setState(() => _listId = id);
                      final created = await createShoppingList(context, ref);
                      if (created != null) setState(() => _listId = created);
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final (i, item) in widget.items.indexed)
                    CheckboxListTile(
                      value: _picked.contains(i),
                      onChanged: (on) => setState(
                          () => on! ? _picked.add(i) : _picked.remove(i)),
                      title: Text(
                        item.name,
                        style: item.isChecked
                            ? const TextStyle(
                                decoration: TextDecoration.lineThrough)
                            : null,
                      ),
                      subtitle: item.quantity == null
                          ? null
                          : Text(formatAmount(
                              context, item.quantity, item.unit)),
                      controlAffinity: ListTileControlAffinity.leading,
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              child: FilledButton(
                onPressed: _picked.isEmpty || lists == null
                    ? null
                    : () => _add(lists),
                child: Text(l10n.addItemsButton(_picked.length)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
