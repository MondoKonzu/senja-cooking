import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../data/label_repository.dart';
import '../../data/photo_storage.dart';
import '../../data/providers.dart';
import '../../data/recipe_repository.dart';
import '../../domain/recipe_input.dart';
import '../../domain/season.dart';
import '../../domain/units.dart';
import '../../l10n/app_localizations.dart';
import '../format.dart';
import '../photo_image.dart';
import 'delete_recipe.dart';
import 'recipe_detail_page.dart';

/// Creates ([recipeId] null) or edits a recipe. There is no save button:
/// changes are saved shortly after typing stops, when leaving the page and
/// when the app goes to the background. Nothing is saved without a title: a
/// new recipe is only written once it has one, and it starts as a draft.
/// Leaving a draft with content but no title asks whether to add one or
/// discard. The Save button asks whether to keep it as a draft or save it as
/// a recipe (published), and closes the editor; a published recipe can be
/// moved back to the drafts the same way, and then the editor pops with
/// `true` so [RecipeDetailPage] closes too. Collections are not edited here;
/// see [CollectionRepository].
class RecipeEditorPage extends ConsumerStatefulWidget {
  const RecipeEditorPage(
      {super.key, this.recipeId, this.openDetailOnPublish = true});

  final int? recipeId;

  /// Whether publishing replaces the editor with the recipe's page. False
  /// when the editor was opened from that page, which publishing just pops
  /// back to.
  final bool openDetailOnPublish;

  @override
  ConsumerState<RecipeEditorPage> createState() => _RecipeEditorPageState();
}

class _RecipeEditorPageState extends ConsumerState<RecipeEditorPage>
    with WidgetsBindingObserver {
  static const _autosaveDelay = Duration(milliseconds: 700);

  late final RecipeRepository _repo;
  late final PhotoStorage _photoStorage;
  int? _id;
  bool _loading = true;
  bool _isDraft = true;

  /// Set once the recipe is deleted, so nothing writes it back.
  bool _discarded = false;
  bool _dirty = false;
  Timer? _debounce;

  /// Saves run one after the other, so a new recipe is inserted only once.
  Future<void> _saving = Future.value();

  final _title = TextEditingController();
  final _titleFocus = FocusNode();
  final _description = TextEditingController();
  final _servings = TextEditingController();
  final _prep = TextEditingController();
  final _cook = TextEditingController();
  final _total = TextEditingController();
  final _notes = TextEditingController();
  final _source = TextEditingController();
  final _ingredients = <_IngredientRow>[];
  final _steps = <_TextRow>[];
  final _tools = <_TextRow>[];

  /// Relative paths, cover first. Files are copied into storage on pick and
  /// deleted by the repository once a save no longer references them.
  final _photos = <String>[];
  final _tags = <String>[];
  final _seasons = <Season>{};

  /// Why the current edits can't be saved, if they can't and the user
  /// should know: a draft with content needs a title, and published recipes
  /// must keep passing the publish validation.
  final _problem = ValueNotifier<_Unsaved?>(null);

  List<TextEditingController> get _fields =>
      [_title, _description, _servings, _prep, _cook, _total, _notes, _source];

  @override
  void initState() {
    super.initState();
    _repo = ref.read(recipeRepositoryProvider);
    _photoStorage = ref.read(photoStorageProvider);
    _id = widget.recipeId;
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  Future<void> _load() async {
    final details = _id == null ? null : await _repo.getRecipe(_id!);
    if (!mounted) return;
    if (details != null) _fill(details);
    if (_ingredients.isEmpty) _ingredients.add(_IngredientRow(_changed));
    if (_steps.isEmpty) _steps.add(_TextRow(_changed));
    for (final c in _fields) {
      c.addListener(_changed);
    }
    _problem.value = _unsavedReason(_collect());
    setState(() => _loading = false);
  }

  void _fill(RecipeDetails d) {
    final r = d.recipe;
    _isDraft = r.isDraft;
    _title.text = r.title;
    _description.text = r.description ?? '';
    _servings.text = r.servings?.toString() ?? '';
    _prep.text = r.prepMinutes?.toString() ?? '';
    _cook.text = r.cookMinutes?.toString() ?? '';
    _total.text = r.totalMinutesOverride?.toString() ?? '';
    _notes.text = r.notes ?? '';
    _source.text = r.source ?? '';
    for (final i in d.ingredients) {
      _ingredients.add(_IngredientRow(
        _changed,
        name: i.name,
        quantity: i.quantity == null ? '' : formatQuantity(context, i.quantity!),
        unit: Unit.fromCode(i.unit),
        note: i.note ?? '',
      ));
    }
    for (final s in d.steps) {
      _steps.add(_TextRow(_changed, body: s.body));
    }
    for (final t in d.tools) {
      _tools.add(_TextRow(_changed, body: t.name));
    }
    _photos.addAll(d.photos.map((p) => p.path));
    _tags.addAll(d.tags.map((t) => t.name));
    _seasons.addAll(d.seasons);
  }

  RecipeInput _collect() => RecipeInput(
        title: _title.text,
        description: _description.text,
        servings: _int(_servings),
        prepMinutes: _int(_prep),
        cookMinutes: _int(_cook),
        totalMinutesOverride: _int(_total),
        notes: _notes.text,
        source: _source.text,
        ingredients: [
          for (final r in _ingredients)
            IngredientInput(
              name: r.name.text,
              quantity: parseQuantity(r.quantity.text),
              unit: r.unit,
              note: r.note.text,
            ),
        ],
        steps: [for (final s in _steps) s.body.text],
        tools: [for (final t in _tools) t.body.text],
        photos: List.of(_photos),
        tags: List.of(_tags),
        seasons: Set.of(_seasons),
      );

  static int? _int(TextEditingController c) => int.tryParse(c.text.trim());

  _Unsaved? _unsavedReason(RecipeInput input) {
    if (!_isDraft) {
      return input.publishProblem == null ? null : _Unsaved.invalidPublished;
    }
    return input.cleaned().title.isEmpty && !input.isEmpty
        ? _Unsaved.draftTitle
        : null;
  }

  void _changed() {
    if (_discarded) return;
    _problem.value = _unsavedReason(_collect());
    _dirty = true;
    _debounce?.cancel();
    _debounce = Timer(_autosaveDelay, _flush);
  }

  /// Queues a save of the current state if anything changed.
  void _flush() {
    _debounce?.cancel();
    if (!_dirty || _discarded) return;
    final input = _collect();
    if (input.cleaned().title.isEmpty) return;
    if (!_isDraft && input.publishProblem != null) return;
    _dirty = false;
    _saving = _saving.then((_) async {
      if (_discarded) return;
      try {
        _id = await _repo.save(_id, input);
      } catch (e, s) {
        FlutterError.reportError(FlutterErrorDetails(exception: e, stack: s));
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _flush();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (!_loading) _flush(); // reads the controllers, so before disposing
    for (final c in _fields) {
      c.dispose();
    }
    _titleFocus.dispose();
    for (final r in _ingredients) {
      r.dispose();
    }
    for (final s in [..._steps, ..._tools]) {
      s.dispose();
    }
    _problem.dispose();
    super.dispose();
  }

  Future<void> _publish() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    var problem = _collect().publishProblem;
    if (problem == null) {
      _dirty = true;
      _flush();
      await _saving;
      problem = await _repo.publish(_id!);
    }
    if (problem != null) {
      messenger.showSnackBar(SnackBar(
        content: Text(switch (problem) {
          PublishProblem.missingTitle => l10n.publishMissingTitle,
          PublishProblem.missingContent => l10n.publishMissingContent,
        }),
      ));
      return;
    }
    final id = _id!;
    if (widget.openDetailOnPublish) {
      navigator.pushReplacement(MaterialPageRoute(
          builder: (_) => RecipeDetailPage(recipeId: id)));
    } else {
      navigator.pop();
    }
    messenger.showSnackBar(SnackBar(content: Text(l10n.published)));
  }

  /// Asks whether to save as a draft or as a recipe, then leaves the editor.
  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final input = _collect();
    final choice = await showModalBottomSheet<_SaveAs>(
      context: context,
      builder: (context) => _SaveSheet(
        isDraft: _isDraft,
        recipeProblem: input.publishProblem,
        hasTitle: input.cleaned().title.isNotEmpty,
      ),
    );
    if (choice == null || !mounted) return;
    switch ((choice, _isDraft)) {
      case (_SaveAs.recipe, true):
        await _publish();
      case (_SaveAs.recipe, false):
        navigator.pop(); // saved on dispose
      case (_SaveAs.draft, true):
        navigator.pop(); // saved on dispose
        messenger.showSnackBar(SnackBar(content: Text(l10n.draftSaved)));
      case (_SaveAs.draft, false):
        await _moveToDraft();
    }
  }

  /// Saves the current edits as a draft (they no longer need to pass the
  /// publish validation) and moves the recipe out of the published ones.
  Future<void> _moveToDraft() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final repo = _repo;
    _isDraft = true;
    _problem.value = _unsavedReason(_collect());
    _dirty = true;
    _flush();
    await _saving;
    final id = _id!;
    await repo.unpublish(id);
    navigator.pop();
    messenger.showSnackBar(SnackBar(
      content: Text(l10n.movedToDraft),
      action: SnackBarAction(
          label: l10n.undo, onPressed: () => repo.publish(id)),
    ));
  }

  Future<void> _delete() async {
    _flush();
    await _saving;
    if (!mounted) return;
    if (_id == null) {
      // Nothing was ever saved, apart from any picked photo files.
      _discarded = true;
      unawaited(_photoStorage.delete(_photos));
      Navigator.of(context).pop();
      return;
    }
    await deleteRecipe(context, ref,
        id: _id!, title: _title.text, onConfirmed: () => _discarded = true);
  }

  /// Leaving a draft that has content but no title: either go back to the
  /// title, or leave without saving (a recipe never saved is dropped, an
  /// existing draft keeps its last saved version).
  Future<void> _confirmLeave() async {
    final l10n = AppLocalizations.of(context);
    final navigator = Navigator.of(context);
    final addTitle = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.leaveWithoutTitleTitle),
        content: Text(
          _id == null
              ? l10n.leaveWithoutTitleNew
              : l10n.leaveWithoutTitleExisting,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.discard),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.addTitle),
          ),
        ],
      ),
    );
    if (!mounted || addTitle == null) return;
    if (addTitle) {
      _titleFocus.requestFocus();
      return;
    }
    await _saving;
    _discarded = true;
    _debounce?.cancel();
    // Photos picked for a recipe that was never saved. For an existing
    // draft, unsaved new photos are swept at the next start.
    if (_id == null) unawaited(_photoStorage.delete(_photos));
    navigator.pop();
  }

  Future<void> _addPhotos() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final picker = ImagePicker();
    var source = ImageSource.gallery;
    if (picker.supportsImageSource(ImageSource.camera)) {
      final chosen = await showModalBottomSheet<ImageSource>(
        context: context,
        builder: (context) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(l10n.photoFromCamera),
              onTap: () => Navigator.of(context).pop(ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(l10n.photoFromGallery),
              onTap: () => Navigator.of(context).pop(ImageSource.gallery),
            ),
          ]),
        ),
      );
      if (chosen == null) return;
      source = chosen;
    }

    // Downscaled on pick: plenty for a phone screen, and keeps storage small.
    const maxSide = 2048.0;
    const quality = 85;
    try {
      final picked = source == ImageSource.camera
          ? [
              ?await picker.pickImage(
                  source: source,
                  maxWidth: maxSide,
                  maxHeight: maxSide,
                  imageQuality: quality),
            ]
          : await picker.pickMultiImage(
              maxWidth: maxSide, maxHeight: maxSide, imageQuality: quality);
      if (picked.isEmpty) return;
      final paths = [
        for (final file in picked) await _photoStorage.import(file.path),
      ];
      if (!mounted || _discarded) {
        await _photoStorage.delete(paths);
        return;
      }
      setState(() => _photos.addAll(paths));
      _changed();
    } catch (e, s) {
      FlutterError.reportError(FlutterErrorDetails(exception: e, stack: s));
      messenger.showSnackBar(SnackBar(content: Text(l10n.photoAddFailed)));
    }
  }

  Future<void> _photoActions(String path) async {
    final l10n = AppLocalizations.of(context);
    final isCover = _photos.first == path;
    final action = await showModalBottomSheet<_PhotoAction>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (!isCover)
            ListTile(
              leading: const Icon(Icons.star_outline),
              title: Text(l10n.photoSetCover),
              onTap: () => Navigator.of(context).pop(_PhotoAction.cover),
            ),
          ListTile(
            leading: const Icon(Icons.delete_outline),
            title: Text(l10n.remove),
            onTap: () => Navigator.of(context).pop(_PhotoAction.remove),
          ),
        ]),
      ),
    );
    if (action == null || !mounted) return;
    setState(() {
      _photos.remove(path);
      if (action == _PhotoAction.cover) _photos.insert(0, path);
    });
    _changed();
  }

  /// Applies a change to tags or seasons and schedules a save.
  void _update(VoidCallback change) {
    setState(change);
    _changed();
  }

  void _addIngredient() =>
      setState(() => _ingredients.add(_IngredientRow(_changed)));

  void _addStep() => setState(() => _steps.add(_TextRow(_changed)));

  void _addTool() => setState(() => _tools.add(_TextRow(_changed)));

  void _removeRow<T extends _Row>(List<T> rows, T row) {
    setState(() => rows.remove(row));
    row.dispose();
    _changed();
  }

  void _reorder<T>(List<T> rows, int oldIndex, int newIndex) {
    setState(() => rows.insert(newIndex, rows.removeAt(oldIndex)));
    _changed();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: _problem,
      builder: (context, problem, child) => PopScope(
        canPop: problem != _Unsaved.draftTitle,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _confirmLeave();
        },
        child: child!,
      ),
      child: _scaffold(context),
    );
  }

  Widget _addRowButton(String label, VoidCallback onPressed) => Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton.icon(
          onPressed: onPressed,
          icon: const Icon(Icons.add),
          label: Text(label),
        ),
      );

  Widget _scaffold(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.recipeId == null ? l10n.newRecipe : l10n.editRecipe),
        actions: [
          if (_isDraft && !_loading)
            IconButton(
              tooltip: l10n.delete,
              icon: const Icon(Icons.delete_outline),
              onPressed: _delete,
            ),
          if (!_loading) TextButton(onPressed: _save, child: Text(l10n.save)),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                ValueListenableBuilder(
                  valueListenable: _problem,
                  builder: (context, problem, _) => switch (problem) {
                    null => const SizedBox.shrink(),
                    _Unsaved.draftTitle => _Warning(l10n.draftNeedsTitle),
                    _Unsaved.invalidPublished => _Warning(l10n.publishedNotSaved),
                  },
                ),
                TextField(
                  controller: _title,
                  focusNode: _titleFocus,
                  decoration: InputDecoration(labelText: l10n.fieldTitle),
                  textCapitalization: TextCapitalization.sentences,
                  autofocus: widget.recipeId == null,
                ),
                const SizedBox(height: 12),
                _PhotoStrip(
                  paths: _photos,
                  onAdd: _addPhotos,
                  onTap: _photoActions,
                  onReorder: (o, n) => _reorder(_photos, o, n),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _description,
                  decoration:
                      InputDecoration(labelText: l10n.fieldDescription),
                  textCapitalization: TextCapitalization.sentences,
                  minLines: 1,
                  maxLines: 4,
                ),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: _NumberField(_prep, l10n.fieldPrep)),
                  const SizedBox(width: 12),
                  Expanded(child: _NumberField(_cook, l10n.fieldCook)),
                ]),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: ListenableBuilder(
                        listenable: Listenable.merge([_prep, _cook]),
                        builder: (context, _) {
                          final computed = totalMinutesFor(
                              prep: _int(_prep), cook: _int(_cook));
                          return _NumberField(
                            _total,
                            l10n.fieldTotal,
                            hint: computed?.toString(),
                            helper: l10n.fieldTotalHelper,
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                        child: _NumberField(_servings, l10n.fieldServings)),
                  ],
                ),
                _SectionTitle(l10n.ingredients),
                ReorderableListView(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  buildDefaultDragHandles: false,
                  onReorderItem: (o, n) => _reorder(_ingredients, o, n),
                  children: [
                    for (final (index, row) in _ingredients.indexed)
                      _IngredientEditor(
                        key: row.key,
                        row: row,
                        index: index,
                        onUnitChanged: (unit) {
                          setState(() => row.unit = unit);
                          _changed();
                        },
                        onRemove: () => _removeRow(_ingredients, row),
                      ),
                  ],
                ),
                _addRowButton(l10n.addIngredient, _addIngredient),
                _SectionTitle(l10n.tools),
                ReorderableListView(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  buildDefaultDragHandles: false,
                  onReorderItem: (o, n) => _reorder(_tools, o, n),
                  children: [
                    for (final (index, row) in _tools.indexed)
                      _TextEditor(
                        key: row.key,
                        row: row,
                        index: index,
                        label: l10n.toolLabel,
                        hint: l10n.toolHint,
                        maxLines: 2,
                        onRemove: () => _removeRow(_tools, row),
                      ),
                  ],
                ),
                _addRowButton(l10n.addTool, _addTool),
                _SectionTitle(l10n.steps),
                ReorderableListView(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  buildDefaultDragHandles: false,
                  onReorderItem: (o, n) => _reorder(_steps, o, n),
                  children: [
                    for (final (index, row) in _steps.indexed)
                      _TextEditor(
                        key: row.key,
                        row: row,
                        index: index,
                        label: l10n.stepLabel(index + 1),
                        maxLines: 8,
                        onRemove: () => _removeRow(_steps, row),
                      ),
                  ],
                ),
                _addRowButton(l10n.addStep, _addStep),
                _SectionTitle(l10n.seasons),
                _SeasonPicker(
                  selected: _seasons,
                  onChanged: (seasons) => _update(() => _seasons
                    ..clear()
                    ..addAll(seasons)),
                ),
                _SectionTitle(l10n.tags),
                _TagEditor(
                  tags: _tags,
                  suggestions: [
                    for (final t in ref.watch(labelsProvider(LabelKind.tag))
                            .value ??
                        const <Label>[])
                      t.name,
                  ],
                  onAdd: (tag) => _update(() => _tags.add(tag)),
                  onRemove: (tag) => _update(() => _tags.remove(tag)),
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: _notes,
                  decoration: InputDecoration(labelText: l10n.fieldNotes),
                  textCapitalization: TextCapitalization.sentences,
                  minLines: 1,
                  maxLines: 6,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _source,
                  decoration: InputDecoration(labelText: l10n.fieldSource),
                  keyboardType: TextInputType.url,
                ),
              ],
            ),
    );
  }
}

/// Controllers for one editable list row. The key keeps each row's widget
/// state attached to it while reordering.
abstract class _Row {
  final key = UniqueKey();

  void dispose();
}

class _IngredientRow extends _Row {
  _IngredientRow(
    VoidCallback onChanged, {
    String name = '',
    String quantity = '',
    this.unit,
    String note = '',
  })  : name = TextEditingController(text: name),
        quantity = TextEditingController(text: quantity),
        note = TextEditingController(text: note) {
    for (final c in [this.name, this.quantity, this.note]) {
      c.addListener(onChanged);
    }
  }

  final TextEditingController name;
  final TextEditingController quantity;
  final TextEditingController note;
  Unit? unit;

  @override
  void dispose() {
    name.dispose();
    quantity.dispose();
    note.dispose();
  }
}

class _TextRow extends _Row {
  _TextRow(VoidCallback onChanged, {String body = ''})
      : body = TextEditingController(text: body) {
    this.body.addListener(onChanged);
  }

  final TextEditingController body;

  @override
  void dispose() => body.dispose();
}

class _IngredientEditor extends StatelessWidget {
  const _IngredientEditor({
    super.key,
    required this.row,
    required this.index,
    required this.onUnitChanged,
    required this.onRemove,
  });

  final _IngredientRow row;
  final int index;
  final ValueChanged<Unit?> onUnitChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _DragHandle(index),
          Expanded(
            child: Column(
              children: [
                TextField(
                  controller: row.name,
                  decoration: InputDecoration(
                      labelText: l10n.ingredientName, isDense: true),
                  textCapitalization: TextCapitalization.sentences,
                ),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: row.quantity,
                      decoration: InputDecoration(
                          labelText: l10n.ingredientQuantity, isDense: true),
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
                      initialValue: row.unit,
                      isExpanded: true,
                      decoration: InputDecoration(
                          labelText: l10n.ingredientUnit, isDense: true),
                      items: [
                        DropdownMenuItem(child: Text(l10n.unitNone)),
                        for (final u in Unit.values)
                          DropdownMenuItem(
                            value: u,
                            child: Text(unitLabel(l10n, u),
                                overflow: TextOverflow.ellipsis),
                          ),
                      ],
                      onChanged: onUnitChanged,
                    ),
                  ),
                ]),
                const SizedBox(height: 8),
                TextField(
                  controller: row.note,
                  decoration: InputDecoration(
                      labelText: l10n.ingredientNote, isDense: true),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: l10n.remove,
            icon: const Icon(Icons.close),
            onPressed: onRemove,
          ),
        ],
      ),
    );
  }
}

class _TextEditor extends StatelessWidget {
  const _TextEditor({
    super.key,
    required this.row,
    required this.index,
    required this.label,
    this.hint,
    required this.maxLines,
    required this.onRemove,
  });

  final _TextRow row;
  final int index;
  final String label;
  final String? hint;
  final int maxLines;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _DragHandle(index),
          Expanded(
            child: TextField(
              controller: row.body,
              decoration: InputDecoration(
                  labelText: label, hintText: hint, isDense: true),
              textCapitalization: TextCapitalization.sentences,
              minLines: 1,
              maxLines: maxLines,
            ),
          ),
          IconButton(
            tooltip: l10n.remove,
            icon: const Icon(Icons.close),
            onPressed: onRemove,
          ),
        ],
      ),
    );
  }
}

class _DragHandle extends StatelessWidget {
  const _DragHandle(this.index);

  final int index;

  @override
  Widget build(BuildContext context) => ReorderableDragStartListener(
        index: index,
        child: const Padding(
          padding: EdgeInsets.fromLTRB(0, 12, 8, 12),
          child: Icon(Icons.drag_indicator),
        ),
      );
}

class _NumberField extends StatelessWidget {
  const _NumberField(this.controller, this.label, {this.hint, this.helper});

  final TextEditingController controller;
  final String label;
  final String? hint;
  final String? helper;

  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          // Otherwise the hint only shows once the field is focused.
          floatingLabelBehavior:
              hint == null ? null : FloatingLabelBehavior.always,
          helperText: helper,
          helperMaxLines: 2,
        ),
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 28, bottom: 8),
        child: Text(text, style: Theme.of(context).textTheme.titleLarge),
      );
}

enum _PhotoAction { cover, remove }

enum _Unsaved { draftTitle, invalidPublished }

enum _SaveAs { recipe, draft }

/// The Save button's choice: a recipe (published) or a draft. The current
/// state is checked; an option that can't be saved says why.
class _SaveSheet extends StatelessWidget {
  const _SaveSheet({
    required this.isDraft,
    required this.recipeProblem,
    required this.hasTitle,
  });

  final bool isDraft;
  final PublishProblem? recipeProblem;
  final bool hasTitle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Widget? check(bool current) => current ? const Icon(Icons.check) : null;
    return SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(
          title: Text(l10n.saveAs,
              style: Theme.of(context).textTheme.titleMedium),
        ),
        ListTile(
          leading: const Icon(Icons.menu_book_outlined),
          title: Text(l10n.saveAsRecipe),
          subtitle: Text(switch (recipeProblem) {
            null => l10n.saveAsRecipeHint,
            PublishProblem.missingTitle => l10n.publishMissingTitle,
            PublishProblem.missingContent => l10n.publishMissingContent,
          }),
          trailing: check(!isDraft),
          enabled: recipeProblem == null,
          onTap: () => Navigator.of(context).pop(_SaveAs.recipe),
        ),
        ListTile(
          leading: const Icon(Icons.edit_note),
          title: Text(l10n.saveAsDraft),
          subtitle:
              Text(hasTitle ? l10n.saveAsDraftHint : l10n.draftNeedsTitle),
          trailing: check(isDraft),
          enabled: hasTitle,
          onTap: () => Navigator.of(context).pop(_SaveAs.draft),
        ),
      ]),
    );
  }
}

/// Horizontal row of photo thumbnails, cover marked, plus an "add" tile.
/// Photos can be dragged (long press on touch screens); the first is the
/// cover.
class _PhotoStrip extends StatelessWidget {
  const _PhotoStrip({
    required this.paths,
    required this.onAdd,
    required this.onTap,
    required this.onReorder,
  });

  static const _size = 88.0;

  final List<String> paths;
  final VoidCallback onAdd;
  final ValueChanged<String> onTap;
  final void Function(int oldIndex, int newIndex) onReorder;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: _size,
      child: ReorderableListView(
        scrollDirection: Axis.horizontal,
        onReorderItem: onReorder,
        footer: SizedBox.square(
          dimension: _size,
          child: OutlinedButton(
            onPressed: onAdd,
            style: OutlinedButton.styleFrom(
              padding: EdgeInsets.zero,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
            child: Tooltip(
              message: l10n.photoAdd,
              child: const Icon(Icons.add_a_photo_outlined),
            ),
          ),
        ),
        children: [
          for (final (index, path) in paths.indexed)
            Padding(
              key: ValueKey(path),
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => onTap(path),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Stack(children: [
                    PhotoImage(path, width: _size, height: _size),
                    if (index == 0)
                      PositionedDirectional(
                        start: 4,
                        top: 4,
                        child: Tooltip(
                          message: l10n.photoCover,
                          child: CircleAvatar(
                            radius: 12,
                            backgroundColor: scheme.secondaryContainer,
                            child: Icon(Icons.star,
                                size: 16, color: scheme.onSecondaryContainer),
                          ),
                        ),
                      ),
                  ]),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Warning extends StatelessWidget {
  const _Warning(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.errorContainer,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Icon(Icons.warning_amber, color: scheme.onErrorContainer),
            const SizedBox(width: 12),
            Expanded(
              child: Text(text,
                  style: TextStyle(color: scheme.onErrorContainer)),
            ),
          ]),
        ),
      ),
    );
  }
}

/// One chip per season plus "All year", which toggles all four.
class _SeasonPicker extends StatelessWidget {
  const _SeasonPicker({required this.selected, required this.onChanged});

  final Set<Season> selected;
  final ValueChanged<Set<Season>> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final allYear = selected.length == Season.values.length;
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        FilterChip(
          label: Text(l10n.allYear),
          selected: allYear,
          onSelected: (_) =>
              onChanged(allYear ? const {} : Season.values.toSet()),
        ),
        for (final season in Season.values)
          FilterChip(
            label: Text(seasonLabel(l10n, season)),
            selected: selected.contains(season),
            onSelected: (on) => onChanged(on
                ? {...selected, season}
                : selected.difference({season})),
          ),
      ],
    );
  }
}

/// Chosen tags as removable chips, plus a field that suggests existing tags
/// and also accepts new ones.
class _TagEditor extends StatefulWidget {
  const _TagEditor({
    required this.tags,
    required this.suggestions,
    required this.onAdd,
    required this.onRemove,
  });

  final List<String> tags;
  final List<String> suggestions;
  final ValueChanged<String> onAdd;
  final ValueChanged<String> onRemove;

  @override
  State<_TagEditor> createState() => _TagEditorState();
}

class _TagEditorState extends State<_TagEditor> {
  final _controller = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  bool _has(String tag) =>
      widget.tags.any((t) => t.toLowerCase() == tag.toLowerCase());

  void _add(String tag) {
    tag = tag.trim();
    // Reuse the existing spelling, as the repository will match it anyway.
    tag = widget.suggestions.firstWhere(
        (s) => s.toLowerCase() == tag.toLowerCase(),
        orElse: () => tag);
    if (tag.isNotEmpty && !_has(tag)) widget.onAdd(tag);
    _controller.clear();
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.tags.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final tag in widget.tags)
                  InputChip(
                    label: Text(tag),
                    onDeleted: () => widget.onRemove(tag),
                    deleteButtonTooltipMessage: l10n.remove,
                  ),
              ],
            ),
          ),
        RawAutocomplete<String>(
          textEditingController: _controller,
          focusNode: _focus,
          optionsBuilder: (value) {
            final q = value.text.trim().toLowerCase();
            if (q.isEmpty) return const [];
            return widget.suggestions
                .where((s) => s.toLowerCase().contains(q) && !_has(s));
          },
          onSelected: _add,
          fieldViewBuilder: (context, controller, focusNode, _) => TextField(
            controller: controller,
            focusNode: focusNode,
            decoration: InputDecoration(
              labelText: l10n.addTag,
              isDense: true,
              suffixIcon: IconButton(
                tooltip: l10n.addTag,
                icon: const Icon(Icons.add),
                onPressed: () => _add(controller.text),
              ),
            ),
            onSubmitted: _add,
          ),
          optionsViewBuilder: (context, onSelected, options) => Align(
            alignment: AlignmentDirectional.topStart,
            child: Material(
              elevation: 4,
              borderRadius: BorderRadius.circular(8),
              child: ConstrainedBox(
                constraints:
                    const BoxConstraints(maxHeight: 240, maxWidth: 320),
                child: ListView(
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  children: [
                    for (final option in options)
                      ListTile(
                        dense: true,
                        title: Text(option),
                        onTap: () => onSelected(option),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
