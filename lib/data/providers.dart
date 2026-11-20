import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show Uint8List;
import 'package:flutter/material.dart' show Locale, Rect, ThemeMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:share_plus/share_plus.dart';

import '../domain/cook_match.dart';
import '../domain/normalize.dart';
import '../domain/recipe_filter.dart';
import '../domain/season.dart';
import 'collection_repository.dart';
import 'database.dart';
import 'incoming_files.dart';
import 'label_repository.dart';
import 'library_backup.dart';
import 'link_import.dart';
import 'photo_storage.dart';
import 'recipe_file.dart';
import 'recipe_import.dart';
import 'recipe_repository.dart';
import 'settings_storage.dart';
import 'shopping_repository.dart';

/// Single database instance for the app. Tests override this with an
/// in-memory database.
final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

/// Opened asynchronously in `main` and provided through an override.
final photoStorageProvider = Provider<PhotoStorage>(
  (ref) => throw UnimplementedError('Override with PhotoStorage.open()'),
);

/// `main` overrides this with [SettingsStorage.open]; by default (tests)
/// settings are only kept in memory.
final settingsStorageProvider = Provider<SettingsStorage>(
  (ref) => SettingsStorage(),
);

/// Light, dark or following the device. Saved across restarts.
final themeModeProvider =
    NotifierProvider<EnumSetting<ThemeMode>, ThemeMode>(
      () => EnumSetting('themeMode', ThemeMode.values, ThemeMode.system),
    );

/// Decides which season "now" is for seasonal suggestions.
final hemisphereProvider =
    NotifierProvider<EnumSetting<Hemisphere>, Hemisphere>(
      () => EnumSetting('hemisphere', Hemisphere.values, Hemisphere.north),
    );

/// The app's language: the device's, or one of the supported ones.
enum AppLanguage {
  system(null),
  english(Locale('en')),
  italian(Locale('it'));

  const AppLanguage(this.locale);

  /// Null follows the device.
  final Locale? locale;
}

final languageProvider =
    NotifierProvider<EnumSetting<AppLanguage>, AppLanguage>(
      () => EnumSetting('language', AppLanguage.values, AppLanguage.system),
    );

/// A preference stored by enum name in [settingsStorageProvider]. Rebuilt
/// from storage when invalidated, e.g. after restoring a backup.
class EnumSetting<T extends Enum> extends Notifier<T> {
  EnumSetting(this._key, this._values, this._default);

  final String _key;
  final List<T> _values;
  final T _default;

  @override
  T build() {
    final saved = ref.read(settingsStorageProvider).getString(_key);
    return _values.asNameMap()[saved] ?? _default;
  }

  void set(T value) {
    state = value;
    ref.read(settingsStorageProvider).setString(_key, value.name);
  }
}

/// Queries searched on Home, newest first, kept across restarts (and in
/// library backups, with the other settings).
final recentSearchesProvider =
    NotifierProvider<RecentSearches, List<String>>(RecentSearches.new);

class RecentSearches extends Notifier<List<String>> {
  static const _key = 'recentSearches';
  static const max = 10;

  @override
  List<String> build() =>
      ref.read(settingsStorageProvider).getStringList(_key) ?? const [];

  /// Moves [query] first (matching ignoring case); blank ones are ignored.
  /// Each change completes once it's written.
  Future<void> add(String query) async {
    query = query.trim();
    if (query.isEmpty) return;
    final lower = query.toLowerCase();
    await _save([
      query,
      ...state.where((q) => q.toLowerCase() != lower),
    ].take(max).toList());
  }

  Future<void> remove(String query) => _save([
        for (final q in state)
          if (q != query) q,
      ]);

  Future<void> clear() => _save(const []);

  Future<void> _save(List<String> queries) {
    state = queries;
    return ref.read(settingsStorageProvider).setStringList(_key, queries);
  }
}

final recipeRepositoryProvider = Provider<RecipeRepository>(
  (ref) => RecipeRepository(
    ref.watch(databaseProvider),
    ref.watch(photoStorageProvider),
  ),
);

/// Published recipes with their search fields, by title.
final searchIndexProvider =
    StreamProvider.autoDispose<List<RecipeSearchEntry>>(
      (ref) => ref.watch(recipeRepositoryProvider).watchSearchIndex(),
    );

/// The Recipes tab's current search and filters. Kept while the app runs.
final recipeFilterProvider =
    NotifierProvider<RecipeFilterNotifier, RecipeFilter>(
      RecipeFilterNotifier.new,
    );

class RecipeFilterNotifier extends Notifier<RecipeFilter> {
  @override
  RecipeFilter build() => const RecipeFilter();

  void update(RecipeFilter Function(RecipeFilter) change) =>
      state = change(state);

  void clear() => state = const RecipeFilter();
}

/// Published recipes matching [recipeFilterProvider].
final filteredRecipesProvider =
    Provider.autoDispose<AsyncValue<List<RecipeSummary>>>((ref) {
      final filter = ref.watch(recipeFilterProvider);
      return ref
          .watch(searchIndexProvider)
          .whenData(
            (entries) => [
              for (final e in entries)
                if (filter.matches(e.fields)) e.summary,
            ],
          );
    });

/// The Cook tab's picked ingredients and options. Kept while the app runs.
final cookSearchProvider = NotifierProvider<CookSearchNotifier, CookSearch>(
  CookSearchNotifier.new,
);

class CookSearchNotifier extends Notifier<CookSearch> {
  @override
  CookSearch build() => const CookSearch();

  void update(CookSearch Function(CookSearch) change) =>
      state = change(state);
}

/// Published recipes ranked by how well [cookSearchProvider] covers them.
final cookResultsProvider =
    Provider.autoDispose<AsyncValue<List<CookMatch<RecipeSearchEntry>>>>((
      ref,
    ) {
      final search = ref.watch(cookSearchProvider);
      return ref
          .watch(searchIndexProvider)
          .whenData(
            (entries) => matchRecipes(
              [
                for (final e in entries)
                  (e, [for (final i in e.ingredients) i.normalizedName]),
              ],
              search.have.keys.toSet(),
              skipStaples: search.skipStaples,
              maxMissing: search.maxMissing,
            ),
          );
    });

/// Ingredients used in published recipes, one per normalized name (shown
/// as first written), alphabetical ignoring case and accents. The Cook
/// tab's full list.
final knownIngredientsProvider =
    Provider.autoDispose<List<(String key, String name)>>((ref) {
      final entries = ref.watch(searchIndexProvider).value ?? const [];
      final names = <String, String>{};
      for (final e in entries) {
        for (final i in e.ingredients) {
          names.putIfAbsent(i.normalizedName, () => i.name);
        }
      }
      final sorted = [
        for (final MapEntry(:key, :value) in names.entries)
          (key, value, sortKey(value)),
      ]..sort((a, b) => a.$3.compareTo(b.$3));
      return [for (final (key, name, _) in sorted) (key, name)];
    });

/// Published recipes for the current season, for the Home tab.
class SeasonalRecipes {
  const SeasonalRecipes(this.season, this.inSeason, this.allYear, this.others);

  final Season season;

  /// Marked for [season] but not for the whole year, by title.
  final List<RecipeSummary> inSeason;

  /// Marked for all four seasons, by title.
  final List<RecipeSummary> allYear;

  /// Everything else: other seasons or no season at all, by title.
  final List<RecipeSummary> others;
}

final seasonalRecipesProvider =
    Provider.autoDispose<AsyncValue<SeasonalRecipes>>((ref) {
      final season = seasonFor(
        DateTime.now(),
        hemisphere: ref.watch(hemisphereProvider),
      );
      return ref.watch(searchIndexProvider).whenData((entries) {
        final inSeason = <RecipeSummary>[];
        final allYear = <RecipeSummary>[];
        final others = <RecipeSummary>[];
        for (final e in entries) {
          final mask = e.summary.recipe.seasons;
          if (mask == Season.allYearMask) {
            allYear.add(e.summary);
          } else if (mask & season.bit != 0) {
            inSeason.add(e.summary);
          } else {
            others.add(e.summary);
          }
        }
        return SeasonalRecipes(season, inSeason, allYear, others);
      });
    });

const _recentlyOpenedLimit = 10;

/// Published recipes opened lately (`Recipes.lastOpenedAt`), newest
/// first, for Home.
final recentlyOpenedProvider =
    Provider.autoDispose<AsyncValue<List<RecipeSummary>>>((ref) {
      return ref.watch(searchIndexProvider).whenData((entries) {
        final opened = [
          for (final e in entries)
            if (e.summary.recipe.lastOpenedAt != null) e.summary,
        ]..sort((a, b) =>
            b.recipe.lastOpenedAt!.compareTo(a.recipe.lastOpenedAt!));
        return opened.take(_recentlyOpenedLimit).toList();
      });
    });

final draftsProvider = StreamProvider.autoDispose<List<RecipeSummary>>(
  (ref) => ref.watch(recipeRepositoryProvider).watchRecipes(drafts: true),
);

final recipeDetailsProvider = StreamProvider.autoDispose
    .family<RecipeDetails?, int>(
      (ref, id) => ref.watch(recipeRepositoryProvider).watchRecipe(id),
    );

final labelRepositoryProvider = Provider<LabelRepository>(
  (ref) => LabelRepository(ref.watch(databaseProvider)),
);

final labelsProvider = StreamProvider.autoDispose
    .family<List<Label>, LabelKind>(
      (ref, kind) => ref.watch(labelRepositoryProvider).watch(kind),
    );

final collectionRepositoryProvider = Provider<CollectionRepository>(
  (ref) => CollectionRepository(ref.watch(databaseProvider)),
);

/// A collection and its sorted recipes; null once deleted.
final collectionContentsProvider = StreamProvider.autoDispose
    .family<CollectionContents?, int>(
      (ref, id) => ref.watch(collectionRepositoryProvider).watch(id),
    );

final shoppingRepositoryProvider = Provider<ShoppingRepository>(
  (ref) => ShoppingRepository(ref.watch(databaseProvider)),
);

final shoppingListsProvider =
    StreamProvider.autoDispose<List<ShoppingListSummary>>(
      (ref) => ref.watch(shoppingRepositoryProvider).watchLists(),
    );

final shoppingItemsProvider = StreamProvider.autoDispose
    .family<List<ShoppingItem>, int>(
      (ref, listId) => ref.watch(shoppingRepositoryProvider).watchItems(listId),
    );

/// The list items were last added to, offered first next time.
final lastShoppingListProvider = NotifierProvider<LastShoppingList, int?>(
  LastShoppingList.new,
);

class LastShoppingList extends Notifier<int?> {
  @override
  int? build() => null;

  void set(int id) => state = id;
}

/// The installed version, e.g. "0.1.0 (1)" (`version:` in pubspec.yaml), shown
/// in Settings. Fails without a platform, so it's hidden in widget tests.
final appVersionProvider = FutureProvider<String>((ref) async {
  final info = await PackageInfo.fromPlatform();
  return '${info.version} (${info.buildNumber})';
});

/// Shares plain text through the system share sheet. [origin] anchors the
/// sheet on iPad. Tests override this, since there is no platform.
typedef ShareText =
    Future<void> Function(String text, {String? subject, Rect? origin});

final shareTextProvider = Provider<ShareText>(
  (ref) =>
      (text, {subject, origin}) => SharePlus.instance.share(
        ShareParams(text: text, subject: subject, sharePositionOrigin: origin),
      ),
);

/// Shares one file through the system share sheet. Tests override this.
typedef ShareFile =
    Future<void> Function(
      Uint8List bytes, {
      required String fileName,
      required String mimeType,
      String? subject,
      Rect? origin,
    });

final shareFileProvider = Provider<ShareFile>(
  (ref) =>
      (bytes, {required fileName, required mimeType, subject, origin}) =>
          SharePlus.instance.share(
            ShareParams(
              files: [XFile.fromData(bytes, mimeType: mimeType)],
              fileNameOverrides: [fileName],
              subject: subject,
              sharePositionOrigin: origin,
            ),
          ),
);

/// Lets the user pick a file and returns its contents, or null when
/// cancelled. Tests override this.
typedef PickFile = Future<Uint8List?> Function();

final pickFileProvider = Provider<PickFile>(
  (ref) => () async {
    final file = await FilePicker.pickFile();
    return file?.xFile.readAsBytes();
  },
);

final recipeFilesProvider = Provider<RecipeFiles>(
  (ref) => RecipeFiles(
    ref.watch(recipeRepositoryProvider),
    ref.watch(collectionRepositoryProvider),
    ref.watch(photoStorageProvider),
  ),
);

final libraryBackupProvider = Provider<LibraryBackup>(
  (ref) => LibraryBackup(
    ref.watch(databaseProvider),
    ref.watch(photoStorageProvider),
    ref.watch(settingsStorageProvider),
  ),
);

final recipeImporterProvider = Provider<RecipeImporter>(
  (ref) => RecipeImporter(
    ref.watch(databaseProvider),
    ref.watch(photoStorageProvider),
    ref.watch(settingsStorageProvider),
  ),
);

/// Import from link, the only network use. Tests override the client.
final httpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

final linkImporterProvider = Provider<LinkImporter>(
  (ref) => LinkImporter(
    ref.watch(httpClientProvider),
    ref.watch(photoStorageProvider),
  ),
);

/// Files opened with or shared to the app (Android). Tests override this.
final incomingFilesProvider = Provider<Stream<Uint8List>>(
  (ref) => incomingFiles(),
);
