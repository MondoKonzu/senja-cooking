import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'data/photo_storage.dart';
import 'data/providers.dart';
import 'data/settings_storage.dart';
import 'l10n/app_localizations.dart';
import 'ui/home_shell.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final (photos, settings) =
      await (PhotoStorage.open(), SettingsStorage.open()).wait;
  final container = ProviderContainer(overrides: [
    photoStorageProvider.overrideWithValue(photos),
    settingsStorageProvider.overrideWithValue(settings),
  ]);
  unawaited(container.read(recipeRepositoryProvider).deleteUnusedPhotos());
  runApp(UncontrolledProviderScope(
    container: container,
    child: const RecipeApp(),
  ));
}

class RecipeApp extends ConsumerWidget {
  const RecipeApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ref.watch(themeModeProvider),
      locale: ref.watch(languageProvider).locale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: const HomeShell(),
    );
  }
}
