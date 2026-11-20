import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/label_repository.dart';
import '../../data/providers.dart';
import '../../l10n/app_localizations.dart';
import '../theme.dart';
import 'collection_actions.dart';
import 'collection_page.dart';

/// Every collection, in the user's order, which Home's strip follows.
/// Drag the handles to reorder; long-press to select some for renaming,
/// recoloring, sharing or deleting.
class CollectionsPage extends ConsumerStatefulWidget {
  const CollectionsPage({super.key});

  @override
  ConsumerState<CollectionsPage> createState() => _CollectionsPageState();
}

class _CollectionsPageState extends ConsumerState<CollectionsPage> {
  final _selected = <int>{};

  /// The order just dragged to, shown until the database catches up so the
  /// list doesn't jump back for a frame.
  List<Label>? _dragged;

  void _toggle(int id) => setState(() {
        if (!_selected.remove(id)) _selected.add(id);
      });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final provider = labelsProvider(LabelKind.collection);
    ref.listen(provider, (_, _) {
      if (_dragged != null) setState(() => _dragged = null);
    });
    final collections = ref.watch(provider);
    final all = _dragged ?? collections.value;
    _selected.retainAll({for (final c in all ?? const <Label>[]) c.id});
    final selecting = _selected.isNotEmpty;

    return PopScope(
      canPop: !selecting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(_selected.clear);
      },
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.allCollections)),
        floatingActionButton: FloatingActionButton(
          tooltip: l10n.newCollection,
          onPressed: () => createCollection(context, ref),
          child: const Icon(Icons.add),
        ),
        body: switch ((collections, all)) {
          (AsyncError(), _) => Center(child: Text(l10n.errorGeneric)),
          (_, null) => const Center(child: CircularProgressIndicator()),
          (_, final all?) when all.isEmpty =>
            Center(child: Text(l10n.noCollections)),
          (_, final all?) => Column(
              children: [
                if (selecting)
                  CollectionSelectionBar(
                    selected: [
                      for (final c in all)
                        if (_selected.contains(c.id)) collectionRef(c),
                    ],
                    onDone: () => setState(_selected.clear),
                  ),
                Expanded(child: _list(all)),
              ],
            ),
        },
      ),
    );
  }

  Widget _list(List<Label> all) {
    final l10n = AppLocalizations.of(context);
    final kitchen = KitchenColors.of(context);
    final selecting = _selected.isNotEmpty;
    return ReorderableListView(
      buildDefaultDragHandles: false,
      // Room for the button.
      padding: const EdgeInsets.only(bottom: 88),
      onReorderItem: (oldIndex, newIndex) {
        final order = List.of(all);
        order.insert(newIndex, order.removeAt(oldIndex));
        setState(() => _dragged = order);
        ref
            .read(collectionRepositoryProvider)
            .reorderCollections([for (final c in order) c.id]);
      },
      children: [
        for (final (i, c) in all.indexed)
          ListTile(
            key: ValueKey(c.id),
            selected: _selected.contains(c.id),
            leading: _ColorBadge(
              glaze: kitchen.collectionGlaze(c.id, c.color),
              selected: _selected.contains(c.id),
            ),
            title: Text(c.name),
            subtitle: Text(l10n.recipeCount(c.recipeCount)),
            trailing: ReorderableDragStartListener(
              index: i,
              child: Tooltip(
                message: l10n.reorderHint,
                child: const Padding(
                  padding: EdgeInsets.all(8),
                  child: Icon(Icons.drag_handle),
                ),
              ),
            ),
            onTap: selecting
                ? () => _toggle(c.id)
                : () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => CollectionPage(collectionId: c.id))),
            onLongPress: () => _toggle(c.id),
          ),
      ],
    );
  }
}

/// The collection's color with a folder, or a check when selected.
class _ColorBadge extends StatelessWidget {
  const _ColorBadge({required this.glaze, required this.selected});

  final Glaze glaze;
  final bool selected;

  @override
  Widget build(BuildContext context) => Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: glaze.background,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(
          selected ? Icons.check : Icons.folder_outlined,
          color: glaze.foreground,
        ),
      );
}
