import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senja/data/providers.dart';
import 'package:senja/data/settings_storage.dart';

void main() {
  late Directory tmp;
  late File file;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('settings_test');
    file = File('${tmp.path}/settings.json');
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  test('values survive reopening', () async {
    final settings = await SettingsStorage.load(file);
    expect(settings.getString('themeMode'), isNull);
    await settings.setString('themeMode', 'dark');

    expect((await SettingsStorage.load(file)).getString('themeMode'), 'dark');
  });

  test('bools survive reopening', () async {
    final settings = await SettingsStorage.load(file);
    expect(settings.getBool(tutorialSeenKey), isNull);
    await settings.setBool(tutorialSeenKey, true);
    await settings.setString('themeMode', 'dark');
    expect(settings.getBool('themeMode'), isNull, reason: 'not a bool');

    expect((await SettingsStorage.load(file)).getBool(tutorialSeenKey), isTrue);
  });

  test('a broken file falls back to defaults', () async {
    file.writeAsStringSync('{not json');
    final settings = await SettingsStorage.load(file);
    expect(settings.getString('themeMode'), isNull);
    await settings.setString('themeMode', 'light');
    expect((await SettingsStorage.load(file)).getString('themeMode'), 'light');
  });

  test('replaceAll swaps every value and is saved', () async {
    final settings = await SettingsStorage.load(file);
    await settings.setString('themeMode', 'dark');
    await settings.replaceAll({'hemisphere': 'south'});
    expect(settings.values, {'hemisphere': 'south'});

    final reopened = await SettingsStorage.load(file);
    expect(reopened.getString('themeMode'), isNull);
    expect(reopened.getString('hemisphere'), 'south');
  });

  test('recent searches: newest first, no duplicates, at most 10', () async {
    final settings = await SettingsStorage.load(file);
    final container = ProviderContainer(overrides: [
      settingsStorageProvider.overrideWithValue(settings),
    ]);
    addTearDown(container.dispose);
    final recent = container.read(recentSearchesProvider.notifier);
    List<String> state() => container.read(recentSearchesProvider);

    await recent.add('  pasta ');
    await recent.add('soup');
    await recent.add('');
    await recent.add('Pasta');
    expect(state(), ['Pasta', 'soup'], reason: 'moved up, matched ignoring case');
    for (var i = 0; i < 12; i++) {
      await recent.add('q$i');
    }
    expect(state(), hasLength(RecentSearches.max));
    expect(state().first, 'q11');

    await recent.remove('q11');
    expect(state().first, 'q10');
    expect((await SettingsStorage.load(file)).getStringList('recentSearches'),
        state(), reason: 'saved');
    await recent.clear();
    expect(state(), isEmpty);
  });
}
