import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database.dart';
import '../../data/providers.dart';
import '../../data/recipe_repository.dart';
import '../../data/shopping_repository.dart';
import '../../domain/cook_match.dart';
import '../../domain/normalize.dart';
import '../../domain/units.dart';
import '../../l10n/app_localizations.dart';
import '../empty_state.dart';
import '../pickers.dart';
import '../recipes/recipe_detail_page.dart';
import '../recipes/recipe_tile.dart';
import '../shopping/add_to_shopping_list.dart';

/// Body of the Cook tab ("What can I cook?"). First the user ticks the
/// ingredients they have in the alphabetical list of those used in their
/// recipes (grouped by [groupIngredients]; the field only searches it) and
/// sets how many may be missing, then "Show recipes" lists published
/// recipes ranked by how many of their ingredients are covered; "Edit
/// ingredients" (or back) returns to the list.
class CookPage extends ConsumerStatefulWidget {
  const CookPage({super.key});

  @override
  ConsumerState<CookPage> createState() => _CookPageState();
}

class _CookPageState extends ConsumerState<CookPage> {
  static const _missingOptions = [0, 1, 2, 3];

  bool _showingResults = false;
  final _query = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _query.dispose();
    _focus.dispose();
    super.dispose();
  }

  CookSearchNotifier get _notifier => ref.read(cookSearchProvider.notifier);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final index = ref.watch(searchIndexProvider);
    final search = ref.watch(cookSearchProvider);

    if (index.hasError) return Center(child: Text(l10n.errorGeneric));
    final entries = index.value;
    if (entries == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (entries.isEmpty) {
      return EmptyState(l10n.emptyRecipes,
          icon: Icons.kitchen_outlined, hint: l10n.cookNeedsRecipes);
    }

    final results = _showingResults && search.have.isNotEmpty;
    return PopScope(
      canPop: !results,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _showingResults = false);
      },
      child: results ? _resultsView(search) : _pickingView(search),
    );
  }

  /// Picked ingredients as removable chips, in one scrolling row.
  Widget _picked(CookSearch search) {
    final l10n = AppLocalizations.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Row(children: [
        for (final MapEntry(:key, :value) in search.have.entries)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: InputChip(
              label: Text(value),
              backgroundColor:
                  Theme.of(context).colorScheme.secondaryContainer,
              side: BorderSide.none,
              deleteButtonTooltipMessage: l10n.remove,
              onDeleted: () => _notifier.update((s) => s.remove(key)),
            ),
          ),
        ActionChip(
          avatar: const Icon(Icons.clear_all),
          label: Text(l10n.cookClear),
          onPressed: () => _notifier.update((s) => CookSearch(
              skipStaples: s.skipStaples, maxMissing: s.maxMissing)),
        ),
      ]),
    );
  }

  Widget _pickingView(CookSearch search) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final count = ref.watch(cookResultsProvider).value?.length ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: ListenableBuilder(
            listenable: _query,
            builder: (context, _) => TextField(
              controller: _query,
              focusNode: _focus,
              decoration: InputDecoration(
                hintText: l10n.cookHint,
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _query.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: l10n.clearFilters,
                        icon: const Icon(Icons.close),
                        onPressed: _query.clear,
                      ),
              ),
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _focus.unfocus(),
            ),
          ),
        ),
        if (search.have.isNotEmpty) _picked(search),
        _options(search),
        Expanded(
          child: ListenableBuilder(
            listenable: _query,
            builder: (context, _) => _IngredientList(query: _query.text),
          ),
        ),
        Material(
          color: theme.colorScheme.surface,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: search.have.isEmpty
                  ? Text(l10n.cookEmptyHint,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant))
                  : FilledButton.icon(
                      icon: const Icon(Icons.restaurant_menu),
                      label: Text(l10n.cookShowRecipes(count)),
                      onPressed: () {
                        _focus.unfocus();
                        setState(() => _showingResults = true);
                      },
                    ),
            ),
          ),
        ),
      ],
    );
  }

  /// Skip staples and how many ingredients may be missing, on both views,
  /// so the count on "Show recipes" already follows them.
  Widget _options(CookSearch search) {
    final l10n = AppLocalizations.of(context);
    final max = search.maxMissing;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          MenuChip(
            label: switch (max) {
              null => l10n.cookMissingTitle,
              0 => l10n.cookMissingNone,
              _ => l10n.cookMissingUpTo(max),
            },
            active: max != null,
            onPressed: () async {
              final picked = await pickOne<int>(
                  context, l10n.cookMissingTitle, [
                for (final n in _missingOptions)
                  (
                    n,
                    n == 0 ? l10n.cookMissingNone : l10n.cookMissingUpTo(n)
                  ),
              ], max);
              if (picked != null) {
                _notifier.update((s) => s.withMaxMissing(picked.$1));
              }
            },
          ),
          FilterChip(
            label: Text(l10n.cookSkipStaples),
            selected: search.skipStaples,
            onSelected: (on) => _notifier.update((s) => s.withSkipStaples(on)),
          ),
        ],
      ),
    );
  }

  Widget _resultsView(CookSearch search) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              icon: const Icon(Icons.arrow_back),
              label: Text(l10n.cookEditIngredients),
              onPressed: () => setState(() => _showingResults = false),
            ),
          ),
        ),
        _picked(search),
        _options(search),
        const Expanded(child: _Results()),
      ],
    );
  }
}

/// Every ingredient used in published recipes, grouped
/// ([IngredientGroup]: the variants are written under the name), A to Z
/// under letter headers, each with a checkbox. Built lazily
/// ([ListView.builder]), so only the visible rows exist however many
/// ingredients there are. [query] narrows it to groups whose name or a
/// variant contains it.
class _IngredientList extends ConsumerWidget {
  const _IngredientList({required this.query});

  final String query;

  /// The heading an ingredient goes under: its first letter, or "#".
  static String _letter(String name) {
    final first = sortKey(name).characters.firstOrNull ?? '';
    return RegExp('[a-z]').hasMatch(first) ? first.toUpperCase() : '#';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final have = ref.watch(cookSearchProvider.select((s) => s.have));
    final all = ref.watch(knownIngredientsProvider);

    final typed = query.trim();
    final key = normalizeIngredientName(typed);
    final folded = sortKey(typed);
    bool hit(String name) =>
        normalizeIngredientName(name).contains(key) ||
        sortKey(name).contains(folded);
    final shown = typed.isEmpty
        ? all
        : [
            for (final g in all)
              if (g.key.contains(key) || hit(g.name) || g.variants.any(hit)) g,
          ];

    // Headers and ingredients in one flat list, for the builder.
    final rows = <Object>[];
    String? letter;
    for (final g in shown) {
      final l = _letter(g.name);
      if (l != letter) rows.add(letter = l);
      rows.add(g);
    }

    if (rows.isEmpty) {
      return Center(child: Text(l10n.cookNoIngredients));
    }
    return ListView.builder(
      padding: const EdgeInsets.only(top: 8, bottom: 8),
      itemCount: rows.length,
      itemBuilder: (context, index) {
        final row = rows[index];
        if (row is String) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
            child: Text(row,
                style: theme.textTheme.titleSmall
                    ?.copyWith(color: theme.colorScheme.secondary)),
          );
        }
        final group = row as IngredientGroup;
        final picked = have.containsKey(group.key);
        return CheckboxListTile(
          key: ValueKey(group.key),
          value: picked,
          title: Text(group.name),
          subtitle: group.variants.isEmpty
              ? null
              : Text(group.variants.join(', '),
                  maxLines: 2, overflow: TextOverflow.ellipsis),
          controlAffinity: ListTileControlAffinity.leading,
          onChanged: (_) => ref.read(cookSearchProvider.notifier).update(
              (s) => picked ? s.remove(group.key) : s.add(group.key, group.name)),
        );
      },
    );
  }
}

class _Results extends ConsumerWidget {
  const _Results();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final results = ref.watch(cookResultsProvider).value ?? const [];
    if (results.isEmpty) {
      final limited = ref.watch(cookSearchProvider).maxMissing != null;
      return EmptyState(
        l10n.cookNoResults,
        icon: Icons.search_off,
        action: limited
            ? TextButton(
                onPressed: () => ref
                    .read(cookSearchProvider.notifier)
                    .update((s) => s.withMaxMissing(null)),
                child: Text(l10n.cookShowMissing),
              )
            : null,
      );
    }
    return ListView(
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        for (final match in results)
          RecipeTile(
            match.recipe.summary,
            subtitle: _MatchSummary(match),
            trailing: match.missing.isEmpty
                ? null
                : IconButton(
                    tooltip: l10n.addMissingToShoppingList,
                    icon: const Icon(Icons.add_shopping_cart),
                    onPressed: () => addToShoppingList(context, ref, [
                      for (final key in match.missing)
                        if (_ingredient(match.recipe, key) case final i)
                          ShoppingItemInput(
                            i.name,
                            quantity: i.quantity,
                            unit: Unit.fromCode(i.unit),
                            sourceRecipeId: i.recipeId,
                          ),
                    ]),
                  ),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => RecipeDetailPage(
                    recipeId: match.recipe.summary.recipe.id))),
          ),
      ],
    );
  }
}

/// The recipe's first ingredient with this normalized name.
Ingredient _ingredient(RecipeSearchEntry entry, String key) =>
    entry.ingredients.firstWhere((i) => i.normalizedName == key);

/// "3 of 4 ingredients" and what is missing.
class _MatchSummary extends StatelessWidget {
  const _MatchSummary(this.match);

  final CookMatch<RecipeSearchEntry> match;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final names = [
      for (final key in match.missing) _ingredient(match.recipe, key).name,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(l10n.cookCoverage(match.have, match.needed)),
        if (names.isEmpty)
          Text(l10n.cookComplete,
              style: TextStyle(
                  color: scheme.primary, fontWeight: FontWeight.w600))
        else
          Text(l10n.cookMissingList(names.join(', ')),
              maxLines: 2, overflow: TextOverflow.ellipsis),
      ],
    );
  }
}
