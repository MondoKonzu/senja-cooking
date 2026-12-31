import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database.dart';
import '../../data/providers.dart';
import '../../data/shopping_repository.dart';
import '../../domain/qr_frames.dart';
import '../../domain/shopping.dart';
import '../../domain/shopping_markdown.dart';
import '../../domain/units.dart';
import '../../l10n/app_localizations.dart';
import '../empty_state.dart';
import '../format.dart';
import '../name_dialog.dart';
import '../qr.dart';
import '../recipes/share_recipes.dart';

enum _ListAction { rename, clearChecked, delete }

enum _ShareAs { text, markdown, qr }

/// One shopping list: type to add ("500 g flour"), tap to check off, swipe
/// to delete. Checked items move to the bottom until cleared.
class ShoppingListPage extends ConsumerStatefulWidget {
  const ShoppingListPage({super.key, required this.listId});

  final int listId;

  @override
  ConsumerState<ShoppingListPage> createState() => _ShoppingListPageState();
}

class _ShoppingListPageState extends ConsumerState<ShoppingListPage> {
  int get listId => widget.listId;

  ShoppingRepository get _repo => ref.read(shoppingRepositoryProvider);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final list = ref
        .watch(shoppingListsProvider)
        .value
        ?.where((s) => s.list.id == listId)
        .firstOrNull
        ?.list;
    final items = ref.watch(shoppingItemsProvider(listId)).value;
    final all = items ?? const <ShoppingItem>[];
    final toBuy = [for (final i in all) if (!i.isChecked) i];
    final checked = [for (final i in all) if (i.isChecked) i];

    return Scaffold(
      appBar: AppBar(
        title: Text(list?.name ?? ''),
        actions: [
          if (list != null) ...[
            Builder(
              builder: (context) => IconButton(
                tooltip: l10n.share,
                icon: const Icon(Icons.share_outlined),
                onPressed: all.isEmpty ? null : () => _share(context, list, all),
              ),
            ),
            PopupMenuButton<_ListAction>(
              onSelected: (action) => switch (action) {
                _ListAction.rename => _rename(list),
                _ListAction.clearChecked => _clearChecked(),
                _ListAction.delete => _delete(list),
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                    value: _ListAction.rename, child: Text(l10n.rename)),
                PopupMenuItem(
                  value: _ListAction.clearChecked,
                  enabled: checked.isNotEmpty,
                  child: Text(l10n.shoppingClearChecked),
                ),
                PopupMenuItem(
                    value: _ListAction.delete, child: Text(l10n.delete)),
              ],
            ),
          ],
        ],
      ),
      body: list == null || items == null
          ? const SizedBox.shrink()
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _AddItemField(listId: listId),
                Expanded(
                  child: items.isEmpty
                      ? EmptyState(l10n.shoppingListEmpty,
                          icon: Icons.shopping_basket_outlined,
                          hint: l10n.shoppingListEmptyHint)
                      : ListView(
                          padding: const EdgeInsets.only(top: 8, bottom: 32),
                          children: [
                            for (final item in toBuy) _itemTile(item),
                            if (checked.isNotEmpty) ...[
                              _inCartHeader(),
                              for (final item in checked) _itemTile(item),
                            ],
                          ],
                        ),
                ),
              ],
            ),
    );
  }

  Widget _inCartHeader() {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 8, 4),
      child: Row(children: [
        Expanded(
          child: Text(l10n.shoppingInCart,
              style: Theme.of(context).textTheme.titleLarge),
        ),
        TextButton(
          onPressed: _clearChecked,
          child: Text(l10n.shoppingClearChecked),
        ),
      ]),
    );
  }

  Widget _itemTile(ShoppingItem item) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final quantity = item.quantity;
    return Dismissible(
      key: ValueKey(item.id),
      direction: DismissDirection.endToStart,
      background: ColoredBox(
        color: scheme.errorContainer,
        child: Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(end: 24),
            child: Icon(Icons.delete_outline, color: scheme.onErrorContainer),
          ),
        ),
      ),
      onDismissed: (_) => _deleteItem(item.id),
      child: ListTile(
        leading: Checkbox(
          value: item.isChecked,
          onChanged: (on) => _repo.setChecked(item.id, on!),
        ),
        title: Text(
          item.name,
          style: item.isChecked
              ? TextStyle(
                  decoration: TextDecoration.lineThrough,
                  color: scheme.onSurfaceVariant)
              : null,
        ),
        subtitle: quantity == null
            ? null
            : Text(formatAmount(context, quantity, Unit.fromCode(item.unit))),
        trailing: IconButton(
          tooltip: l10n.editItem,
          icon: const Icon(Icons.edit_outlined),
          onPressed: () => _editItem(item),
        ),
        onTap: () => _repo.setChecked(item.id, !item.isChecked),
      ),
    );
  }

  void _showUndo(String message, List<ShoppingItem> removed) {
    final l10n = AppLocalizations.of(context);
    final repo = _repo;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(
        content: Text(message),
        action: SnackBarAction(
            label: l10n.undo, onPressed: () => repo.restore(removed)),
        persist: false,
      ));
  }

  Future<void> _deleteItem(int id) async {
    final message = AppLocalizations.of(context).shoppingItemDeleted;
    final item = await _repo.deleteItem(id);
    if (item != null && mounted) _showUndo(message, [item]);
  }

  Future<void> _clearChecked() async {
    final l10n = AppLocalizations.of(context);
    final removed = await _repo.clearChecked(listId);
    if (removed.isNotEmpty && mounted) {
      _showUndo(l10n.shoppingCleared(removed.length), removed);
    }
  }

  Future<void> _editItem(ShoppingItem item) async {
    final edited = await showDialog<_Edit>(
      context: context,
      builder: (_) => _EditItemDialog(item),
    );
    switch (edited) {
      case null:
        return;
      case _Delete():
        await _deleteItem(item.id);
      case _Save(:final input):
        await _repo.updateItem(item.id, input);
    }
  }

  /// The whole list as a Markdown task list ([shoppingListMarkdown]), as
  /// text or as a .md file that the app can import again.
  Future<void> _share(BuildContext context, ShoppingList list,
      List<ShoppingItem> items) async {
    final l10n = AppLocalizations.of(context);
    final as = await showModalBottomSheet<_ShareAs>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            title: Text(l10n.share,
                style: Theme.of(context).textTheme.titleMedium),
            subtitle: Text(list.name),
          ),
          for (final (format, icon, title, hint) in [
            (_ShareAs.text, Icons.notes, l10n.shareAsText,
                l10n.shareAsTextHint),
            (_ShareAs.markdown, Icons.description_outlined,
                l10n.shareAsMarkdown, l10n.shareAsMarkdownHint),
            (_ShareAs.qr, Icons.qr_code_2, l10n.shareAsQr,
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
    if (as == null || !context.mounted) return;
    final box = context.findRenderObject() as RenderBox?;
    final origin =
        box == null ? null : box.localToGlobal(Offset.zero) & box.size;
    final text = shoppingListMarkdown(
      list.name,
      [
        for (final i in items)
          (
            name: i.name,
            quantity: i.quantity,
            unit: Unit.fromCode(i.unit),
            checked: i.isChecked,
          ),
      ],
      (quantity, unit) => formatAmount(context, quantity, unit),
    );
    Future<void> shareFile() => ref.read(shareFileProvider)(utf8.encode(text),
        fileName: '${fileNameFor(list.name, fallback: 'shopping')}.md',
        mimeType: 'text/markdown',
        subject: list.name,
        origin: origin);
    switch (as) {
      case _ShareAs.text:
        await ref.read(shareTextProvider)(text,
            subject: list.name, origin: origin);
      case _ShareAs.markdown:
        await shareFile();
      case _ShareAs.qr:
        final payload = shoppingQrPayload(text);
        if (utf8.encode(payload).length <= qrMaxAnimatedBytes) {
          await showQrCode(context, list.name,
              text: payload, hint: l10n.shoppingQrHint);
          return;
        }
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(SnackBar(
            content: Text(l10n.qrTooLarge),
            action: SnackBarAction(label: l10n.shareFile, onPressed: shareFile),
          ));
    }
  }

  Future<void> _rename(ShoppingList list) {
    final l10n = AppLocalizations.of(context);
    return showNameDialog(
      context,
      title: l10n.rename,
      confirmLabel: l10n.save,
      initialName: list.name,
      submit: (name) async =>
          await _repo.renameList(listId, name) ? null : l10n.nameTaken,
    );
  }

  Future<void> _delete(ShoppingList list) async {
    final l10n = AppLocalizations.of(context);
    final navigator = Navigator.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.deleteListTitle),
        content: Text(l10n.deleteListBody(list.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    navigator.pop();
    await _repo.deleteList(listId);
  }
}

/// Adds what is typed, reading an amount before or after the name ("500 g
/// flour", "flour 500 g", [parseShoppingEntry]), and shows below the field
/// how it is read.
class _AddItemField extends ConsumerStatefulWidget {
  const _AddItemField({required this.listId});

  final int listId;

  @override
  ConsumerState<_AddItemField> createState() => _AddItemFieldState();
}

class _AddItemFieldState extends ConsumerState<_AddItemField> {
  late final _controller = TextEditingController()
    ..addListener(() => setState(() {}));
  final _focus = FocusNode();

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _submit(String text) async {
    final entry = parseShoppingEntry(text);
    if (entry.name.isEmpty) return;
    _controller.clear();
    _focus.requestFocus();
    await ref.read(shoppingRepositoryProvider).addItems(widget.listId, [
      ShoppingItemInput(entry.name,
          quantity: entry.quantity, unit: entry.unit),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = _controller.text.trim();
    final entry = parseShoppingEntry(text);
    final quantity = entry.quantity;
    final preview = text.isEmpty
        ? null
        : entry.name.isEmpty
            ? l10n.shoppingAddNeedsName
            : quantity == null
                ? l10n.shoppingAddPreviewName(entry.name)
                : l10n.shoppingAddPreview(
                    entry.name, formatAmount(context, quantity, entry.unit));
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: TextField(
        controller: _controller,
        focusNode: _focus,
        decoration: InputDecoration(
          hintText: l10n.shoppingAddHint,
          prefixIcon: IconButton(
            tooltip: l10n.shoppingAddItem,
            icon: const Icon(Icons.add),
            onPressed: entry.name.isEmpty
                ? null
                : () => _submit(_controller.text),
          ),
          helperText: preview,
        ),
        textCapitalization: TextCapitalization.sentences,
        textInputAction: TextInputAction.done,
        onSubmitted: _submit,
      ),
    );
  }
}

sealed class _Edit {}

class _Save extends _Edit {
  _Save(this.input);

  final ShoppingItemInput input;
}

class _Delete extends _Edit {}

class _EditItemDialog extends StatefulWidget {
  const _EditItemDialog(this.item);

  final ShoppingItem item;

  @override
  State<_EditItemDialog> createState() => _EditItemDialogState();
}

class _EditItemDialogState extends State<_EditItemDialog> {
  late final _name = TextEditingController(text: widget.item.name);
  late final _quantity = TextEditingController(
      text: widget.item.quantity == null
          ? ''
          : formatQuantity(context, widget.item.quantity!));
  late Unit? _unit = Unit.fromCode(widget.item.unit);

  @override
  void dispose() {
    _name.dispose();
    _quantity.dispose();
    super.dispose();
  }

  void _save() {
    if (_name.text.trim().isEmpty) return;
    Navigator.of(context).pop(_Save(ShoppingItemInput(_name.text,
        quantity: parseQuantity(_quantity.text), unit: _unit)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.editItem),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(
          controller: _name,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: l10n.shoppingItemName),
          onSubmitted: (_) => _save(),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            flex: 2,
            child: TextField(
              controller: _quantity,
              decoration:
                  InputDecoration(labelText: l10n.ingredientQuantity),
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: DropdownButtonFormField<Unit?>(
              initialValue: _unit,
              isExpanded: true,
              decoration: InputDecoration(labelText: l10n.ingredientUnit),
              items: [
                DropdownMenuItem(child: Text(l10n.unitNone)),
                for (final u in Unit.values)
                  DropdownMenuItem(
                    value: u,
                    child: Text(unitLabel(l10n, u),
                        overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (u) => _unit = u,
            ),
          ),
        ]),
      ]),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(_Delete()),
          child: Text(l10n.delete),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(onPressed: _save, child: Text(l10n.save)),
      ],
    );
  }
}
