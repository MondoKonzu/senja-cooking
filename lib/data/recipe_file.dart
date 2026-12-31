import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;

import '../domain/collection_sort.dart';
import '../domain/recipe_input.dart';
import '../domain/season.dart';
import '../domain/units.dart';
import 'collection_repository.dart';
import 'photo_thumbnail.dart';
import 'photo_storage.dart';
import 'recipe_repository.dart';

/// What a recipe file holds: shared recipes, possibly with the collections
/// they were shared from, or a whole library backup (see [LibraryBackup]),
/// which adds tags, all collections, shopping lists and settings around the
/// same recipe entries. Both import through [RecipeImporter].
enum RecipeFileKind { recipes, library }

/// The file format for sharing recipes and backing up the library.
///
/// Written as a `.snj` file (shared recipes) or a `.snjbackup` file (library
/// backup, see [extensionFor]): [_magic], a container version byte, then
/// zlib-compressed records holding the JSON and the photos (under
/// `photos/`). Not a zip, so other apps don't unpack it and its photos
/// don't end up in the gallery. Older files, plain JSON or a zip holding
/// that JSON as [jsonName] plus the photos, still read. Recipe entries never hold
/// database ids, only the recipe's `uid`; collections (see
/// [FileCollection]) and shopping items point at recipes by their index in
/// `recipes`. Version 1 files have no uids and no collections in shared
/// files.
class RecipeFile {
  RecipeFile(this.kind, this.json, [this.files = const {}]);

  static const _app = 'senja';

  /// Marker written before the app was renamed to Senja; still read.
  static const _oldApp = 'rices_vibin';
  static const _version = 2;
  static const jsonName = 'recipes.json';

  /// File extension for each kind. Only a hint for people: [decode] goes by
  /// the content, so `.rcexp` files from before the rename still import.
  static String extensionFor(RecipeFileKind kind) => switch (kind) {
        RecipeFileKind.recipes => 'snj',
        RecipeFileKind.library => 'snjbackup',
      };
  static const mimeType = 'application/octet-stream';
  // "RCEXP", from the first extension; kept so existing files still read.
  static const _magic = [0x52, 0x43, 0x45, 0x58, 0x50];
  static const _containerVersion = 1;

  final RecipeFileKind kind;

  /// The top-level object, without the app, kind and version markers.
  final Map<String, Object?> json;

  /// Photos and any other files in the zip, by path inside it.
  final Map<String, Uint8List> files;

  List<Map<String, Object?>> get recipes => objectList(json, 'recipes');

  /// Throws a [FormatException] when malformed.
  List<FileCollection> get collections => [
    for (final c in objectList(json, 'collections'))
      FileCollection.read(c, recipes.length),
  ];

  Uint8List encode() {
    final text = utf8.encode(jsonEncode({
      'app': _app,
      'kind': kind.name,
      'version': _version,
      ...json,
    }));
    final out = BytesBuilder(copy: false);
    void uint(int value, int bytes) {
      for (var i = bytes - 1; i >= 0; i--) {
        out.addByte((value >> (8 * i)) & 0xff);
      }
    }

    uint(text.length, 4);
    out.add(text);
    uint(files.length, 4);
    for (final MapEntry(:key, :value) in files.entries) {
      final name = utf8.encode(key);
      uint(name.length, 2);
      out.add(name);
      uint(value.length, 4);
      out.add(value);
    }
    return Uint8List.fromList(
        [..._magic, _containerVersion, ...zlib.encode(out.takeBytes())]);
  }

  /// Reads a file written by [encode]. Throws a [FormatException] when it
  /// is not one, or was written by a newer version of the app.
  static RecipeFile decode(Uint8List bytes) {
    var text = bytes;
    final files = <String, Uint8List>{};
    if (_isContainer(bytes)) {
      if (bytes[_magic.length] > _containerVersion) {
        throw const FormatException('Unsupported version');
      }
      text = _unpack(bytes.sublist(_magic.length + 1), files);
    } else if (_isZip(bytes)) {
      text = _unzip(bytes, files);
    }
    final Object? root;
    try {
      root = jsonDecode(utf8.decode(text));
    } catch (_) {
      throw const FormatException('Not JSON');
    }
    if (root is! Map<String, Object?> ||
        (root['app'] != _app && root['app'] != _oldApp)) {
      throw const FormatException('Not a recipe file');
    }
    final version = root['version'];
    if (version is! int || version > _version) {
      throw const FormatException('Unsupported version');
    }
    final kind = RecipeFileKind.values.asNameMap()[root['kind']];
    if (kind == null) throw const FormatException('Unknown kind');
    return RecipeFile(
      kind,
      {...root}
        ..removeWhere((k, _) => const {'app', 'kind', 'version'}.contains(k)),
      files,
    );
  }

  static bool _isContainer(Uint8List bytes) {
    if (bytes.length <= _magic.length) return false;
    for (var i = 0; i < _magic.length; i++) {
      if (bytes[i] != _magic[i]) return false;
    }
    return true;
  }

  /// Reads the records written by [encode] into [files] and returns the
  /// JSON.
  static Uint8List _unpack(Uint8List compressed, Map<String, Uint8List> files) {
    final Uint8List data;
    try {
      data = Uint8List.fromList(zlib.decode(compressed));
    } catch (_) {
      throw const FormatException('Not a readable recipe file');
    }
    var pos = 0;
    Uint8List take(int length) {
      if (pos + length > data.length) {
        throw const FormatException('Truncated recipe file');
      }
      return Uint8List.sublistView(data, pos, pos += length);
    }

    int uint(int bytes) =>
        take(bytes).fold(0, (value, byte) => (value << 8) | byte);

    final json = take(uint(4));
    for (var count = uint(4); count > 0; count--) {
      final name = utf8.decode(take(uint(2)), allowMalformed: true);
      files[name] = take(uint(4));
    }
    return json;
  }

  /// Reads an older zip file: the other entries go into [files] and the
  /// [jsonName] entry is returned.
  static Uint8List _unzip(Uint8List bytes, Map<String, Uint8List> files) {
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes);
    } catch (_) {
      throw const FormatException('Not a readable zip');
    }
    Uint8List? json;
    for (final f in archive.files) {
      if (!f.isFile) continue;
      if (f.name == jsonName) {
        json = f.content;
      } else {
        files[f.name] = f.content;
      }
    }
    if (json == null) throw const FormatException('No $jsonName in zip');
    return json;
  }

  static bool _isZip(Uint8List bytes) =>
      bytes.length >= 4 &&
      bytes[0] == 0x50 &&
      bytes[1] == 0x4b &&
      bytes[2] == 0x03 &&
      bytes[3] == 0x04;
}

/// A recipe as read from a file. [input] lists photos by their path in the
/// file; they still have to be stored before saving.
class RecipeEntry {
  const RecipeEntry(
    this.input, {
    this.uid,
    this.isDraft,
    this.isFavorite = false,
    this.openCount = 0,
    this.lastOpenedAt,
    this.createdAt,
    this.updatedAt,
  });

  final RecipeInput input;

  /// Missing from version 1 files.
  final String? uid;

  /// Only written by library backups; shared recipes are published.
  final bool? isDraft;
  final bool isFavorite;
  final int openCount;
  /// Milliseconds since the epoch, like `Recipes.lastOpenedAt`.
  final int? lastOpenedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Writes [d] as a file entry. With [photos], its photo files are read and
  /// put in [files] under `photos/`. With [state] (library backup), draft
  /// status, favorite, open count and dates are kept too.
  static Future<Map<String, Object?>> write(
    RecipeDetails d, {
    PhotoStorage? photos,
    Map<String, Uint8List>? files,
    bool state = false,
  }) async {
    final r = d.recipe;
    final photoPaths = <String>[];
    if (photos != null && files != null) {
      for (final photo in d.photos) {
        final file = photos.file(photo.path);
        if (!await file.exists()) continue;
        final path = 'photos/${p.basename(photo.path)}';
        files[path] = await file.readAsBytes();
        photoPaths.add(path);
      }
    }
    return _withoutNulls({
      'uid': r.uid,
      'title': r.title,
      'description': r.description,
      'servings': r.servings,
      'prepMinutes': r.prepMinutes,
      'cookMinutes': r.cookMinutes,
      'totalMinutesOverride': r.totalMinutesOverride,
      'notes': r.notes,
      'source': r.source,
      'seasons': [for (final s in d.seasons) s.name],
      'tags': [for (final t in d.tags) t.name],
      'ingredients': [
        for (final i in d.ingredients)
          _withoutNulls({
            'name': i.name,
            'quantity': i.quantity,
            'unit': i.unit,
            'note': i.note,
          }),
      ],
      'steps': [for (final s in d.steps) s.body],
      if (d.tools.isNotEmpty) 'tools': [for (final t in d.tools) t.name],
      if (photoPaths.isNotEmpty) 'photos': photoPaths,
      if (state) ...{
        'isDraft': r.isDraft,
        'isFavorite': r.isFavorite,
        'openCount': r.openCount,
        if (r.lastOpenedAt case final at?)
          'lastOpenedAt': DateTime.fromMillisecondsSinceEpoch(at, isUtc: true)
              .toIso8601String(),
        'createdAt': r.createdAt.toUtc().toIso8601String(),
        'updatedAt': r.updatedAt.toUtc().toIso8601String(),
      },
    });
  }

  /// Reads an entry written by [write]. Throws a [FormatException] when a
  /// field has the wrong type. Unknown units are dropped.
  static RecipeEntry read(Map<String, Object?> json) {
    final seasons = {
      for (final name in stringList(json, 'seasons'))
        ?Season.values.asNameMap()[name],
    };
    return RecipeEntry(
      RecipeInput(
        title: field<String>(json, 'title') ?? '',
        description: field<String>(json, 'description'),
        servings: field<num>(json, 'servings')?.toInt(),
        prepMinutes: field<num>(json, 'prepMinutes')?.toInt(),
        cookMinutes: field<num>(json, 'cookMinutes')?.toInt(),
        totalMinutesOverride: field<num>(json, 'totalMinutesOverride')?.toInt(),
        notes: field<String>(json, 'notes'),
        source: field<String>(json, 'source'),
        seasons: seasons,
        tags: stringList(json, 'tags'),
        ingredients: [
          for (final i in objectList(json, 'ingredients'))
            IngredientInput(
              name: field<String>(i, 'name') ?? '',
              quantity: field<num>(i, 'quantity')?.toDouble(),
              unit: Unit.fromCode(field<String>(i, 'unit')),
              note: field<String>(i, 'note'),
            ),
        ],
        steps: stringList(json, 'steps'),
        tools: stringList(json, 'tools'),
        photos: stringList(json, 'photos'),
      ).cleaned(),
      uid: field<String>(json, 'uid'),
      isDraft: field<bool>(json, 'isDraft'),
      isFavorite: field<bool>(json, 'isFavorite') ?? false,
      openCount: field<num>(json, 'openCount')?.toInt() ?? 0,
      lastOpenedAt: dateField(json, 'lastOpenedAt')?.millisecondsSinceEpoch,
      createdAt: dateField(json, 'createdAt'),
      updatedAt: dateField(json, 'updatedAt'),
    );
  }
}

/// A collection in a file: its recipes by index in [RecipeFile.recipes],
/// in manual order.
class FileCollection {
  const FileCollection(this.name, this.sortMode, this.recipes, [this.color]);

  final String name;

  /// Null when missing or unknown.
  final CollectionSort? sortMode;

  /// The chosen color (`Collections.color`, opaque ARGB), null when
  /// automatic, missing or invalid.
  final int? color;
  final List<int> recipes;

  Map<String, Object?> write(List<int> indexes) => {
    'name': name,
    'sortMode': ?sortMode?.name,
    'color': ?color,
    'recipes': [
      for (final (position, i) in indexes.indexed)
        {'recipe': i, 'position': position},
    ],
  };

  /// Links to recipes outside the [recipeCount] entries are dropped.
  static FileCollection read(Map<String, Object?> json, int recipeCount) {
    final links = [
      for (final l in objectList(json, 'recipes'))
        if (field<num>(l, 'recipe')?.toInt() case final i?
            when i >= 0 && i < recipeCount)
          (i, field<num>(l, 'position')?.toInt() ?? 0),
    ]..sort((a, b) => a.$2.compareTo(b.$2));
    return FileCollection(
      field<String>(json, 'name')?.trim() ?? '',
      CollectionSort.values.asNameMap()[field<String>(json, 'sortMode')],
      // A set literal keeps the first occurrence, in order.
      {for (final (i, _) in links) i}.toList(),
      switch (field<num>(json, 'color')?.toInt()) {
        final c? when c >= 0xFF000000 && c <= 0xFFFFFFFF => c,
        _ => null,
      },
    );
  }
}

/// Sharing recipes, or whole collections, as a file. Importing is
/// [RecipeImporter]'s job.
/// Which photos [RecipeFiles.export] puts in the file.
enum PhotoExport {
  /// Every photo, byte for byte (files).
  full,

  /// Only the cover, shrunk ([shrinkPhoto]), for an animated QR code.
  cover,

  /// None, for a single QR code.
  none,
}

class RecipeFiles {
  RecipeFiles(this._recipes, this._collections, this._photos);

  final RecipeRepository _recipes;
  final CollectionRepository _collections;
  final PhotoStorage _photos;

  /// The published recipes among [ids], in that order, followed by those
  /// of the collections in [collectionIds] (each written with its name,
  /// order and sort mode), with the [photos] asked for.
  Future<Uint8List> export(
    List<int> ids, {
    List<int> collectionIds = const [],
    PhotoExport photos = PhotoExport.full,
  }) async {
    final files = <String, Uint8List>{};
    final entries = <Map<String, Object?>>[];
    final index = <int, int>{}; // recipe id -> position in `entries`
    Future<int?> add(int id) async {
      if (index[id] case final i?) return i;
      final d = await _recipes.getRecipe(id);
      if (d == null || d.recipe.isDraft) return null;
      final entry = await RecipeEntry.write(
        d,
        photos: photos == PhotoExport.full ? _photos : null,
        files: files,
      );
      if (photos == PhotoExport.cover && d.photos.isNotEmpty) {
        final file = _photos.file(d.photos.first.path);
        final small =
            await file.exists() ? await shrinkPhoto(await file.readAsBytes()) : null;
        if (small != null) {
          final path =
              'photos/${p.basenameWithoutExtension(d.photos.first.path)}.jpg';
          files[path] = small;
          entry['photos'] = [path];
        }
      }
      entries.add(entry);
      return index[id] = entries.length - 1;
    }

    for (final id in ids) {
      await add(id);
    }
    final collections = <Map<String, Object?>>[];
    for (final id in collectionIds) {
      final c = await _collections.get(id);
      if (c == null) continue;
      collections.add(
        FileCollection(
          c.collection.name,
          c.collection.sortMode,
          const [],
          c.collection.color,
        ).write([
          for (final recipeId in await _collections.manualOrder(id))
            ?await add(recipeId),
        ]),
      );
    }
    return RecipeFile(RecipeFileKind.recipes, {
      'recipes': entries,
      if (collections.isNotEmpty) 'collections': collections,
    }, files).encode();
  }
}

/// Stores the photos an entry refers to and returns the input pointing at
/// the stored copies. Photos missing from the file are skipped.
Future<RecipeInput> storeEntryPhotos(
  RecipeEntry entry,
  RecipeFile file,
  PhotoStorage photos,
) async {
  final stored = <String>[];
  for (final path in entry.input.photos) {
    final bytes = file.files[path];
    if (bytes == null) continue;
    stored.add(await photos.importBytes(bytes, p.extension(path)));
  }
  return entry.input.withPhotos(stored);
}

Map<String, Object?> _withoutNulls(Map<String, Object?> map) =>
    map..removeWhere((_, v) => v == null);

/// The value at [key], or null when absent. Throws when it has another type.
T? field<T>(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value == null || value is T) return value as T?;
  throw FormatException('Unexpected value for "$key"');
}

DateTime? dateField(Map<String, Object?> json, String key) {
  final text = field<String>(json, key);
  if (text == null) return null;
  return DateTime.tryParse(text)?.toLocal() ??
      (throw FormatException('Unexpected date for "$key"'));
}

List<String> stringList(Map<String, Object?> json, String key) => [
  for (final v in field<List<Object?>>(json, key) ?? const [])
    v is String ? v : throw FormatException('Unexpected item in "$key"'),
];

List<Map<String, Object?>> objectList(Map<String, Object?> json, String key) =>
    [
      for (final v in field<List<Object?>>(json, key) ?? const [])
        v is Map<String, Object?>
            ? v
            : throw FormatException('Unexpected item in "$key"'),
    ];
