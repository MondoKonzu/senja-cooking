import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/label_repository.dart';
import '../../data/providers.dart';
import '../../l10n/app_localizations.dart';
import '../name_dialog.dart';
import '../recipes/share_recipes.dart';

/// Create, rename, share and delete tags and collections. Deleting never
/// deletes recipes.
class LabelsPage extends StatelessWidget {
  const LabelsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.manageLabels),
          bottom: TabBar(tabs: [
            Tab(text: l10n.collections),
            Tab(text: l10n.tags),
          ]),
        ),
        body: const TabBarView(children: [
          _LabelList(LabelKind.collection),
          _LabelList(LabelKind.tag),
        ]),
      ),
    );
  }
}

class _LabelList extends ConsumerWidget {
  const _LabelList(this.kind);

  final LabelKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final labels = ref.watch(labelsProvider(kind));
    final repo = ref.read(labelRepositoryProvider);
    final isTag = kind == LabelKind.tag;

    Future<void> create() => showNameDialog(
          context,
          title: isTag ? l10n.newTag : l10n.newCollection,
          confirmLabel: l10n.create,
          submit: (name) async =>
              await repo.create(kind, name) == null ? l10n.nameTaken : null,
        );

    return switch (labels) {
      AsyncData(:final value) => ListView(
          padding: const EdgeInsets.only(bottom: 16),
          children: [
            ListTile(
              leading: const Icon(Icons.add),
              title: Text(isTag ? l10n.newTag : l10n.newCollection),
              onTap: create,
            ),
            if (!isTag && value.where((c) => c.recipeCount > 0).length > 1)
              Builder(
                // Its own context, so the share sheet anchors to the tile.
                builder: (context) => ListTile(
                  leading: const Icon(Icons.share_outlined),
                  title: Text(l10n.shareCollections),
                  subtitle: Text(l10n.shareCollectionsHint),
                  onTap: () => pickAndShareCollections(context, ref, value),
                ),
              ),
            const Divider(height: 1),
            if (value.isEmpty)
              Padding(
                padding: const EdgeInsets.all(32),
                child: Center(
                    child: Text(isTag ? l10n.noTags : l10n.noCollections)),
              ),
            for (final label in value)
              ListTile(
                leading: Icon(
                    isTag ? Icons.label_outline : Icons.folder_outlined),
                title: Text(label.name),
                subtitle: Text(l10n.recipeCount(label.recipeCount)),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Builder(
                      builder: (context) => IconButton(
                        tooltip: isTag ? l10n.shareTag : l10n.shareCollection,
                        icon: const Icon(Icons.share_outlined),
                        onPressed: label.recipeCount == 0
                            ? null
                            : () => shareLabel(
                                context, ref, kind, label.id, label.name),
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.rename,
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () => showNameDialog(
                        context,
                        title: l10n.rename,
                        confirmLabel: l10n.save,
                        initialName: label.name,
                        submit: (name) async =>
                            await repo.rename(kind, label.id, name)
                                ? null
                                : l10n.nameTaken,
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.delete,
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        if (await confirmDeleteLabel(
                            context, kind, label.name)) {
                          await repo.delete(kind, label.id);
                        }
                      },
                    ),
                  ],
                ),
              ),
          ],
        ),
      AsyncError() => Center(child: Text(l10n.errorGeneric)),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }
}

/// Asks before deleting a tag or collection, saying its recipes are kept.
Future<bool> confirmDeleteLabel(
    BuildContext context, LabelKind kind, String name) async {
  final l10n = AppLocalizations.of(context);
  final isTag = kind == LabelKind.tag;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(isTag ? l10n.deleteTagTitle : l10n.deleteCollectionTitle),
      content: Text(isTag
          ? l10n.deleteTagBody(name)
          : l10n.deleteCollectionBody(name)),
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
  return confirmed ?? false;
}
