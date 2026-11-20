import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:senja/data/link_import.dart';
import 'package:senja/data/photo_storage.dart';

void main() {
  late Directory tmp;
  late PhotoStorage photos;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('link_import_test');
    photos = PhotoStorage(tmp);
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  const page = '''
<script type="application/ld+json">
{"@type": "Recipe", "name": "Pesto", "image": "/pesto.jpg",
 "recipeIngredient": ["50 g basil"], "recipeInstructions": "Blend."}
</script>''';

  LinkImporter importer(Map<String, http.Response> responses) =>
      LinkImporter(
          MockClient((request) async =>
              responses[request.url.toString()] ?? http.Response('', 404)),
          photos);

  test('reads the recipe and stores its photo', () async {
    final input = await importer({
      'https://example.com/pesto': http.Response(page, 200),
      'https://example.com/pesto.jpg': http.Response.bytes([1, 2, 3], 200,
          headers: {'content-type': 'image/jpeg'}),
    }).fetch('example.com/pesto');
    expect(input.title, 'Pesto');
    expect(input.source, 'https://example.com/pesto');
    expect(input.ingredients.single.name, 'basil');
    expect(input.photos.single, endsWith('.jpg'));
    expect(photos.file(input.photos.single).readAsBytesSync(), [1, 2, 3]);
  });

  test('a photo that fails to load is skipped', () async {
    final input = await importer({
      'https://example.com/pesto': http.Response(page, 200),
    }).fetch('https://example.com/pesto');
    expect(input.title, 'Pesto');
    expect(input.photos, isEmpty);
  });

  test('problems are reported', () async {
    Future<LinkImportProblem?> problem(String link,
        [Map<String, http.Response> responses = const {}]) async {
      try {
        await importer(responses).fetch(link);
        return null;
      } on LinkImportException catch (e) {
        return e.problem;
      }
    }

    expect(await problem('not a link'), LinkImportProblem.invalidLink);
    expect(await problem('ftp://example.com/x'), LinkImportProblem.invalidLink);
    expect(await problem('example.com/missing'), LinkImportProblem.unreachable);
    expect(
        await problem('example.com/news',
            {'https://example.com/news': http.Response('<p>News</p>', 200)}),
        LinkImportProblem.noRecipe);
    await expectLater(
        LinkImporter(MockClient((_) => throw const SocketException('offline')),
                photos)
            .fetch('example.com'),
        throwsA(isA<LinkImportException>().having(
            (e) => e.problem, 'problem', LinkImportProblem.unreachable)));
  });

  test('pages are read as UTF-8', () async {
    final input = await importer({
      'https://example.com/x': http.Response.bytes(
          utf8.encode(page.replaceFirst('Pesto', 'Pesto alla genovese è')),
          200),
    }).fetch('https://example.com/x');
    expect(input.title, 'Pesto alla genovese è');
  });
}
