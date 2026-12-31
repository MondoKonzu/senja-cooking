import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/label_repository.dart';
import '../../data/providers.dart';
import '../../data/recipe_file.dart';
import '../../domain/qr_frames.dart';
import '../../l10n/app_localizations.dart';
import '../qr.dart';
import '../share_sheet.dart';

/// Asks how to share the published recipes among [ids] ([pickShareWay]: a
/// recipe file with their photos, or a QR code, animated when large, with
/// reduced covers if wanted) and opens the share sheet or shows the code.
/// Drafts are never shared. [name] (a tag or collection) names the file
/// when there are several recipes. The recipe file also carries the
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
  final way = await pickShareWay(context,
      title: l10n.shareRecipes(recipes.length),
      subtitle: name,
      fileHint: l10n.shareAsFileRecipesHint);
  if (way == null || !context.mounted) return;

  final subject = recipes.length == 1 ? recipes.single.recipe.title : name;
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

  if (way == ShareWay.file) return shareFile();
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

/// "Pasta e fagioli" -> "pasta-e-fagioli", or [fallback] when nothing is
/// left.
String fileNameFor(String title, {String fallback = 'recipe'}) {
  final name = title
      .toLowerCase()
      .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  return name.isEmpty ? fallback : name;
}
