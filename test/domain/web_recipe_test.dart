import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:senja/domain/units.dart';
import 'package:senja/domain/web_recipe.dart';

void main() {
  final page = Uri.parse('https://example.com/recipes/carbonara');

  String html(Object jsonLd) => '''
<html><head>
<script type="application/ld+json">{ broken json </script>
<script type="application/ld+json">${jsonEncode(jsonLd)}</script>
</head><body>Hello</body></html>''';

  test('reads a schema.org recipe inside @graph', () {
    final r = recipeFromHtml(
        html({
          '@context': 'https://schema.org',
          '@graph': [
            {'@type': 'WebPage', 'name': 'Not this'},
            {
              '@type': ['Recipe', 'NewsArticle'],
              'name': 'Spaghetti &amp; carbonara',
              'description': '<p>Roman   classic</p>',
              'recipeYield': ['4', '4 servings'],
              'prepTime': 'PT10M',
              'cookTime': 'PT15M',
              'totalTime': 'PT1H',
              'image': [
                {'@type': 'ImageObject', 'url': '/img/carbonara.jpg'},
                'https://cdn.example.com/b.jpg',
              ],
              'recipeIngredient': ['320 g spaghetti', '4 eggs', 'Pepper'],
              'recipeInstructions': [
                {
                  '@type': 'HowToSection',
                  'name': 'Pasta',
                  'itemListElement': [
                    {'@type': 'HowToStep', 'text': 'Boil the pasta.'},
                  ],
                },
                {'@type': 'HowToStep', 'text': 'Mix&nbsp;eggs and cheese.'},
              ],
            },
          ],
        }),
        page)!;
    final i = r.input;
    expect(i.title, 'Spaghetti & carbonara');
    expect(i.description, 'Roman classic');
    expect(i.servings, 4);
    expect(i.prepMinutes, 10);
    expect(i.cookMinutes, 15);
    expect(i.totalMinutesOverride, 60);
    expect(i.source, page.toString());
    expect(i.ingredients.map((x) => (x.name, x.quantity, x.unit)), [
      ('spaghetti', 320, Unit.g),
      ('eggs', 4, null),
      ('Pepper', null, null),
    ]);
    expect(i.steps, ['Boil the pasta.', 'Mix eggs and cheese.']);
    expect(r.images.map((u) => u.toString()), [
      'https://example.com/img/carbonara.jpg',
      'https://cdn.example.com/b.jpg',
    ]);
  });

  test('instructions as one text are split into lines', () {
    final r = recipeFromHtml(
        html({
          '@type': 'Recipe',
          'name': 'Toast',
          'recipeInstructions': 'Toast the bread.<br>Butter it.\nEat.',
          'prepTime': 'PT5M',
          'cookTime': 'PT5M',
          'totalTime': 'PT10M',
        }),
        page)!;
    expect(r.input.steps, ['Toast the bread.', 'Butter it.', 'Eat.']);
    // Matches prep + cook, so no override.
    expect(r.input.totalMinutesOverride, isNull);
  });

  test('tools as text or HowToTool objects, without duplicates', () {
    final r = recipeFromHtml(
        html({
          '@type': 'Recipe',
          'name': 'Cake',
          'tool': [
            {'@type': 'HowToTool', 'name': '24 cm cake tin'},
            'Stand mixer',
            {'@type': 'HowToTool', 'text': 'Whisk'},
            'stand mixer',
          ],
        }),
        page)!;
    expect(r.input.tools, ['24 cm cake tin', 'Stand mixer', 'Whisk']);
    final one =
        recipeFromHtml(html({'@type': 'Recipe', 'name': 'Wok', 'tool': 'Wok'}),
            page)!;
    expect(one.input.tools, ['Wok']);
  });

  test('a recipe without a name is named after the site', () {
    final r = recipeFromHtml(html({'@type': 'Recipe'}), page)!;
    expect(r.input.title, 'example.com');
  });

  test('pages without a recipe give null', () {
    expect(recipeFromHtml('<html>No data</html>', page), isNull);
    expect(recipeFromHtml(html({'@type': 'Article', 'name': 'News'}), page),
        isNull);
  });

  test('ISO durations', () {
    expect(parseIsoMinutes('PT1H30M'), 90);
    expect(parseIsoMinutes('P0DT45M'), 45);
    expect(parseIsoMinutes('P1D'), 1440);
    expect(parseIsoMinutes('PT0M'), isNull);
    expect(parseIsoMinutes('30 minutes'), isNull);
  });
}
