import 'package:flutter_test/flutter_test.dart';
import 'package:senja/domain/cook_match.dart';
import 'package:senja/domain/normalize.dart';

List<String> keys(List<String> names) =>
    [for (final n in names) normalizeIngredientName(n)];

Set<String> have(List<String> names) => keys(names).toSet();

void main() {
  final recipes = [
    ('pesto', keys(['basil', 'pine nuts', 'parmesan', 'olive oil', 'salt'])),
    ('caprese', keys(['tomatoes', 'mozzarella', 'basil'])),
    ('salad', keys(['cherry tomatoes', 'cucumber'])),
    ('bread', keys(['flour', 'water', 'yeast'])),
  ];

  List<String> titles(List<CookMatch<String>> m) => [for (final x in m) x.recipe];

  test('ranks by fewest missing, then most covered', () {
    final m = matchRecipes(recipes, have(['basil', 'tomato', 'mozzarella']));
    expect(titles(m), ['caprese', 'salad', 'pesto']);
    expect(m.first.missing, isEmpty);
    expect(m.first.have, 3);
    expect(m[1].missing, keys(['cucumber']));
  });

  test('a picked ingredient covers longer names, not the reverse', () {
    expect(covers(normalizeIngredientName('tomato'),
        normalizeIngredientName('cherry tomatoes')), isTrue);
    expect(covers(normalizeIngredientName('cherry tomatoes'),
        normalizeIngredientName('tomato')), isFalse);
    expect(covers(normalizeIngredientName('Pomodori'),
        normalizeIngredientName('pomodoro')), isTrue);
  });

  test('staples are skipped unless asked', () {
    final m = matchRecipes(recipes, have(['basil', 'pine nuts', 'parmesan']));
    expect(m.firstWhere((x) => x.recipe == 'pesto').missing, isEmpty);

    final all = matchRecipes(recipes, have(['basil', 'pine nuts', 'parmesan']),
        skipStaples: false);
    expect(all.firstWhere((x) => x.recipe == 'pesto').missing,
        keys(['olive oil', 'salt']));
  });

  test('recipes sharing nothing, or missing too much, are left out', () {
    expect(matchRecipes(recipes, have(['chocolate'])), isEmpty);
    expect(matchRecipes(recipes, {}), isEmpty);
    expect(titles(matchRecipes(recipes, have(['basil']), maxMissing: 2)),
        ['pesto', 'caprese']);
    expect(matchRecipes(recipes, have(['basil']), maxMissing: 1), isEmpty);
    expect(titles(matchRecipes(recipes, have(['basil', 'tomato', 'mozzarella']),
        maxMissing: 0)), ['caprese']);
  });

  test('equal matches keep the input order', () {
    final m = matchRecipes(recipes, have(['flour', 'cucumber']));
    expect(titles(m), ['salad', 'bread']);
  });
}
