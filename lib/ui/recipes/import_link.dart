import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/link_import.dart';
import '../../data/providers.dart';
import '../../domain/recipe_input.dart';
import '../../l10n/app_localizations.dart';
import 'recipe_editor_page.dart';

/// Asks for a link (prefilled from the clipboard when it holds one), reads
/// the recipe on that page and opens it in the editor as a new draft.
Future<void> importFromLink(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context);
  final input = await showDialog<RecipeInput>(
    context: context,
    builder: (_) => const _LinkDialog(),
  );
  if (input == null) return;
  final id = await ref.read(recipeRepositoryProvider).save(null, input);
  messenger
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(l10n.importedFromLink)));
  await navigator.push(
      MaterialPageRoute(builder: (_) => RecipeEditorPage(recipeId: id)));
}

/// Stays open while loading and shows what went wrong, so the link can be
/// fixed and retried. Pops with the recipe once it is read.
class _LinkDialog extends ConsumerStatefulWidget {
  const _LinkDialog();

  @override
  ConsumerState<_LinkDialog> createState() => _LinkDialogState();
}

class _LinkDialogState extends ConsumerState<_LinkDialog> {
  final _controller = TextEditingController();
  bool _loading = false;
  LinkImportProblem? _problem;

  @override
  void initState() {
    super.initState();
    _pasteLink();
  }

  /// Fills in a link from the clipboard, unless the user typed already.
  Future<void> _pasteLink() async {
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text?.trim();
    if (!mounted || text == null || _controller.text.isNotEmpty) return;
    if (LinkImporter.parseLink(text) != null) _controller.text = text;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _problem = null;
    });
    try {
      final input =
          await ref.read(linkImporterProvider).fetch(_controller.text);
      if (mounted) Navigator.of(context).pop(input);
    } on LinkImportException catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _problem = e.problem;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.linkDialogTitle),
      content: TextField(
        controller: _controller,
        autofocus: true,
        enabled: !_loading,
        keyboardType: TextInputType.url,
        decoration: InputDecoration(
          labelText: l10n.linkLabel,
          helperText: l10n.linkHint,
          errorText: switch (_problem) {
            null => null,
            LinkImportProblem.invalidLink => l10n.linkInvalid,
            LinkImportProblem.unreachable => l10n.linkUnreachable,
            LinkImportProblem.noRecipe => l10n.linkNoRecipe,
          },
          errorMaxLines: 3,
          suffixIcon: _loading
              ? const Padding(
                  padding: EdgeInsets.all(12),
                  child: SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2)),
                )
              : null,
        ),
        onChanged: (_) {
          if (_problem != null) setState(() => _problem = null);
        },
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: _loading ? null : _submit,
          child: Text(l10n.importButton),
        ),
      ],
    );
  }
}
