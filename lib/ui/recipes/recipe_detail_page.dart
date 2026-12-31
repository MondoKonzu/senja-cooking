import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database.dart';
import '../../data/providers.dart';
import '../../data/recipe_repository.dart';
import '../../data/shopping_repository.dart';
import '../../domain/recipe_input.dart';
import '../../domain/units.dart';
import '../../l10n/app_localizations.dart';
import '../collections/add_to_collection.dart';
import '../format.dart';
import '../photo_image.dart';
import '../shopping/add_to_shopping_list.dart';
import 'delete_recipe.dart';
import 'recipe_editor_page.dart';
import 'share_recipes.dart';

/// A recipe in read mode, published or draft (drafts get a banner with a
/// Publish button). Each opening counts towards the "most opened" order of
/// collections.
class RecipeDetailPage extends ConsumerStatefulWidget {
  const RecipeDetailPage({super.key, required this.recipeId});

  final int recipeId;

  @override
  ConsumerState<RecipeDetailPage> createState() => _RecipeDetailPageState();
}

class _RecipeDetailPageState extends ConsumerState<RecipeDetailPage> {
  int get recipeId => widget.recipeId;

  @override
  void initState() {
    super.initState();
    ref.read(recipeRepositoryProvider).markOpened(recipeId);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final details = ref.watch(recipeDetailsProvider(recipeId));
    final d = details.value;

    return Scaffold(
      // The title is in the body: next to the actions it has no room.
      appBar: AppBar(
        actions: [
          if (d != null) ...[
            IconButton(
              tooltip: d.recipe.isFavorite
                  ? l10n.removeFavorite
                  : l10n.addFavorite,
              isSelected: d.recipe.isFavorite,
              icon: const Icon(Icons.favorite_border),
              selectedIcon: Icon(Icons.favorite,
                  color: Theme.of(context).colorScheme.primary),
              onPressed: () => ref
                  .read(recipeRepositoryProvider)
                  .setFavorite(recipeId, !d.recipe.isFavorite),
            ),
            IconButton(
              tooltip: l10n.edit,
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => RecipeEditorPage(
                      recipeId: recipeId, openDetailOnPublish: false))),
            ),
            Builder(
              // Its own context, so the share sheet anchors to the button.
              builder: (context) => PopupMenuButton<_Action>(
                onSelected: (action) => switch (action) {
                  _Action.share => shareRecipes(context, ref, [recipeId]),
                  _Action.addToCollection =>
                    showCollectionsSheet(context, recipeId),
                  _Action.delete => deleteRecipe(context, ref,
                      id: recipeId, title: d.recipe.title),
                },
                itemBuilder: (_) => [
                  for (final (action, icon, label) in [
                    if (!d.recipe.isDraft) ...[
                      (_Action.share, Icons.share_outlined, l10n.share),
                      (_Action.addToCollection, Icons.playlist_add,
                          l10n.addToCollection),
                    ],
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
            ),
          ],
        ],
      ),
      body: switch (details) {
        AsyncData(value: final d?) => _Body(d),
        AsyncData() => Center(child: Text(l10n.recipeNotFound)),
        AsyncError() => Center(child: Text(l10n.errorGeneric)),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

enum _Action { share, addToCollection, delete }

class _Body extends ConsumerStatefulWidget {
  const _Body(this.d);

  final RecipeDetails d;

  @override
  ConsumerState<_Body> createState() => _BodyState();
}

class _BodyState extends ConsumerState<_Body> {
  /// Servings chosen with the stepper; null shows the recipe as written.
  int? _servings;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final d = widget.d;
    final r = d.recipe;
    final total = d.totalMinutes;
    final base = r.servings;
    final servings = _servings ?? base;
    final factor = base == null ? 1.0 : servings! / base;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        if (d.photos.isNotEmpty) ...[
          _Gallery([for (final p in d.photos) p.path]),
          const SizedBox(height: 16),
        ],
        if (r.isDraft) ...[
          _DraftBanner(r.id),
          const SizedBox(height: 16),
        ],
        Text(r.title.isEmpty ? l10n.untitled : r.title,
            style: theme.textTheme.headlineMedium),
        const SizedBox(height: 12),
        if (r.description != null) ...[
          Text(r.description!, style: theme.textTheme.bodyLarge),
          const SizedBox(height: 16),
        ],
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (r.prepMinutes != null)
              _Fact(Icons.content_cut,
                  '${l10n.prep}: ${l10n.minutes(r.prepMinutes!)}'),
            if (r.cookMinutes != null)
              _Fact(Icons.local_fire_department_outlined,
                  '${l10n.cook}: ${l10n.minutes(r.cookMinutes!)}'),
            if (base != null && d.ingredients.isEmpty)
              _Fact(Icons.people_outline, l10n.servingsCount(base)),
            if (total != null)
              _Fact(Icons.schedule, '${l10n.total}: ${l10n.minutes(total)}'),
            if (d.seasons.isNotEmpty)
              _Fact(Icons.eco_outlined, seasonsLabel(l10n, d.seasons)),
          ],
        ),
        if (d.tags.isNotEmpty || d.collections.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in d.collections)
                _Fact(Icons.folder_outlined, c.name),
              for (final t in d.tags) _Fact(Icons.label_outline, t.name),
            ],
          ),
        ],
        if (d.ingredients.isNotEmpty) ...[
          _Heading(l10n.ingredients),
          if (base != null)
            _ServingsStepper(
              servings: servings!,
              base: base,
              onChanged: (n) => setState(() => _servings = n),
            ),
          for (final i in d.ingredients) _IngredientRow(i, factor),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              icon: const Icon(Icons.add_shopping_cart),
              label: Text(l10n.addToShoppingList),
              onPressed: () => addToShoppingList(context, ref, [
                for (final i in d.ingredients)
                  ShoppingItemInput(
                    i.name,
                    quantity: i.quantity == null
                        ? null
                        : scaleQuantity(
                            i.quantity!, factor, Unit.fromCode(i.unit)),
                    unit: Unit.fromCode(i.unit),
                    sourceRecipeId: r.id,
                  ),
              ]),
            ),
          ),
        ],
        if (d.tools.isNotEmpty) ...[
          _Heading(l10n.tools),
          for (final t in d.tools) _ToolRow(t.name),
        ],
        if (d.steps.isNotEmpty) ...[
          _Heading(l10n.steps),
          for (final (index, step) in d.steps.indexed)
            _StepRow(number: index + 1, body: step.body),
        ],
        if (r.notes != null) ...[
          _Heading(l10n.fieldNotes),
          Text(r.notes!),
        ],
        if (r.source != null) ...[
          _Heading(l10n.source),
          SelectableText(r.source!),
        ],
      ],
    );
  }
}

/// "Draft", what that means, and a way to publish it.
class _DraftBanner extends ConsumerWidget {
  const _DraftBanner(this.recipeId);

  final int recipeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Card.filled(
      margin: EdgeInsets.zero,
      color: theme.colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Row(
          children: [
            Icon(Icons.edit_note, color: theme.colorScheme.onSecondaryContainer),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.draft, style: theme.textTheme.titleSmall),
                  Text(l10n.draftReadHint, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: () => _publish(context, ref),
              child: Text(l10n.publish),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _publish(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final problem = await ref.read(recipeRepositoryProvider).publish(recipeId);
    messenger.showSnackBar(SnackBar(
      content: Text(switch (problem) {
        null => l10n.published,
        PublishProblem.missingTitle => l10n.publishMissingTitle,
        PublishProblem.missingContent => l10n.publishMissingContent,
      }),
    ));
  }
}

class _IngredientRow extends StatelessWidget {
  const _IngredientRow(this.ingredient, this.factor);

  final Ingredient ingredient;
  final double factor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final i = ingredient;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(
              _amount(context, i, factor),
              style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.secondary,
                  fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(
            child: Text.rich(
                style: theme.textTheme.bodyLarge,
                TextSpan(children: [
                  TextSpan(text: i.name),
                  if (i.note != null)
                    TextSpan(
                      text: ', ${i.note}',
                      style:
                          TextStyle(color: theme.colorScheme.onSurfaceVariant),
                    ),
                ])),
          ),
        ],
      ),
    );
  }
}

class _ToolRow extends StatelessWidget {
  const _ToolRow(this.name);

  final String name;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2, right: 12),
            child: Icon(Icons.kitchen_outlined,
                size: 20, color: theme.colorScheme.secondary),
          ),
          Expanded(
            child: Text(name, style: theme.textTheme.bodyLarge),
          ),
        ],
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({required this.number, required this.body});

  final int number;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: theme.colorScheme.secondaryContainer,
            child: Text('$number',
                style: theme.textTheme.titleLarge?.copyWith(
                    fontSize: 16,
                    color: theme.colorScheme.onSecondaryContainer)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(body, style: theme.textTheme.bodyLarge),
            ),
          ),
        ],
      ),
    );
  }
}

String _amount(BuildContext context, Ingredient i, double factor) {
  final unit = Unit.fromCode(i.unit);
  final q = i.quantity;
  return formatAmount(
      context, q == null ? null : scaleQuantity(q, factor, unit), unit);
}

/// "− 4 servings +", plus a way back to the recipe's own servings.
class _ServingsStepper extends StatelessWidget {
  const _ServingsStepper({
    required this.servings,
    required this.base,
    required this.onChanged,
  });

  final int servings;
  final int base;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      // Wraps so "Back to 4" fits on narrow phones.
      child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
        IconButton.outlined(
          tooltip: l10n.servingsLess,
          icon: const Icon(Icons.remove),
          onPressed: servings > 1 ? () => onChanged(servings - 1) : null,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(l10n.servingsCount(servings),
              style: Theme.of(context).textTheme.titleSmall),
        ),
        IconButton.outlined(
          tooltip: l10n.servingsMore,
          icon: const Icon(Icons.add),
          onPressed: () => onChanged(servings + 1),
        ),
        if (servings != base)
          TextButton(
            onPressed: () => onChanged(null),
            child: Text(l10n.servingsReset(base)),
          ),
      ]),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 32, bottom: 10),
        child: Text(text, style: Theme.of(context).textTheme.titleLarge),
      );
}

class _Fact extends StatelessWidget {
  const _Fact(this.icon, this.label);

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Chip(
        avatar: Icon(icon, size: 18),
        label: Text(label),
        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
        side: BorderSide.none,
      );
}

/// Swipeable photos, cover first, with a "2 / 5" counter.
class _Gallery extends StatefulWidget {
  const _Gallery(this.paths);

  final List<String> paths;

  @override
  State<_Gallery> createState() => _GalleryState();
}

class _GalleryState extends State<_Gallery> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: SizedBox(
        height: 260,
        child: Stack(
          children: [
            PageView(
              onPageChanged: (i) => setState(() => _page = i),
              children: [
                for (final path in widget.paths)
                  LayoutBuilder(
                    builder: (context, constraints) => PhotoImage(path,
                        width: constraints.maxWidth, height: 260),
                  ),
              ],
            ),
            if (widget.paths.length > 1)
              PositionedDirectional(
                end: 8,
                bottom: 8,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface.withValues(alpha: 0.8),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    child: Text('${_page + 1} / ${widget.paths.length}',
                        style: theme.textTheme.labelMedium),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
