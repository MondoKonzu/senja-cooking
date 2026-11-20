import 'dart:io';
import 'dart:math';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Recipe photos live as files under [root]; the database stores paths
/// relative to it, because the absolute app directory can move on iOS.
///
/// Picked images are copied in, so they survive changes to the gallery.
class PhotoStorage {
  PhotoStorage(this.root);

  /// Uses the app support directory, which is private to the app (the
  /// documents directory is user-visible on desktop and in iOS Files).
  static Future<PhotoStorage> open() async {
    final base = await getApplicationSupportDirectory();
    return PhotoStorage(Directory(p.join(base.path, 'photos')));
  }

  final Directory root;
  final _random = Random.secure();

  File file(String relativePath) => File(p.join(root.path, relativePath));

  /// Copies [sourcePath] into storage and returns its relative path.
  Future<String> import(String sourcePath) async {
    final name = await _newName(p.extension(sourcePath));
    await File(sourcePath).copy(p.join(root.path, name));
    return name;
  }

  /// Stores [bytes] (e.g. from a recipe file) and returns the relative path.
  /// [extension] includes the dot, like ".jpg".
  Future<String> importBytes(List<int> bytes, String extension) async {
    final name = await _newName(extension);
    await File(p.join(root.path, name)).writeAsBytes(bytes);
    return name;
  }

  Future<String> _newName(String extension) async {
    await root.create(recursive: true);
    return '${DateTime.now().microsecondsSinceEpoch}'
        '_${_random.nextInt(1 << 32).toRadixString(36)}'
        '${extension.toLowerCase()}';
  }

  /// Relative paths of all stored files.
  Future<List<String>> list() async {
    if (!await root.exists()) return [];
    return [
      await for (final entity in root.list())
        if (entity is File) p.basename(entity.path),
    ];
  }

  /// Deletes the files, ignoring ones that are already gone.
  Future<void> delete(Iterable<String> relativePaths) async {
    for (final path in relativePaths) {
      try {
        await file(path).delete();
      } on PathNotFoundException {
        // Already gone.
      }
    }
  }
}
