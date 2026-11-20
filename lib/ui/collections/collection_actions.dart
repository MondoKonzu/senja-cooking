import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/label_repository.dart';
import '../../data/providers.dart';
import '../../l10n/app_localizations.dart';
import '../labels/labels_page.dart';
import '../name_dialog.dart';
import '../recipes/share_recipes.dart';
import '../theme.dart';
import 'color_sheet.dart';

/// What a collection action needs to know about one collection.
typedef CollectionRef = ({int id, String name, int? color, int recipeCount});

CollectionRef collectionRef(Label l) =>
    (id: l.id, name: l.name, color: l.color, recipeCount: l.recipeCount);

/// Asks for a name and creates a collection (it goes first).
Future<void> createCollection(BuildContext context, WidgetRef ref) {
  final l10n = AppLocalizations.of(context);
  return showNameDialog(
    context,
    title: l10n.newCollection,
    confirmLabel: l10n.create,
    submit: (name) async => await ref
                .read(labelRepositoryProvider)
                .create(LabelKind.collection, name) ==
            null
        ? l10n.nameTaken
        : null,
  );
}

Future<void> renameCollection(
    BuildContext context, WidgetRef ref, CollectionRef c) {
  final l10n = AppLocalizations.of(context);
  final labels = ref.read(labelRepositoryProvider);
  return showNameDialog(
    context,
    title: l10n.rename,
    confirmLabel: l10n.save,
    initialName: c.name,
    submit: (name) async =>
        await labels.rename(LabelKind.collection, c.id, name)
            ? null
            : l10n.nameTaken,
  );
}

/// Picks one color for all of [collections], starting from the first's.
/// Returns whether one was saved.
Future<bool> recolorCollections(
    BuildContext context, WidgetRef ref, List<CollectionRef> collections) async {
  if (collections.isEmpty) return false;
  final first = collections.first;
  final current =
      KitchenColors.of(context).collectionGlaze(first.id, first.color).background;
  final picked = await pickCollectionColor(
    context,
    name: [for (final c in collections) c.name].join(', '),
    initial: current,
  );
  if (picked == null) return false;
  final repo = ref.read(collectionRepositoryProvider);
  for (final c in collections) {
    await repo.setColor(c.id, picked.toARGB32());
  }
  return true;
}

/// Asks first; the recipes are kept. Returns whether they were deleted.
Future<bool> deleteCollections(
    BuildContext context, WidgetRef ref, List<CollectionRef> collections) async {
  if (collections.isEmpty) return false;
  final labels = ref.read(labelRepositoryProvider);
  final confirmed = collections.length == 1
      ? await confirmDeleteLabel(
          context, LabelKind.collection, collections.single.name)
      : await _confirmDeleteMany(context, collections.length);
  if (!confirmed) return false;
  for (final c in collections) {
    await labels.delete(LabelKind.collection, c.id);
  }
  return true;
}

Future<bool> _confirmDeleteMany(BuildContext context, int count) async {
  final l10n = AppLocalizations.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.deleteCollectionsTitle(count)),
      content: Text(l10n.deleteCollectionsBody),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.delete),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

/// Replaces a header while collections are selected: rename (one only),
/// color, share and delete. Changing the order of recipes inside a
/// collection stays on its own page. [onDone] clears the selection.
class CollectionSelectionBar extends ConsumerWidget {
  const CollectionSelectionBar({
    super.key,
    required this.selected,
    required this.onDone,
  });

  final List<CollectionRef> selected;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final one = selected.length == 1 ? selected.single : null;
    return Material(
      color: Theme.of(context).colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            IconButton(
              tooltip: l10n.clearSelection,
              icon: const Icon(Icons.close),
              onPressed: onDone,
            ),
            Expanded(
              child: Text(
                l10n.selectedCount(selected.length),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            if (one != null)
              IconButton(
                tooltip: l10n.rename,
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => renameCollection(context, ref, one),
              ),
            IconButton(
              tooltip: l10n.collectionColor,
              icon: const Icon(Icons.palette_outlined),
              onPressed: () => recolorCollections(context, ref, selected),
            ),
            Builder(
              builder: (context) => IconButton(
                tooltip: l10n.share,
                icon: const Icon(Icons.share_outlined),
                onPressed: selected.every((c) => c.recipeCount == 0)
                    ? null
                    : () => shareCollections(
                        context, ref, [for (final c in selected) c.id]),
              ),
            ),
            IconButton(
              tooltip: l10n.delete,
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                if (await deleteCollections(context, ref, selected)) onDone();
              },
            ),
          ],
        ),
      ),
    );
  }
}
