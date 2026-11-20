import 'dart:convert';

import 'ingredient_line.dart';
import 'recipe_input.dart';

/// A recipe found in a web page, ready to be saved as a draft. [images] are
/// absolute URLs, best first; they still have to be downloaded.
class WebRecipe {
  const WebRecipe(this.input, this.images);

  final RecipeInput input;
  final List<Uri> images;
}

/// Finds a schema.org `Recipe` in the page's JSON-LD blocks, which most
/// recipe sites include for search engines. [page] is the page's address:
/// it becomes the recipe's source and resolves relative image URLs.
/// Returns null when the page has no recipe.
WebRecipe? recipeFromHtml(String html, Uri page) {
  final scripts = RegExp(
    r'''<script[^>]*type\s*=\s*["']?application/ld\+json["']?[^>]*>(.*?)</script>''',
    caseSensitive: false,
    dotAll: true,
  );
  for (final m in scripts.allMatches(html)) {
    final Object? json;
    try {
      json = jsonDecode(m[1]!.trim());
    } on FormatException {
      continue; // Broken blocks happen; try the next one.
    }
    final recipe = _findRecipe(json, 0);
    if (recipe != null) return _read(recipe, page);
  }
  return null;
}

const _maxSearchDepth = 6;

/// Looks through lists, `@graph` and nested objects (e.g. `mainEntity`).
Map<String, Object?>? _findRecipe(Object? json, int depth) {
  if (depth > _maxSearchDepth) return null;
  if (json is List) {
    for (final item in json) {
      if (_findRecipe(item, depth + 1) case final r?) return r;
    }
  } else if (json is Map<String, Object?>) {
    final type = json['@type'];
    if (type == 'Recipe' || (type is List && type.contains('Recipe'))) {
      return json;
    }
    for (final value in json.values) {
      if (_findRecipe(value, depth + 1) case final r?) return r;
    }
  }
  return null;
}

WebRecipe _read(Map<String, Object?> r, Uri page) {
  final prep = parseIsoMinutes(_text(r['prepTime']));
  final cook = parseIsoMinutes(_text(r['cookTime']));
  final total = parseIsoMinutes(_text(r['totalTime']));
  final computed = totalMinutesFor(prep: prep, cook: cook);
  return WebRecipe(
    RecipeInput(
      title: _text(r['name']) ?? page.host,
      description: _text(r['description']),
      servings: _servings(r['recipeYield']),
      prepMinutes: prep,
      cookMinutes: cook,
      totalMinutesOverride: total != null && total != computed ? total : null,
      source: page.toString(),
      ingredients: [
        for (final line in _strings(r['recipeIngredient'] ?? r['ingredients']))
          parseIngredientLine(line),
      ],
      steps: _steps(r['recipeInstructions']),
      tools: _toolNames(r['tool']),
    ).cleaned(),
    [
      for (final url in _imageUrls(r['image']))
        if (Uri.tryParse(url) case final u?)
          if (page.resolveUri(u) case final abs when abs.isScheme('https') ||
              abs.isScheme('http'))
            abs,
    ],
  );
}

/// Minutes in an ISO 8601 duration such as "PT1H30M" or "P0DT45M".
int? parseIsoMinutes(String? text) {
  if (text == null) return null;
  final m = RegExp(
    r'^P(?:(\d+)D)?(?:T(?:(\d+(?:\.\d+)?)H)?(?:(\d+(?:\.\d+)?)M)?(?:(\d+(?:\.\d+)?)S)?)?$',
    caseSensitive: false,
  ).firstMatch(text.trim());
  if (m == null) return null;
  double part(int i) => double.tryParse(m[i] ?? '') ?? 0;
  final minutes = (part(1) * 24 * 60 + part(2) * 60 + part(3) + part(4) / 60)
      .round();
  return minutes > 0 ? minutes : null;
}

/// "4", "4 servings", ["4", "4 people"] or 4.
int? _servings(Object? value) {
  if (value is num) return value > 0 ? value.round() : null;
  for (final text in _strings(value)) {
    final m = RegExp(r'\d+').firstMatch(text);
    if (m != null) {
      final n = int.parse(m[0]!);
      if (n > 0) return n;
    }
  }
  return null;
}

/// Plain text, a list of texts, `HowToStep`s, or `HowToSection`s holding
/// steps. Text with several lines or HTML paragraphs is split into steps.
List<String> _steps(Object? value) {
  if (value is String) {
    return [
      for (final line in _cleanHtml(value, keepLines: true).split('\n'))
        if (line.trim().isNotEmpty) line.trim(),
    ];
  }
  if (value is List) return [for (final item in value) ..._steps(item)];
  if (value is Map<String, Object?>) {
    if (value['itemListElement'] case final items?) return _steps(items);
    return _steps(value['text'] ?? value['name']);
  }
  return const [];
}

/// The schema.org `tool` property: text, a list, or `HowToTool` objects
/// (with a `name`, or a `text`). Duplicates are dropped, ignoring case.
List<String> _toolNames(Object? value) {
  Iterable<String> names(Object? v) sync* {
    if (v is String) {
      if (_text(v) case final t?) yield t;
    } else if (v is List) {
      for (final item in v) {
        yield* names(item);
      }
    } else if (v is Map<String, Object?>) {
      yield* names(v['name'] ?? v['text']);
    }
  }

  final seen = <String>{};
  return [
    for (final n in names(value))
      if (seen.add(n.toLowerCase())) n,
  ];
}

Iterable<String> _imageUrls(Object? value) sync* {
  if (value is String) {
    yield value;
  } else if (value is List) {
    for (final item in value) {
      yield* _imageUrls(item);
    }
  } else if (value is Map<String, Object?>) {
    yield* _imageUrls(value['url'] ?? value['contentUrl']);
  }
}

List<String> _strings(Object? value) => switch (value) {
      String s => [?_text(s)],
      num n => ['$n'],
      List l => [for (final item in l) ..._strings(item)],
      _ => const [],
    };

String? _text(Object? value) {
  if (value is! String) return null;
  final text = _cleanHtml(value);
  return text.isEmpty ? null : text;
}

/// Removes tags and decodes entities, which some sites leave in their
/// JSON-LD text. With [keepLines], paragraph and line breaks become
/// newlines; otherwise all whitespace collapses to single spaces.
String _cleanHtml(String text, {bool keepLines = false}) {
  if (keepLines) {
    text = text.replaceAll(
        RegExp(r'<\s*(br|/p|/li|/div)[^>]*>', caseSensitive: false), '\n');
  }
  text = _decodeEntities(text.replaceAll(RegExp(r'<[^>]*>'), ' '));
  if (keepLines) {
    return text
        .split('\n')
        .map((l) => l.replaceAll(RegExp(r'\s+'), ' ').trim())
        .join('\n')
        .trim();
  }
  return text.replaceAll(RegExp(r'\s+'), ' ').trim();
}

String _decodeEntities(String text) => text.replaceAllMapped(
      RegExp(r'&(#x[0-9a-f]+|#\d+|[a-z]+);', caseSensitive: false),
      (m) {
        final e = m[1]!;
        final code = e.startsWith('#x') || e.startsWith('#X')
            ? int.tryParse(e.substring(2), radix: 16)
            : e.startsWith('#')
                ? int.tryParse(e.substring(1))
                : null;
        if (code != null) {
          return code > 0 && code <= 0x10ffff ? String.fromCharCode(code) : '';
        }
        return const {
              'amp': '&',
              'lt': '<',
              'gt': '>',
              'quot': '"',
              'apos': "'",
              'nbsp': ' ',
              'deg': '°',
              'frac12': '½',
              'frac14': '¼',
              'frac34': '¾',
            }[e.toLowerCase()] ??
            m[0]!;
      },
    );
