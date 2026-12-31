import 'dart:convert';
import 'dart:developer';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Set once the welcome tutorial was closed, so it only opens by itself on
/// the first launch. Kept across library restores.
const tutorialSeenKey = 'tutorialSeen';

/// Small app preferences, kept as JSON in the app support directory and
/// read once at startup. Without a [file] (tests), values only live in
/// memory.
class SettingsStorage {
  SettingsStorage([this.file, Map<String, Object?>? values])
      : _values = values ?? {};

  static Future<SettingsStorage> open() async {
    final base = await getApplicationSupportDirectory();
    return load(File(p.join(base.path, 'settings.json')));
  }

  static Future<SettingsStorage> load(File file) async {
    var values = <String, Object?>{};
    try {
      if (await file.exists()) {
        values = (jsonDecode(await file.readAsString()) as Map)
            .cast<String, Object?>();
      }
    } catch (e, s) {
      // A broken file only costs the preferences; start from defaults.
      log('Could not read settings', error: e, stackTrace: s);
    }
    return SettingsStorage(file, values);
  }

  final File? file;
  final Map<String, Object?> _values;

  String? getString(String key) => _values[key] as String?;

  Future<void> setString(String key, String value) async {
    _values[key] = value;
    await _write();
  }

  /// Null when missing or not a bool.
  bool? getBool(String key) => switch (_values[key]) {
        final bool b => b,
        _ => null,
      };

  Future<void> setBool(String key, bool value) async {
    _values[key] = value;
    await _write();
  }

  /// Null when missing or not a list of strings.
  List<String>? getStringList(String key) => switch (_values[key]) {
        final List<Object?> list when list.every((e) => e is String) =>
          list.cast<String>(),
        _ => null,
      };

  Future<void> setStringList(String key, List<String> value) async {
    _values[key] = value;
    await _write();
  }

  /// Everything stored, for the library backup.
  Map<String, Object?> get values => Map.unmodifiable(_values);

  /// Replaces all values, when restoring a library backup.
  Future<void> replaceAll(Map<String, Object?> values) async {
    _values
      ..clear()
      ..addAll(values);
    await _write();
  }

  Future<void> _write() async {
    final f = file;
    if (f == null) return;
    try {
      await f.parent.create(recursive: true);
      await f.writeAsString(jsonEncode(_values));
    } catch (e, s) {
      log('Could not save settings', error: e, stackTrace: s);
    }
  }
}
