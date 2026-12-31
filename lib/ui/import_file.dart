import 'dart:convert';
import 'dart:developer';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/providers.dart';
import '../data/recipe_file.dart';
import '../data/recipe_import.dart';
import '../domain/shopping_markdown.dart';
import '../l10n/app_localizations.dart';
import 'recipes/recipe_detail_page.dart';
import 'shopping/add_to_shopping_list.dart';

/// Lets the user pick a recipe file or library backup and imports it with
/// [importFile].
Future<void> pickAndImportFile(BuildContext context, WidgetRef ref,
    {ValueChanged<bool>? onBusy}) async {
  final bytes = await ref.read(pickFileProvider)();
  if (bytes == null || !context.mounted) return;
  await importFileBytes(context, ref, bytes, onBusy: onBusy);
}

/// Imports a recipe file, library backup or shopping list (Markdown or
/// plain text, [parseShoppingMarkdown]), from the picker or opened with
/// the app. Says so when it can't be read.
Future<void> importFileBytes(BuildContext context, WidgetRef ref,
    Uint8List bytes, {ValueChanged<bool>? onBusy}) async {
  final RecipeFile file;
  try {
    file = RecipeFile.decode(bytes);
  } on FormatException {
    if (_shoppingListIn(bytes) case final list?) {
      return importShoppingList(context, ref, list);
    }
    _showFailed(context);
    return;
  }
  await importFile(context, ref, file, onBusy: onBusy);
}

/// The one way files are imported. Asks whether to duplicate, merge or
/// replace for library backups, collections and recipes already in the
/// app; other files are just added. A single imported recipe opens right
/// away. [onBusy] tells when the import runs.
Future<void> importFile(
  BuildContext context,
  WidgetRef ref,
  RecipeFile file, {
  ValueChanged<bool>? onBusy,
}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context);
  final importer = ref.read(recipeImporterProvider);
  final ImportPreview preview;
  try {
    preview = await importer.preview(file);
  } on FormatException {
    if (context.mounted) _showFailed(context);
    return;
  }
  if (!context.mounted) return;
  if (preview.recipes == 0 && !preview.isLibrary) {
    messenger
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(l10n.noRecipesInFile)));
    return;
  }
  var mode = ImportMode.merge; // nothing to merge with: everything is added
  if (preview.asksMode) {
    final picked = await _pickMode(context, preview);
    if (picked == null || !context.mounted) return;
    if (preview.isLibrary &&
        picked == ImportMode.replace &&
        !await _confirmReplaceLibrary(context)) {
      return;
    }
    mode = picked;
  }
  final wipe = preview.isLibrary && mode == ImportMode.replace;

  onBusy?.call(true);
  messenger.clearSnackBars(); // e.g. an undo for a recipe that may be gone
  try {
    final result =
        await importer.run(file, mode, copySuffix: l10n.importedSuffix);
    if (wipe) _invalidateRestoredState(ref);
    messenger.showSnackBar(SnackBar(
      content: Text(wipe
          ? l10n.libraryRestored
          : l10n.importSummary(
              result.added, result.updated, result.unchanged)),
    ));
    if (!preview.isLibrary &&
        preview.collections.isEmpty &&
        result.recipeIds.length == 1) {
      await _openImportedRecipe(navigator, result.recipeIds.single);
    }
  } on FormatException {
    messenger.showSnackBar(SnackBar(content: Text(l10n.importFailed)));
  } catch (e, s) {
    log('Import failed', error: e, stackTrace: s);
    messenger.showSnackBar(SnackBar(content: Text(l10n.errorGeneric)));
  } finally {
    onBusy?.call(false);
  }
}

/// The shopping list in a UTF-8 text file, if it is one.
ShoppingMarkdown? _shoppingListIn(Uint8List bytes) {
  try {
    return parseShoppingMarkdown(utf8.decode(bytes));
  } on FormatException {
    return null;
  }
}

/// Settings came from the backup, and kept ids are no longer valid.
void _invalidateRestoredState(WidgetRef ref) {
  ref
    ..invalidate(themeModeProvider)
    ..invalidate(hemisphereProvider)
    ..invalidate(languageProvider)
    ..invalidate(recentSearchesProvider)
    ..invalidate(recipeFilterProvider)
    ..invalidate(cookSearchProvider)
    ..invalidate(lastShoppingListProvider);
}

Future<void> _openImportedRecipe(NavigatorState navigator, int id) =>
    navigator.push(
        MaterialPageRoute(builder: (_) => RecipeDetailPage(recipeId: id)));

void _showFailed(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(l10n.importFailed)));
}

/// What the file holds and overlaps with, then the three modes.
Future<ImportMode?> _pickMode(BuildContext context, ImportPreview p) {
  final l10n = AppLocalizations.of(context);
  final what = switch (p.collections) {
    _ when p.isLibrary => l10n.importWhatLibrary(p.recipes),
    [final name] => l10n.importWhatCollection(p.recipes, name),
    [] => l10n.importWhatRecipes(p.recipes),
    final names => l10n.importWhatCollections(p.recipes, names.length),
  };
  final details = [
    what,
    if (p.matching > 0) l10n.importMatching(p.matching),
    if (p.existingCollections > 0 && !p.isLibrary)
      l10n.importExistingCollections(p.existingCollections),
  ];
  return showModalBottomSheet<ImportMode>(
    context: context,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(
          title: Text(l10n.importHow,
              style: Theme.of(context).textTheme.titleMedium),
          subtitle: Text(details.join('\n')),
        ),
        for (final (mode, icon, title, hint) in [
          (ImportMode.duplicate, Icons.library_add_outlined,
              l10n.importDuplicate, l10n.importDuplicateHint),
          (ImportMode.merge, Icons.call_merge, l10n.importMerge,
              l10n.importMergeHint),
          (ImportMode.replace, Icons.swap_horiz, l10n.importReplace,
              p.isLibrary ? l10n.importReplaceLibraryHint : l10n.importReplaceHint),
        ])
          ListTile(
            leading: Icon(icon),
            title: Text(title),
            subtitle: Text(hint),
            onTap: () => Navigator.of(context).pop(mode),
          ),
      ]),
    ),
  );
}

Future<bool> _confirmReplaceLibrary(BuildContext context) async {
  final l10n = AppLocalizations.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.importLibraryTitle),
      content: Text(l10n.importLibraryBody),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.replace),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}
