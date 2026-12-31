import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/providers.dart';
import '../../data/recipe_file.dart';
import '../../domain/season.dart';
import '../../l10n/app_localizations.dart';
import '../import_file.dart';
import '../tutorial_page.dart';

/// Hemisphere, language, the manual library export and import, and the
/// guide ([TutorialPage]).
class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  /// While exporting or importing the library.
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final hemisphere = ref.watch(hemisphereProvider);
    final language = ref.watch(languageProvider);
    String hemisphereLabel(Hemisphere h) => switch (h) {
          Hemisphere.north => l10n.hemisphereNorth,
          Hemisphere.south => l10n.hemisphereSouth,
        };
    String languageLabel(AppLanguage l) => switch (l) {
          AppLanguage.system => l10n.languageSystem,
          AppLanguage.english => l10n.languageEnglish,
          AppLanguage.italian => l10n.languageItalian,
        };
    Widget header(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
          child: Text(text,
              style: theme.textTheme.titleSmall
                  ?.copyWith(color: theme.colorScheme.secondary)),
        );

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.settings),
        bottom: _busy
            ? const PreferredSize(
                preferredSize: Size.fromHeight(4),
                child: LinearProgressIndicator(),
              )
            : null,
      ),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.public),
            title: Text(l10n.hemisphere),
            subtitle: Text(
                '${hemisphereLabel(hemisphere)} · ${l10n.hemisphereHint}'),
            onTap: () async {
              final picked = await _pick(context, l10n.hemisphere, [
                for (final h in Hemisphere.values) (h, hemisphereLabel(h)),
              ], hemisphere);
              if (picked != null) {
                ref.read(hemisphereProvider.notifier).set(picked);
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.translate),
            title: Text(l10n.language),
            subtitle: Text(languageLabel(language)),
            onTap: () async {
              final picked = await _pick(context, l10n.language, [
                for (final l in AppLanguage.values) (l, languageLabel(l)),
              ], language);
              if (picked != null) {
                ref.read(languageProvider.notifier).set(picked);
              }
            },
          ),
          header(l10n.backupSection),
          Builder(
            // Its own context, so the share sheet anchors to the tile.
            builder: (context) => ListTile(
              leading: const Icon(Icons.upload_file),
              title: Text(l10n.exportLibrary),
              subtitle: Text(l10n.exportLibraryHint),
              enabled: !_busy,
              onTap: () => _export(context),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.settings_backup_restore),
            title: Text(l10n.importLibrary),
            subtitle: Text(l10n.importLibraryHint),
            enabled: !_busy,
            onTap: _import,
          ),
          ListTile(
            leading: const Icon(Icons.help_outline),
            title: Text(l10n.tutorialGuide),
            subtitle: Text(l10n.tutorialGuideHint),
            onTap: () => openTutorial(context),
          ),
          if (ref.watch(appVersionProvider).value case final version?)
            ListTile(
              leading: const Icon(Icons.info_outline),
              title: Text(l10n.appVersion(version)),
            ),
        ],
      ),
    );
  }

  Future<void> _export(BuildContext tileContext) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final box = tileContext.findRenderObject() as RenderBox?;
    final origin =
        box == null ? null : box.localToGlobal(Offset.zero) & box.size;
    setState(() => _busy = true);
    try {
      final bytes = await ref.read(libraryBackupProvider).export();
      final date = DateFormat('yyyy-MM-dd').format(DateTime.now());
      final extension = RecipeFile.extensionFor(RecipeFileKind.library);
      await ref.read(shareFileProvider)(
        bytes,
        fileName: '${l10n.libraryFileName}-$date.$extension',
        mimeType: RecipeFile.mimeType,
        origin: origin,
      );
    } catch (e, s) {
      log('Library export failed', error: e, stackTrace: s);
      messenger.showSnackBar(SnackBar(content: Text(l10n.errorGeneric)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import() => pickAndImportFile(context, ref,
      onBusy: (busy) => mounted ? setState(() => _busy = busy) : null);
}

/// One of [options], or null when dismissed.
Future<T?> _pick<T>(BuildContext context, String title,
        List<(T, String)> options, T current) =>
    showModalBottomSheet<T>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            title: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          RadioGroup<T>(
            groupValue: current,
            onChanged: (v) => Navigator.of(context).pop(v),
            child: Column(children: [
              for (final (value, label) in options)
                RadioListTile<T>(value: value, title: Text(label)),
            ]),
          ),
        ]),
      ),
    );
