import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/providers.dart';
import '../l10n/app_localizations.dart';
import 'cook/cook_page.dart';
import 'home/home_page.dart';
import 'import_file.dart';
import 'labels/labels_page.dart';
import 'qr.dart';
import 'recipes/import_link.dart';
import 'recipes/recipe_editor_page.dart';
import 'recipes/recipe_list.dart';
import 'settings/settings_page.dart';
import 'shopping/shopping_lists_page.dart';
import 'tutorial_page.dart';

/// Top-level scaffold with bottom navigation. Each tab keeps its state
/// while switching thanks to the [IndexedStack].
///
/// Also receives recipe files opened with or shared to the app, imported
/// through [importFileBytes].
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _index = 0;
  StreamSubscription<Uint8List>? _incoming;

  @override
  void initState() {
    super.initState();
    _incoming = ref.read(incomingFilesProvider).listen(_open);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) showTutorialIfNew(context, ref);
    });
  }

  @override
  void dispose() {
    _incoming?.cancel();
    super.dispose();
  }

  Future<void> _open(Uint8List bytes) async {
    if (!mounted) return;
    await importFileBytes(context, ref, bytes);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final titles = [l10n.navHome, l10n.navRecipes, l10n.navCook, l10n.navShopping];
    return Scaffold(
      appBar: AppBar(
        title: Text(titles[_index]),
        actions: [
          if (_index == 0)
            IconButton(
              tooltip: l10n.manageLabels,
              icon: const Icon(Icons.label_outline),
              onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const LabelsPage())),
            ),
          // The same Import menu on Recipes and Shopping: any file or QR
          // code imports wherever it is opened; links only bring recipes.
          if (_index == 1 || _index == 3) _ImportMenu(withLink: _index == 1),
          const _ThemeButton(),
          IconButton(
            tooltip: l10n.settings,
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SettingsPage())),
          ),
        ],
      ),
      body: IndexedStack(
        index: _index,
        children: [
          const HomePage(),
          const RecipeList(),
          const CookPage(),
          const ShoppingListsPage(),
        ],
      ),
      floatingActionButton: switch (_index) {
        1 => FloatingActionButton(
            tooltip: l10n.newRecipe,
            onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const RecipeEditorPage())),
            child: const Icon(Icons.add),
          ),
        3 => Consumer(
            builder: (context, ref, _) => FloatingActionButton(
              tooltip: l10n.newShoppingList,
              onPressed: () => newShoppingList(context, ref),
              child: const Icon(Icons.add),
            ),
          ),
        _ => null,
      },
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          NavigationDestination(
              icon: const Icon(Icons.home_outlined),
              selectedIcon: const Icon(Icons.home),
              label: l10n.navHome),
          NavigationDestination(
              icon: const Icon(Icons.menu_book_outlined),
              selectedIcon: const Icon(Icons.menu_book),
              label: l10n.navRecipes),
          NavigationDestination(
              icon: const Icon(Icons.kitchen_outlined),
              selectedIcon: const Icon(Icons.kitchen),
              label: l10n.navCookShort),
          NavigationDestination(
              icon: const Icon(Icons.shopping_basket_outlined),
              selectedIcon: const Icon(Icons.shopping_basket),
              label: l10n.navShopping),
        ],
      ),
    );
  }
}

/// Picks light, dark or the device's setting. The icon shows the current
/// choice.
class _ThemeButton extends ConsumerWidget {
  const _ThemeButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final mode = ref.watch(themeModeProvider);
    // One fixed light/dark symbol for the button; the menu says the rest.
    return PopupMenuButton<ThemeMode>(
      tooltip: l10n.theme,
      icon: const Icon(Icons.contrast),
      initialValue: mode,
      onSelected: ref.read(themeModeProvider.notifier).set,
      itemBuilder: (context) => [
        for (final (m, icon, label) in [
          (ThemeMode.system, Icons.smartphone, l10n.themeSystem),
          (ThemeMode.light, Icons.light_mode_outlined, l10n.themeLight),
          (ThemeMode.dark, Icons.dark_mode_outlined, l10n.themeDark),
        ])
          PopupMenuItem(
            value: m,
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(icon),
              title: Text(label),
              trailing: m == mode ? const Icon(Icons.check) : null,
              selected: m == mode,
            ),
          ),
      ],
    );
  }
}

/// Scan a QR code or pick a file (recipes, a backup or a shopping list
/// alike), plus a recipe from a link [withLink].
class _ImportMenu extends ConsumerWidget {
  const _ImportMenu({required this.withLink});

  final bool withLink;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return PopupMenuButton<VoidCallback>(
      tooltip: l10n.importMenu,
      icon: const Icon(Icons.download_outlined),
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        for (final (action, icon, label) in [
          (() => scanQrCode(context, ref), Icons.qr_code_scanner, l10n.scanQr),
          (() => pickAndImportFile(context, ref), Icons.file_open_outlined,
              l10n.importFromFile),
          if (withLink)
            (() => importFromLink(context, ref), Icons.link,
                l10n.importFromLink),
        ])
          PopupMenuItem<VoidCallback>(
            value: action,
            child: ListTile(leading: Icon(icon), title: Text(label)),
          ),
      ],
    );
  }
}
