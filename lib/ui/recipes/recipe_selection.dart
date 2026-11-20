import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../collections/add_to_collection.dart';
import 'delete_recipe.dart';
import 'share_recipes.dart';

/// Long-press selection of published recipes, to add them to a collection,
/// share or delete them. While selecting, [header] is replaced by a bar with those
/// actions, and going back clears the selection.
class RecipeSelection extends ConsumerStatefulWidget {
  const RecipeSelection({
    super.key,
    required this.selectable,
    this.header,
    required this.builder,
  });

  /// Ids that can be selected. Others drop out of the selection, e.g. when
  /// a recipe is deleted meanwhile.
  final Set<int> selectable;
  final Widget? header;

  /// Builds the list below the bar. [toggle] selects or deselects a recipe.
  final Widget Function(
    BuildContext context,
    Set<int> selected,
    void Function(int id) toggle,
  ) builder;

  @override
  ConsumerState<RecipeSelection> createState() => _RecipeSelectionState();
}

class _RecipeSelectionState extends ConsumerState<RecipeSelection> {
  final _selected = <int>{};

  void _toggle(int id) => setState(() {
        if (!_selected.remove(id)) _selected.add(id);
      });

  @override
  Widget build(BuildContext context) {
    _selected.retainAll(widget.selectable);
    final selecting = _selected.isNotEmpty;
    return PopScope(
      canPop: !selecting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(_selected.clear);
      },
      child: Column(
        children: [
          if (selecting)
            _SelectionBar(
              count: _selected.length,
              onClear: () => setState(_selected.clear),
              onAdd: () async {
                if (await addRecipesToCollection(
                      context,
                      ref,
                      _selected.toList(),
                    ) &&
                    mounted) {
                  setState(_selected.clear);
                }
              },
              onShare: (context) =>
                  shareRecipes(context, ref, _selected.toList()),
              onDelete: () async {
                if (await deleteRecipes(context, ref, _selected.toList()) &&
                    mounted) {
                  setState(_selected.clear);
                }
              },
            )
          else if (widget.header != null)
            widget.header!,
          Expanded(child: widget.builder(context, _selected, _toggle)),
        ],
      ),
    );
  }
}

class _SelectionBar extends StatelessWidget {
  const _SelectionBar({
    required this.count,
    required this.onClear,
    required this.onAdd,
    required this.onShare,
    required this.onDelete,
  });

  final int count;
  final VoidCallback onClear;
  final VoidCallback onAdd;

  /// Gets the button's context, to anchor the share sheet.
  final void Function(BuildContext context) onShare;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Material(
      color: Theme.of(context).colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: Row(
          children: [
            IconButton(
              tooltip: l10n.clearSelection,
              icon: const Icon(Icons.close),
              onPressed: onClear,
            ),
            Expanded(
              child: Text(
                l10n.selectedCount(count),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            IconButton(
              tooltip: l10n.delete,
              icon: const Icon(Icons.delete_outline),
              onPressed: onDelete,
            ),
            Builder(
              builder: (context) => IconButton(
                tooltip: l10n.share,
                icon: const Icon(Icons.share_outlined),
                onPressed: () => onShare(context),
              ),
            ),
            IconButton(
              tooltip: l10n.addToCollection,
              icon: const Icon(Icons.playlist_add),
              onPressed: onAdd,
            ),
          ],
        ),
      ),
    );
  }
}
