import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/label_repository.dart';
import '../../data/providers.dart';
import '../../data/recipe_file.dart';
import '../../data/recipe_repository.dart';
import '../../domain/qr_frames.dart';
import '../../domain/units.dart';
import '../../l10n/app_localizations.dart';
import '../format.dart';
import '../qr.dart';

enum _ShareFormat { text, file, qr }

const _recipeTextSeparator = '\n\n---\n\n';
const _pickerSheetMaxHeightFactor = 0.8;

/// Asks how to share the published recipes among [ids] (readable text, a
/// recipe file with their photos, or a QR code, animated when large, with
/// reduced covers if wanted) and opens the share sheet or shows the code. Drafts are never shared. [name] (a tag or collection) names the
/// file when there are several recipes. The recipe file also carries the
/// collections in [collectionIds] (name, order and sort mode), so they are
/// recreated on import; their recipes should be among [ids].
Future<void> shareRecipes(BuildContext context, WidgetRef ref, List<int> ids,
    {String? name, List<int> collectionIds = const []}) async {
  final l10n = AppLocalizations.of(context);
  final box = context.findRenderObject() as RenderBox?;
  final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
  final repo = ref.read(recipeRepositoryProvider);
  final recipes = [
    for (final id in ids)
      if (await repo.getRecipe(id) case final d? when !d.recipe.isDraft) d,
  ];
  if (!context.mounted) return;
  if (recipes.isEmpty) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(l10n.nothingToShare)));
    return;
  }
  final format = await showModalBottomSheet<_ShareFormat>(
    context: context,
    builder: (context) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(
          title: Text(l10n.shareRecipes(recipes.length),
              style: Theme.of(context).textTheme.titleMedium),
          subtitle: name == null ? null : Text(name),
        ),
        for (final (format, icon, title, hint) in [
          (_ShareFormat.text, Icons.notes, l10n.shareAsText,
              l10n.shareAsTextHint),
          (_ShareFormat.file, Icons.description_outlined, l10n.shareAsFile,
              l10n.shareAsFileHint),
          (_ShareFormat.qr, Icons.qr_code_2, l10n.shareAsQr,
              l10n.shareAsQrHint),
        ])
          ListTile(
            leading: Icon(icon),
            title: Text(title),
            subtitle: Text(hint),
            onTap: () => Navigator.of(context).pop(format),
          ),
      ]),
    ),
  );
  if (format == null || !context.mounted) return;

  final subject = recipes.length == 1 ? recipes.single.recipe.title : name;
  if (format == _ShareFormat.text) {
    final text = [for (final d in recipes) recipeText(context, d)]
        .join(_recipeTextSeparator);
    return ref.read(shareTextProvider)(text, subject: subject, origin: origin);
  }
  Future<void> shareFile() async {
    final bytes = await ref.read(recipeFilesProvider).export(
        [for (final d in recipes) d.recipe.id],
        collectionIds: collectionIds);
    final base = fileNameFor(subject ?? l10n.recipesFileName);
    await ref.read(shareFileProvider)(
      bytes,
      fileName: '$base.${RecipeFile.extensionFor(RecipeFileKind.recipes)}',
      mimeType: RecipeFile.mimeType,
      subject: subject,
      origin: origin,
    );
  }

  if (format == _ShareFormat.file) return shareFile();
  final files = ref.read(recipeFilesProvider);
  final shown = [for (final d in recipes) d.recipe.id];
  final bytes = await files.export(shown,
      collectionIds: collectionIds, photos: PhotoExport.none);
  if (!context.mounted) return;
  if (bytes.length <= qrMaxAnimatedBytes) {
    return showQrCode(
      context,
      subject ?? l10n.recipeCount(recipes.length),
      bytes: bytes,
      hint: l10n.recipeQrScanHint,
      withPhotos: recipes.any((d) => d.photos.isNotEmpty)
          ? () => files.export(shown,
              collectionIds: collectionIds, photos: PhotoExport.cover)
          : null,
    );
  }
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(
      content: Text(l10n.qrTooLarge),
      action: SnackBarAction(label: l10n.shareFile, onPressed: shareFile),
    ));
}

/// Shares the published recipes with a tag, or a collection (in its
/// order, and as a collection in the recipe file), named after it.
Future<void> shareLabel(BuildContext context, WidgetRef ref, LabelKind kind,
    int id, String name) async {
  if (kind == LabelKind.collection) {
    return shareCollections(context, ref, [id], name: name);
  }
  final ids =
      await ref.read(labelRepositoryProvider).publishedRecipeIds(kind, id);
  if (!context.mounted) return;
  await shareRecipes(context, ref, ids, name: name);
}

/// Shares the collections [ids] with their recipes, in each collection's
/// order. [name] defaults to the collections' names.
Future<void> shareCollections(
    BuildContext context, WidgetRef ref, List<int> ids,
    {String? name}) async {
  final repo = ref.read(collectionRepositoryProvider);
  final names = <String>[];
  final recipeIds = <int>{};
  for (final id in ids) {
    final c = await repo.get(id);
    if (c == null) continue;
    names.add(c.collection.name);
    recipeIds.addAll([for (final s in c.recipes) s.recipe.id]);
  }
  if (!context.mounted) return;
  await shareRecipes(context, ref, recipeIds.toList(),
      name: name ?? names.join(', '), collectionIds: ids);
}

/// Lets the user tick several collections, then shares them.
Future<void> pickAndShareCollections(BuildContext context, WidgetRef ref,
    List<Label> collections) async {
  final l10n = AppLocalizations.of(context);
  final picked = await showModalBottomSheet<List<int>>(
    context: context,
    isScrollControlled: true,
    builder: (context) {
      final selected = <int>{};
      return StatefulBuilder(
        builder: (context, setState) => SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height *
                    _pickerSheetMaxHeightFactor),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              ListTile(
                title: Text(l10n.shareCollections,
                    style: Theme.of(context).textTheme.titleMedium),
              ),
              Flexible(
                child: ListView(shrinkWrap: true, children: [
                  for (final c in collections)
                    CheckboxListTile(
                      value: selected.contains(c.id),
                      enabled: c.recipeCount > 0,
                      title: Text(c.name),
                      subtitle: Text(l10n.recipeCount(c.recipeCount)),
                      onChanged: (on) => setState(() => on!
                          ? selected.add(c.id)
                          : selected.remove(c.id)),
                    ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.icon(
                    icon: const Icon(Icons.share_outlined),
                    label: Text(l10n.share),
                    onPressed: selected.isEmpty
                        ? null
                        : () => Navigator.of(context).pop([
                              for (final c in collections)
                                if (selected.contains(c.id)) c.id,
                            ]),
                  ),
                ),
              ),
            ]),
          ),
        ),
      );
    },
  );
  if (picked == null || !context.mounted) return;
  await shareCollections(context, ref, picked);
}

/// "Pasta e fagioli" -> "pasta-e-fagioli", or [fallback] when nothing is
/// left.
String fileNameFor(String title, {String fallback = 'recipe'}) {
  final name = title
      .toLowerCase()
      .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  return name.isEmpty ? fallback : name;
}

/// The recipe as plain text for messaging apps, as written (not scaled).
String recipeText(BuildContext context, RecipeDetails d) {
  final l10n = AppLocalizations.of(context);
  final r = d.recipe;
  final total = d.totalMinutes;
  final facts = [
    if (r.servings != null) l10n.servingsCount(r.servings!),
    if (r.prepMinutes != null) '${l10n.prep}: ${l10n.minutes(r.prepMinutes!)}',
    if (r.cookMinutes != null) '${l10n.cook}: ${l10n.minutes(r.cookMinutes!)}',
    if (total != null) '${l10n.total}: ${l10n.minutes(total)}',
  ];
  String ingredient(String name, double? quantity, String? unit, String? note) {
    final named = note == null ? name : '$name, $note';
    return quantity == null
        ? '$named (${l10n.toTaste})'
        : '${formatAmount(context, quantity, Unit.fromCode(unit))} $named';
  }

  return [
    r.title,
    if (r.description != null) ...['', r.description!],
    if (facts.isNotEmpty) ...['', facts.join(' · ')],
    if (d.ingredients.isNotEmpty) ...[
      '',
      l10n.ingredients,
      for (final i in d.ingredients)
        '- ${ingredient(i.name, i.quantity, i.unit, i.note)}',
    ],
    if (d.tools.isNotEmpty) ...[
      '',
      l10n.tools,
      for (final t in d.tools) '- ${t.name}',
    ],
    if (d.steps.isNotEmpty) ...[
      '',
      l10n.steps,
      for (final (n, s) in d.steps.indexed) '${n + 1}. ${s.body}',
    ],
    if (r.notes != null) ...['', l10n.fieldNotes, r.notes!],
    if (r.source != null) ...['', '${l10n.source}: ${r.source}'],
  ].join('\n');
}
