import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/collection_repository.dart';
import '../../data/providers.dart';
import '../../data/recipe_repository.dart';
import '../../domain/collection_sort.dart';
import '../../l10n/app_localizations.dart';
import '../recipes/recipe_detail_page.dart';
import '../recipes/recipe_tile.dart';
import '../recipes/share_recipes.dart';
import 'collection_actions.dart';

enum _Action { rename, color, delete }

/// One collection's recipes, sorted as chosen. Recipes can be removed (with
/// undo) and, in the custom order, dragged, and the whole collection can
/// be shared. Recipes are added from their own page or by selecting them in
/// a list, not from here.
class CollectionPage extends ConsumerStatefulWidget {
  const CollectionPage({super.key, required this.collectionId});

  final int collectionId;

  @override
  ConsumerState<CollectionPage> createState() => _CollectionPageState();
}

class _CollectionPageState extends ConsumerState<CollectionPage> {
  /// The order just dragged to, shown until the database catches up so the
  /// list doesn't jump back for a frame.
  List<RecipeSummary>? _dragged;

  CollectionRepository get _repo => ref.read(collectionRepositoryProvider);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final provider = collectionContentsProvider(widget.collectionId);
    ref.listen(provider, (_, _) {
      if (_dragged != null) setState(() => _dragged = null);
    });
    final contents = ref.watch(provider);
    final c = contents.value;

    return Scaffold(
      appBar: AppBar(
        title: Text(c?.collection.name ?? ''),
        actions: [
          if (c != null) ...[
            PopupMenuButton<CollectionSort>(
              tooltip: l10n.sortBy,
              icon: const Icon(Icons.sort),
              initialValue: c.collection.sortMode,
              onSelected: (mode) => _repo.setSortMode(widget.collectionId, mode),
              itemBuilder: (_) => [
                for (final mode in CollectionSort.values)
                  CheckedPopupMenuItem(
                    value: mode,
                    checked: mode == c.collection.sortMode,
                    child: Text(_sortLabel(l10n, mode)),
                  ),
              ],
            ),
            Builder(
              builder: (context) => IconButton(
                tooltip: l10n.shareCollection,
                icon: const Icon(Icons.share_outlined),
                onPressed: c.recipes.isEmpty
                    ? null
                    : () => shareCollections(
                        context, ref, [widget.collectionId],
                        name: c.collection.name),
              ),
            ),
            PopupMenuButton<_Action>(
              onSelected: (action) => switch (action) {
                _Action.rename => _rename(c),
                _Action.color => _pickColor(c),
                _Action.delete => _delete(c),
              },
              itemBuilder: (_) => [
                for (final (action, icon, label) in [
                  (_Action.rename, Icons.edit_outlined, l10n.rename),
                  (_Action.color, Icons.palette_outlined, l10n.collectionColor),
                  (_Action.delete, Icons.delete_outline, l10n.delete),
                ])
                  PopupMenuItem(
                    value: action,
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(icon),
                      title: Text(label),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
      body: switch (contents) {
        AsyncData(value: final c?) => _list(c),
        AsyncData() => Center(child: Text(l10n.noCollections)),
        AsyncError() => Center(child: Text(l10n.errorGeneric)),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }

  Widget _list(CollectionContents c) {
    final l10n = AppLocalizations.of(context);
    final recipes = _dragged ?? c.recipes;
    if (recipes.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(l10n.emptyCollection, textAlign: TextAlign.center),
        ),
      );
    }
    final manual = c.collection.sortMode == CollectionSort.manual;

    Widget tile(int index, RecipeSummary s) => RecipeTile(
          s,
          key: ValueKey(s.recipe.id),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => RecipeDetailPage(recipeId: s.recipe.id))),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton(
              tooltip: l10n.removeFromCollection,
              icon: const Icon(Icons.remove_circle_outline),
              onPressed: () => _remove(c, s),
            ),
            if (manual)
              ReorderableDragStartListener(
                index: index,
                child: const Padding(
                  padding: EdgeInsets.all(8),
                  child: Icon(Icons.drag_handle),
                ),
              ),
          ]),
        );

    if (!manual) {
      return ListView(children: [
        for (final (i, s) in recipes.indexed) tile(i, s),
      ]);
    }
    return ReorderableListView(
      buildDefaultDragHandles: false,
      onReorderItem: (oldIndex, newIndex) {
        final order = List.of(recipes);
        order.insert(newIndex, order.removeAt(oldIndex));
        setState(() => _dragged = order);
        _repo.reorder(
            widget.collectionId, [for (final s in order) s.recipe.id]);
      },
      children: [
        for (final (i, s) in recipes.indexed) tile(i, s),
      ],
    );
  }

  Future<void> _remove(CollectionContents c, RecipeSummary s) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final link = await _repo.remove(widget.collectionId, s.recipe.id);
    if (link == null) return;
    messenger
      ..clearSnackBars()
      ..showSnackBar(SnackBar(
        content: Text(l10n.removedFromCollection(c.collection.name)),
        action: SnackBarAction(
            label: l10n.undo, onPressed: () => _repo.restore(link)),
        persist: false,
      ));
  }

  CollectionRef _ref(CollectionContents c) => (
        id: c.collection.id,
        name: c.collection.name,
        color: c.collection.color,
        recipeCount: c.recipes.length,
      );

  Future<void> _rename(CollectionContents c) =>
      renameCollection(context, ref, _ref(c));

  Future<void> _pickColor(CollectionContents c) =>
      recolorCollections(context, ref, [_ref(c)]);

  Future<void> _delete(CollectionContents c) async {
    final navigator = Navigator.of(context);
    if (await deleteCollections(context, ref, [_ref(c)])) navigator.pop();
  }
}

String _sortLabel(AppLocalizations l10n, CollectionSort mode) =>
    switch (mode) {
      CollectionSort.manual => l10n.sortManual,
      CollectionSort.alphabetical => l10n.sortAlphabetical,
      CollectionSort.mostOpened => l10n.sortMostOpened,
    };
