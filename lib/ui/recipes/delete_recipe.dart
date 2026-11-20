import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../l10n/app_localizations.dart';

/// Asks for confirmation, then deletes the recipe, leaves the current page
/// (unless [leavePage] is false, e.g. when deleting from a list) and offers
/// to undo.
/// [onConfirmed] runs right before leaving, e.g. to stop an editor from
/// saving the recipe again on its way out. Returns whether it was deleted.
Future<bool> deleteRecipe(BuildContext context, WidgetRef ref,
    {required int id,
    required String title,
    VoidCallback? onConfirmed,
    bool leavePage = true}) async {
  final l10n = AppLocalizations.of(context);
  if (title.trim().isEmpty) title = l10n.untitled;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.deleteRecipeTitle),
      content: Text(l10n.deleteRecipeBody(title)),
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
  if (confirmed != true || !context.mounted) return false;

  final repo = ref.read(recipeRepositoryProvider);
  final messenger = ScaffoldMessenger.of(context);
  onConfirmed?.call();
  // Leave first, so the page does not briefly show "not found".
  if (leavePage) Navigator.of(context).pop();
  final snapshot = await repo.delete(id);
  if (snapshot == null) return true;
  messenger.clearSnackBars(); // don't wait behind e.g. "Recipe published"
  final closed = messenger
      .showSnackBar(SnackBar(
        content: Text(l10n.recipeDeleted),
        action: SnackBarAction(
            label: l10n.undo, onPressed: () => repo.restore(snapshot)),
        persist: false, // an action would otherwise keep it open
      ))
      .closed;
  closed.then((reason) {
    if (reason != SnackBarClosedReason.action) repo.finishDelete(snapshot);
  });
  return true;
}

/// Asks for confirmation, then deletes the recipes [ids] and offers to undo
/// them all at once. Returns whether they were deleted.
Future<bool> deleteRecipes(
    BuildContext context, WidgetRef ref, List<int> ids) async {
  final l10n = AppLocalizations.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.deleteRecipesTitle(ids.length)),
      content: Text(l10n.deleteRecipesBody(ids.length)),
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
  if (confirmed != true || !context.mounted) return false;

  final repo = ref.read(recipeRepositoryProvider);
  final messenger = ScaffoldMessenger.of(context);
  final snapshots = await repo.deleteAll(ids);
  if (snapshots.isEmpty) return true;
  messenger.clearSnackBars();
  final closed = messenger
      .showSnackBar(SnackBar(
        content: Text(l10n.recipesDeleted(snapshots.length)),
        action: SnackBarAction(
            label: l10n.undo, onPressed: () => repo.restoreAll(snapshots)),
        persist: false,
      ))
      .closed;
  closed.then((reason) {
    if (reason != SnackBarClosedReason.action) {
      repo.deletePhotosIfUnused(
          [for (final d in snapshots) ...d.photos.map((p) => p.path)]);
    }
  });
  return true;
}
