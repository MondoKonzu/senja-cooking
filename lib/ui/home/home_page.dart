import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/label_repository.dart';
import '../../data/providers.dart';
import '../../data/recipe_repository.dart';
import '../../domain/season.dart';
import '../../l10n/app_localizations.dart';
import '../collections/collection_actions.dart';
import '../collections/collection_page.dart';
import '../collections/collections_page.dart';
import '../empty_state.dart';
import '../format.dart';
import '../photo_image.dart';
import '../pickers.dart';
import '../recipes/recipe_detail_page.dart';
import '../recipes/recipe_selection.dart';
import '../recipes/recipe_tile.dart';
import '../section_header.dart';
import '../theme.dart';

/// Body of the Home tab: search and filters on top. Without any, the
/// collections come first, then published recipes marked for the current
/// season (hemisphere from settings), then the ones good all year, then all
/// the other published recipes. With
/// some, the matching published recipes (drafts are never searched). A
/// long press selects recipes to add to a collection or share.
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final filter = ref.watch(recipeFilterProvider);
    final index = ref.watch(searchIndexProvider);
    final results = ref.watch(filteredRecipesProvider);
    final seasonal = ref.watch(seasonalRecipesProvider);
    final recent = ref.watch(recentlyOpenedProvider).value;

    if (index.hasError || results.hasError || seasonal.hasError) {
      return Center(child: Text(l10n.errorGeneric));
    }
    final (all, r, s) = (index.value, results.value, seasonal.value);
    if (all == null || r == null || s == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final season = seasonLabel(l10n, s.season);
    if (all.isEmpty && !filter.isActive) {
      return EmptyState(
        l10n.seasonalEmpty(season.toLowerCase()),
        icon: _icon(s.season),
        hint: l10n.seasonalEmptyHint,
      );
    }

    return RecipeSelection(
      selectable: {for (final e in all) e.summary.recipe.id},
      header: const Column(children: [_SearchField(), _FilterBar()]),
      builder: (context, selected, toggle) {
        void open(RecipeSummary summary) {
          // Opening a result is what makes a search worth remembering.
          if (filter.query.trim().isNotEmpty) {
            ref.read(recentSearchesProvider.notifier).add(filter.query);
          }
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => RecipeDetailPage(recipeId: summary.recipe.id),
            ),
          );
        }

        Widget tile(RecipeSummary summary) => RecipeTile(
              summary,
              selected: selected.contains(summary.recipe.id),
              onTap: selected.isNotEmpty
                  ? () => toggle(summary.recipe.id)
                  : () => open(summary),
              onLongPress: () => toggle(summary.recipe.id),
            );

        if (filter.isActive) {
          if (r.isEmpty) {
            return _NoResults(
              onClear: () => ref.read(recipeFilterProvider.notifier).clear(),
            );
          }
          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [for (final summary in r) tile(summary)],
          );
        }

        final muted = theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        );
        return ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            const _CollectionStrip(),
            if (recent case final recent? when recent.isNotEmpty)
              _RecentlyOpened(
                recent,
                selected: selected,
                onTap: (s) => selected.isNotEmpty
                    ? toggle(s.recipe.id)
                    : open(s),
                onLongPress: (s) => toggle(s.recipe.id),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: theme.colorScheme.primaryContainer,
                    child: Icon(
                      _icon(s.season),
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      l10n.seasonalTitle(season),
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                ],
              ),
            ),
            if (s.inSeason.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.seasonalEmpty(season.toLowerCase()),
                      style: muted,
                    ),
                    if (s.allYear.isEmpty) ...[
                      const SizedBox(height: 4),
                      Text(l10n.seasonalEmptyHint, style: muted),
                    ],
                  ],
                ),
              ),
            for (final summary in s.inSeason) tile(summary),
            if (s.allYear.isNotEmpty) ...[
              SectionHeader(l10n.seasonalAllYear),
              for (final summary in s.allYear) tile(summary),
            ],
            if (s.others.isNotEmpty) ...[
              SectionHeader(l10n.seasonalOthers),
              for (final summary in s.others) tile(summary),
            ],
          ],
        );
      },
    );
  }

  static IconData _icon(Season season) => switch (season) {
        Season.spring => Icons.local_florist_outlined,
        Season.summer => Icons.wb_sunny_outlined,
        Season.autumn => Icons.eco_outlined,
        Season.winter => Icons.ac_unit,
      };
}

/// Horizontally scrolling collection tiles, in the user's order, plus one
/// to create a new one. Each shows its own color. A long press selects
/// collections to rename, recolor, share or delete; "See all" opens
/// [CollectionsPage], where they're reordered.
class _CollectionStrip extends ConsumerStatefulWidget {
  const _CollectionStrip();

  @override
  ConsumerState<_CollectionStrip> createState() => _CollectionStripState();
}

class _CollectionStripState extends ConsumerState<_CollectionStrip> {
  static const _size = 132.0;

  final _selected = <int>{};

  void _toggle(int id) => setState(() {
        if (!_selected.remove(id)) _selected.add(id);
      });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final kitchen = KitchenColors.of(context);
    final collections =
        ref.watch(labelsProvider(LabelKind.collection)).value ?? const [];
    _selected.retainAll({for (final c in collections) c.id});
    final selecting = _selected.isNotEmpty;

    Widget tile({
      required IconData icon,
      required String title,
      String? subtitle,
      required Glaze glaze,
      BorderSide border = BorderSide.none,
      required VoidCallback onTap,
      VoidCallback? onLongPress,
    }) =>
        Padding(
          padding: const EdgeInsetsDirectional.only(end: 10),
          child: Material(
            color: glaze.background,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: border,
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              onLongPress: onLongPress,
              child: SizedBox.square(
                dimension: _size,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(icon, color: glaze.foreground),
                      const Spacer(),
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontSize: 17,
                          height: 1.2,
                          color: glaze.foreground,
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: glaze.foreground.withValues(alpha: 0.75),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        );

    final header = selecting
        ? Padding(
            padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: CollectionSelectionBar(
                selected: [
                  for (final c in collections)
                    if (_selected.contains(c.id)) collectionRef(c),
                ],
                onDone: () => setState(_selected.clear),
              ),
            ),
          )
        : Row(
            children: [
              Expanded(child: SectionHeader(l10n.collections)),
              if (collections.isNotEmpty)
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(0, 16, 8, 0),
                  child: TextButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => const CollectionsPage()),
                    ),
                    child: Text(l10n.seeAllCollections),
                  ),
                ),
            ],
          );

    return PopScope(
      canPop: !selecting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(_selected.clear);
      },
      child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        SizedBox(
          height: _size,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              for (final c in collections)
                tile(
                  icon: _selected.contains(c.id)
                      ? Icons.check_circle
                      : Icons.folder_outlined,
                  title: c.name,
                  subtitle: l10n.recipeCount(c.recipeCount),
                  glaze: kitchen.collectionGlaze(c.id, c.color),
                  border: _selected.contains(c.id)
                      ? BorderSide(
                          color: theme.colorScheme.onSurface, width: 3)
                      : BorderSide.none,
                  onTap: selecting
                      ? () => _toggle(c.id)
                      : () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  CollectionPage(collectionId: c.id),
                            ),
                          ),
                  onLongPress: () => _toggle(c.id),
                ),
              tile(
                icon: Icons.add,
                title: l10n.newCollection,
                glaze: Glaze(Colors.transparent, theme.colorScheme.secondary),
                border: BorderSide(color: theme.colorScheme.outlineVariant),
                onTap: () => createCollection(context, ref),
              ),
            ],
          ),
        ),
      ],
      ),
    );
  }
}

class _SearchField extends ConsumerStatefulWidget {
  const _SearchField();

  @override
  ConsumerState<_SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends ConsumerState<_SearchField> {
  late final _controller = TextEditingController(
    text: ref.read(recipeFilterProvider).query,
  );
  final _focus = FocusNode();

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _remember(String query) =>
      ref.read(recentSearchesProvider.notifier).add(query);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Keep the field in sync when filters are cleared from elsewhere.
    ref.listen(recipeFilterProvider.select((f) => f.query), (_, query) {
      if (_controller.text != query) _controller.text = query;
    });
    final recent = ref.watch(recentSearchesProvider);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: ListenableBuilder(
        listenable: Listenable.merge([_controller, _focus]),
        builder: (context, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
        SearchBar(
          controller: _controller,
          focusNode: _focus,
          hintText: l10n.searchHint,
          leading: const Icon(Icons.search),
          elevation: const WidgetStatePropertyAll(0),
          trailing: [
            if (_controller.text.isNotEmpty)
              IconButton(
                tooltip: l10n.clearFilters,
                icon: const Icon(Icons.close),
                onPressed: () {
                  _controller.clear();
                  _setQuery('');
                },
              ),
          ],
          onChanged: _setQuery,
          onSubmitted: _remember,
        ),
        // While the empty field has focus. Part of the field's tap region,
        // so tapping a row doesn't count as tapping outside.
        if (_focus.hasFocus && _controller.text.isEmpty && recent.isNotEmpty)
          TextFieldTapRegion(
            child: _RecentSearches(
              recent,
              onPick: (query) {
                _controller.text = query;
                _setQuery(query);
                _remember(query);
                _focus.unfocus();
              },
            ),
          ),
          ],
        ),
      ),
    );
  }

  void _setQuery(String query) => ref
      .read(recipeFilterProvider.notifier)
      .update((f) => f.copyWith(query: query));
}

/// Horizontally scrolling filter chips. Chips with options open a bottom
/// sheet; tag and collection chips only appear once some exist.
class _FilterBar extends ConsumerWidget {
  const _FilterBar();

  static const _timeOptions = [15, 30, 60];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final filter = ref.watch(recipeFilterProvider);
    final notifier = ref.read(recipeFilterProvider.notifier);
    final tags = ref.watch(labelsProvider(LabelKind.tag)).value ?? const [];
    final collections =
        ref.watch(labelsProvider(LabelKind.collection)).value ?? const [];

    final selectedCollection = collections
        .where((c) => c.id == filter.collectionId)
        .map((c) => c.name)
        .firstOrNull;
    final selectedTags = [
      for (final t in tags)
        if (filter.tagIds.contains(t.id)) t.name,
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          for (final chip in <Widget>[
            // First, so it stays visible however many filters are set.
            if (filter.isActive)
              ActionChip(
                avatar: const Icon(Icons.clear_all),
                label: Text(l10n.clearFilters),
                onPressed: notifier.clear,
              ),
            FilterChip(
              avatar: const Icon(Icons.favorite_border),
              label: Text(l10n.favorites),
              selected: filter.favoritesOnly,
              showCheckmark: false,
              onSelected: (on) =>
                  notifier.update((f) => f.copyWith(favoritesOnly: on)),
            ),
            MenuChip(
              label: filter.season == null
                  ? l10n.seasons
                  : seasonLabel(l10n, filter.season!),
              active: filter.season != null,
              onPressed: () async {
                final picked = await pickOne<Season>(
                    context,
                    l10n.seasons,
                    [
                      for (final s in Season.values) (s, seasonLabel(l10n, s)),
                    ],
                    filter.season);
                if (picked != null) {
                  notifier.update((f) => f.copyWith(season: picked.$1));
                }
              },
            ),
            MenuChip(
              label: filter.maxMinutes == null
                  ? l10n.filterTime
                  : l10n.upToMinutes(filter.maxMinutes!),
              active: filter.maxMinutes != null,
              onPressed: () async {
                final picked = await pickOne<int>(
                    context,
                    l10n.filterTime,
                    [
                      for (final m in _timeOptions) (m, l10n.upToMinutes(m)),
                    ],
                    filter.maxMinutes);
                if (picked != null) {
                  notifier.update((f) => f.copyWith(maxMinutes: picked.$1));
                }
              },
            ),
            if (collections.isNotEmpty)
              MenuChip(
                label: selectedCollection ?? l10n.filterCollection,
                active: selectedCollection != null,
                onPressed: () async {
                  final picked = await pickOne<int>(
                    context,
                    l10n.filterCollection,
                    [for (final c in collections) (c.id, c.name)],
                    filter.collectionId,
                  );
                  if (picked != null) {
                    notifier.update((f) => f.copyWith(collectionId: picked.$1));
                  }
                },
              ),
            if (tags.isNotEmpty)
              MenuChip(
                label:
                    selectedTags.isEmpty ? l10n.tags : selectedTags.join(', '),
                active: selectedTags.isNotEmpty,
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  builder: (_) => const _TagSheet(),
                ),
              ),
          ])
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: chip,
            ),
        ],
      ),
    );
  }
}

/// Multi-select tag filter; applies changes immediately.
class _TagSheet extends ConsumerWidget {
  const _TagSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final filter = ref.watch(recipeFilterProvider);
    final tags = ref.watch(labelsProvider(LabelKind.tag)).value ?? const [];
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.tags, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final t in tags)
                  FilterChip(
                    label: Text(t.name),
                    selected: filter.tagIds.contains(t.id),
                    onSelected: (on) =>
                        ref.read(recipeFilterProvider.notifier).update(
                              (f) => f.copyWith(
                                tagIds: on
                                    ? {...f.tagIds, t.id}
                                    : f.tagIds.difference({t.id}),
                              ),
                            ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The last searches, under the search bar: tap one to search it again.
class _RecentSearches extends ConsumerWidget {
  const _RecentSearches(this.queries, {required this.onPick});

  final List<String> queries;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final notifier = ref.read(recentSearchesProvider.notifier);
    return Card(
      margin: const EdgeInsets.only(top: 8),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 4, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(l10n.recentSearches,
                      style: theme.textTheme.titleSmall),
                ),
                TextButton(
                  onPressed: notifier.clear,
                  child: Text(l10n.clearHistory),
                ),
              ],
            ),
          ),
          for (final query in queries)
            ListTile(
              dense: true,
              leading: const Icon(Icons.history),
              title: Text(query),
              trailing: IconButton(
                tooltip: l10n.removeFromHistory,
                icon: const Icon(Icons.close),
                onPressed: () => notifier.remove(query),
              ),
              onTap: () => onPick(query),
            ),
        ],
      ),
    );
  }
}

/// Recipes opened lately, newest first, as a strip of small cards.
class _RecentlyOpened extends ConsumerWidget {
  const _RecentlyOpened(
    this.recipes, {
    required this.selected,
    required this.onTap,
    required this.onLongPress,
  });

  final List<RecipeSummary> recipes;
  final Set<int> selected;
  final ValueChanged<RecipeSummary> onTap;
  final ValueChanged<RecipeSummary> onLongPress;

  static const _width = 132.0;
  static const _imageHeight = 96.0;

  static Widget _placeholder(Glaze glaze) => ColoredBox(
        color: glaze.background,
        child: Icon(Icons.restaurant, color: glaze.foreground),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final kitchen = KitchenColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: SectionHeader(l10n.recentlyOpened)),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(0, 16, 8, 0),
              child: TextButton(
                onPressed: () => ref
                    .read(recipeRepositoryProvider)
                    .clearRecentlyOpened(),
                child: Text(l10n.clearHistory),
              ),
            ),
          ],
        ),
        SizedBox(
          height: _imageHeight + 56,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              for (final s in recipes)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 10),
                  child: SizedBox(
                    width: _width,
                    child: Material(
                      color: theme.colorScheme.surfaceContainerLow,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: selected.contains(s.recipe.id)
                            ? BorderSide(
                                color: theme.colorScheme.onSurface, width: 3)
                            : BorderSide.none,
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => onTap(s),
                        onLongPress: () => onLongPress(s),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SizedBox(
                              height: _imageHeight,
                              child: s.coverPath != null
                                  ? PhotoImage(s.coverPath!,
                                      width: _width, height: _imageHeight)
                                  : _placeholder(kitchen.glazeFor(s.recipe.id)),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
                              child: Text(
                                s.recipe.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _NoResults extends StatelessWidget {
  const _NoResults({required this.onClear});

  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return EmptyState(
      l10n.noResults,
      icon: Icons.search_off,
      action: TextButton(onPressed: onClear, child: Text(l10n.clearFilters)),
    );
  }
}
