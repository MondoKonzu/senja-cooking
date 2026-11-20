import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/label_repository.dart';
import '../../data/providers.dart';
import '../../l10n/app_localizations.dart';
import '../name_dialog.dart';

/// Lets the user tick the collections a published recipe is in, like saving
/// a song to playlists. Changes apply immediately.
Future<void> showCollectionsSheet(BuildContext context, int recipeId) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _MembershipSheet(recipeId),
    );

/// Asks for one collection (or a new one) and adds the published recipes to
/// it, then says how many were added. Returns whether one was picked.
Future<bool> addRecipesToCollection(
    BuildContext context, WidgetRef ref, List<int> recipeIds) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final picked = await showModalBottomSheet<(int, String)>(
    context: context,
    isScrollControlled: true,
    builder: (_) => const _PickSheet(),
  );
  if (picked == null) return false;
  final (id, name) = picked;
  final added =
      await ref.read(collectionRepositoryProvider).add(id, recipeIds);
  messenger
    ..clearSnackBars()
    ..showSnackBar(
        SnackBar(content: Text(l10n.addedToCollection(added, name))));
  return true;
}

/// Asks for a name and creates the collection. Returns its id and name, or
/// null when cancelled.
Future<(int, String)?> _createCollection(
    BuildContext context, LabelRepository labels) async {
  final l10n = AppLocalizations.of(context);
  (int, String)? created;
  await showNameDialog(
    context,
    title: l10n.newCollection,
    confirmLabel: l10n.create,
    submit: (name) async {
      final id = await labels.create(LabelKind.collection, name);
      if (id == null) return l10n.nameTaken;
      created = (id, name.trim());
      return null;
    },
  );
  return created;
}

/// Title, the collections and a "New collection" row, scrolling when long.
class _Sheet extends StatelessWidget {
  const _Sheet({required this.children, required this.onNew});

  final List<Widget> children;
  final VoidCallback onNew;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SafeArea(
      child: ConstrainedBox(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.7),
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              title: Text(l10n.addToCollection,
                  style: Theme.of(context).textTheme.titleMedium),
            ),
            ...children,
            ListTile(
              leading: const Icon(Icons.add),
              title: Text(l10n.newCollection),
              onTap: onNew,
            ),
          ],
        ),
      ),
    );
  }
}

class _MembershipSheet extends ConsumerWidget {
  const _MembershipSheet(this.recipeId);

  final int recipeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final collections =
        ref.watch(labelsProvider(LabelKind.collection)).value ?? const [];
    final details = ref.watch(recipeDetailsProvider(recipeId)).value;
    final memberOf = {for (final c in details?.collections ?? []) c.id};
    final repo = ref.read(collectionRepositoryProvider);
    return _Sheet(
      onNew: () async {
        final created =
            await _createCollection(context, ref.read(labelRepositoryProvider));
        if (created != null) await repo.add(created.$1, [recipeId]);
      },
      children: [
        for (final c in collections)
          CheckboxListTile(
            secondary: const Icon(Icons.folder_outlined),
            title: Text(c.name),
            value: memberOf.contains(c.id),
            onChanged: details == null
                ? null
                : (on) => on!
                    ? repo.add(c.id, [recipeId])
                    : repo.remove(c.id, recipeId),
          ),
      ],
    );
  }
}

/// Pops with the chosen collection's id and name.
class _PickSheet extends ConsumerWidget {
  const _PickSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final collections =
        ref.watch(labelsProvider(LabelKind.collection)).value ?? const [];
    return _Sheet(
      onNew: () async {
        final navigator = Navigator.of(context);
        final created =
            await _createCollection(context, ref.read(labelRepositoryProvider));
        if (created != null) navigator.pop(created);
      },
      children: [
        for (final c in collections)
          ListTile(
            leading: const Icon(Icons.folder_outlined),
            title: Text(c.name),
            onTap: () => Navigator.of(context).pop((c.id, c.name)),
          ),
      ],
    );
  }
}
