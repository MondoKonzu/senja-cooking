import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../domain/drafts.dart';
import '../../l10n/app_localizations.dart';
import '../empty_state.dart';
import '../section_header.dart';
import 'delete_recipe.dart';
import 'recipe_detail_page.dart';
import 'recipe_editor_page.dart';
import 'recipe_selection.dart';
import 'recipe_tile.dart';

/// Body of the Recipes tab: drafts, then all published recipes. Search,
/// filters and collections are on the Home tab. Drafts open in the editor,
/// published recipes in the detail page. A long press selects published
/// recipes to add to a collection or share.
class RecipeList extends ConsumerWidget {
  const RecipeList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final drafts = ref.watch(draftsProvider);
    final index = ref.watch(searchIndexProvider);

    if (drafts.hasError || index.hasError) {
      return Center(child: Text(l10n.errorGeneric));
    }
    final (d, all) = (drafts.value, index.value);
    if (d == null || all == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (d.isEmpty && all.isEmpty) {
      return EmptyState(l10n.emptyRecipes, hint: l10n.emptyRecipesHint);
    }
    final now = DateTime.now();

    return RecipeSelection(
      selectable: {for (final e in all) e.summary.recipe.id},
      builder: (context, selected, toggle) => ListView(
        padding: const EdgeInsets.only(bottom: 88), // clear the FAB
        children: [
          if (selected.isEmpty && d.isNotEmpty) ...[
            SectionHeader(l10n.drafts),
            for (final summary in d)
              RecipeTile(
                summary,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        RecipeEditorPage(recipeId: summary.recipe.id),
                  ),
                ),
                trailing: isStaleDraft(summary.recipe.updatedAt, now)
                    ? IconButton(
                        tooltip: l10n.delete,
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => deleteRecipe(
                          context,
                          ref,
                          id: summary.recipe.id,
                          title: summary.recipe.title,
                          leavePage: false,
                        ),
                      )
                    : null,
              ),
          ],
          if (all.isNotEmpty) SectionHeader(l10n.allRecipes),
          for (final e in all)
            RecipeTile(
              e.summary,
              selected: selected.contains(e.summary.recipe.id),
              onTap: selected.isNotEmpty
                  ? () => toggle(e.summary.recipe.id)
                  : () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              RecipeDetailPage(recipeId: e.summary.recipe.id),
                        ),
                      ),
              onLongPress: () => toggle(e.summary.recipe.id),
            ),
        ],
      ),
    );
  }
}
