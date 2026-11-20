import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../l10n/app_localizations.dart';
import '../empty_state.dart';
import '../theme.dart';
import 'add_to_shopping_list.dart';
import 'shopping_list_page.dart';

/// Body of the Shopping tab: the lists, oldest first.
class ShoppingListsPage extends ConsumerWidget {
  const ShoppingListsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final kitchen = KitchenColors.of(context);
    final lists = ref.watch(shoppingListsProvider);
    if (lists.hasError) return Center(child: Text(l10n.errorGeneric));
    final all = lists.value;
    if (all == null) return const Center(child: CircularProgressIndicator());
    if (all.isEmpty) {
      return EmptyState(l10n.shoppingEmpty,
          icon: Icons.shopping_basket_outlined, hint: l10n.shoppingEmptyHint);
    }
    return ListView(
      padding: const EdgeInsets.only(top: 8, bottom: 88), // clear the FAB
      children: [
        for (final s in all)
          ListTile(
            leading: CircleAvatar(
              backgroundColor: kitchen.glazeFor(s.list.id).background,
              foregroundColor: kitchen.glazeFor(s.list.id).foreground,
              child: const Icon(Icons.shopping_basket_outlined),
            ),
            title: Text(s.list.name),
            subtitle: Text(l10n.shoppingToBuy(s.toBuy)),
            onTap: () => openShoppingList(context, s.list.id),
          ),
      ],
    );
  }
}

void openShoppingList(BuildContext context, int listId) =>
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ShoppingListPage(listId: listId)));

/// The Shopping tab's "+": creates a list and opens it.
Future<void> newShoppingList(BuildContext context, WidgetRef ref) async {
  final id = await createShoppingList(context, ref);
  if (id != null && context.mounted) openShoppingList(context, id);
}
