import 'package:flutter_test/flutter_test.dart';
import 'package:senja/domain/recipe_input.dart';

void main() {
  test('cleaned drops blank rows and trims text', () {
    const input = RecipeInput(
      title: '  Pesto ',
      notes: '   ',
      ingredients: [
        IngredientInput(name: ' Basil ', note: ''),
        IngredientInput(name: '  '),
      ],
      steps: ['Blend', ' ', ''],
      tools: [' Mortar ', ''],
    );
    final c = input.cleaned();
    expect(c.title, 'Pesto');
    expect(c.notes, isNull);
    expect(c.ingredients.map((i) => i.name), ['Basil']);
    expect(c.ingredients.single.note, isNull);
    expect(c.steps, ['Blend']);
    expect(c.tools, ['Mortar']);
  });

  test('isEmpty ignores blank rows', () {
    expect(const RecipeInput().isEmpty, isTrue);
    expect(
        const RecipeInput(
            ingredients: [IngredientInput(name: ' ')], steps: ['']).isEmpty,
        isTrue);
    expect(const RecipeInput(servings: 2).isEmpty, isFalse);
    expect(const RecipeInput(tags: ['quick']).isEmpty, isFalse);
  });

  test('publishing needs a title and an ingredient or step', () {
    expect(const RecipeInput(steps: ['Boil']).publishProblem,
        PublishProblem.missingTitle);
    expect(const RecipeInput(title: 'Pasta').publishProblem,
        PublishProblem.missingContent);
    expect(const RecipeInput(title: 'Pasta', steps: ['Boil']).publishProblem,
        isNull);
    expect(
        const RecipeInput(
            title: 'Pasta',
            ingredients: [IngredientInput(name: 'Pasta')]).publishProblem,
        isNull);
  });

  test('total minutes', () {
    expect(totalMinutesFor(), isNull);
    expect(totalMinutesFor(prep: 10), 10);
    expect(totalMinutesFor(prep: 10, cook: 20), 30);
    expect(totalMinutesFor(prep: 10, cook: 20, override: 45), 45);
  });

  test('cleaned dedupes tags ignoring case and keeps the first spelling', () {
    const input = RecipeInput(tags: [' Quick', 'quick', '', 'Vegan']);
    expect(input.cleaned().tags, ['Quick', 'Vegan']);
  });
}
