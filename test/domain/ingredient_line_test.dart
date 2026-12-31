import 'package:flutter_test/flutter_test.dart';
import 'package:senja/domain/ingredient_line.dart';
import 'package:senja/domain/units.dart';

void main() {
  (String, double?, Unit?, String?) parse(String line) {
    final i = parseIngredientLine(line);
    return (i.name, i.quantity, i.unit, i.note);
  }

  test('quantities, units and names', () {
    expect(parse('200 g spaghetti'), ('spaghetti', 200, Unit.g, null));
    expect(parse('200g di spaghetti'), ('spaghetti', 200, Unit.g, null));
    expect(parse('1,5 kg patate'), ('patate', 1.5, Unit.kg, null));
    expect(parse('2 cups of flour'), ('flour', 2, Unit.cup, null));
    expect(parse('3 eggs'), ('eggs', 3, null, null));
    expect(parse('2 spicchi d\'aglio'), ('aglio', 2, Unit.clove, null));
    expect(parse('1 tbsp. olive oil'), ('olive oil', 1, Unit.tbsp, null));
    expect(parse('2 large eggs'), ('eggs', 2, null, 'large'));
  });

  test('centilitres and decilitres stay as written', () {
    expect(parse('5 cl vodka'), ('vodka', 5, Unit.cl, null));
    expect(parse('2 dl di latte'), ('latte', 2, Unit.dl, null));
    expect(parse('1,5 decilitri di panna'), ('panna', 1.5, Unit.dl, null));
    expect(parse('Gin 4 cl'), ('Gin', 4, Unit.cl, null));
  });

  test('fractions and ranges', () {
    expect(parse('1/2 cup sugar').$2, 0.5);
    expect(parse('1 1/2 cups milk').$2, 1.5);
    expect(parse('1½ tsp salt').$2, 1.5);
    expect(parse('¼ teaspoon pepper'), ('pepper', 0.25, Unit.tsp, null));
    expect(parse('2-3 carrots'), ('carrots', 2, null, null));
    expect(parse('2 to 3 carrots'), ('carrots', 2, null, null));
  });

  test('quantities after the name', () {
    expect(parse('Spaghetti 320 g'), ('Spaghetti', 320, Unit.g, null));
    expect(parse('Tuorli 6 (di uova medie)'),
        ('Tuorli', 6, null, 'di uova medie'));
    expect(parse('Pecorino Romano DOP 50 g'),
        ('Pecorino Romano DOP', 50, Unit.g, null));
    expect(parse('Latte intero 1/2 l'), ('Latte intero', 0.5, Unit.l, null));
    // A trailing word that isn't a unit stays part of the name.
    expect(parse('Farina tipo 00 rimacinata'),
        ('Farina tipo 00 rimacinata', null, null, null));
  });

  test('imperial weights become grams', () {
    expect(parse('8 oz cheese'), ('cheese', 227, Unit.g, null));
    expect(parse('1 lb beef'), ('beef', 454, Unit.g, null));
  });

  test('notes from commas and parentheses', () {
    expect(parse('2 cloves garlic, minced'),
        ('garlic', 2, Unit.clove, 'minced'));
    expect(parse('1 onion (about 150 g), chopped'),
        ('onion', 1, null, 'chopped, about 150 g'));
  });

  test('lines without a quantity keep the text', () {
    expect(parse('Salt to taste'), ('Salt', null, null, null));
    expect(parse('Sale q.b.'), ('Sale', null, null, null));
    expect(parse('Fresh basil'), ('Basil', null, null, 'fresh'));
  });

  test('preparation words go to the note, so names stay the same', () {
    expect(parse('2 onions'), ('onions', 2, null, null));
    expect(parse('2 chopped onions'), ('onions', 2, null, 'chopped'));
    expect(parse('1 finely chopped onion'),
        ('onion', 1, null, 'finely chopped'));
    expect(parse('2 peeled and diced potatoes'),
        ('potatoes', 2, null, 'peeled and diced'));
    expect(parse('50 g freshly grated Parmesan, divided'),
        ('Parmesan', 50, Unit.g, 'freshly grated, divided'));
    expect(parse('1 cipolla tritata'), ('cipolla', 1, null, 'tritata'));
    expect(parse('1 cipolla bianca tritata finemente'),
        ('cipolla bianca', 1, null, 'tritata finemente'));
    expect(parse('2 carote a dadini'), ('carote', 2, null, 'a dadini'));
    expect(parse('Cipolla sbucciata e tritata 1'),
        ('Cipolla', 1, null, 'sbucciata e tritata'));
    expect(parse('Burro fuso 30 g'), ('Burro', 30, Unit.g, 'fuso'));
    expect(parse('Basilico fresco'), ('Basilico', null, null, 'fresco'));
    expect(parse('1 cipolla grande (circa 200 g)'),
        ('cipolla', 1, null, 'grande, circa 200 g'));
  });

  test('words that name a different product stay', () {
    expect(parse('500 g ground beef').$1, 'ground beef');
    expect(parse('1 tsp dried oregano').$1, 'dried oregano');
    expect(parse('400 g pomodori pelati').$1, 'pomodori pelati');
    expect(parse('200 ml whole milk').$1, 'whole milk');
    expect(parse('100 g frozen peas').$1, 'frozen peas');
    // Never the whole name.
    expect(parse('Fresh').$1, 'Fresh');
    expect(parse('2 medium'), ('medium', 2, null, null));
  });

  test('the Italian labels the app writes', () {
    expect(parse('3 pz uova'), ('uova', 3, Unit.piece, null));
    expect(parse('2 mazzetti basilico'), ('basilico', 2, Unit.bunch, null));
  });

  test('splitLeadingAmount keeps the rest as written', () {
    (double?, Unit?, String) split(String text) {
      final a = splitLeadingAmount(text);
      return (a.quantity, a.unit, a.rest);
    }

    expect(split('500 g farina 00'), (500, Unit.g, 'farina 00'));
    expect(split('1,5 kg patate'), (1.5, Unit.kg, 'patate'));
    expect(split('2 cipolle tritate'), (2, null, 'cipolle tritate'));
    expect(split('8 oz cheese'), (227, Unit.g, 'cheese'));
    expect(split('basilico'), (null, null, 'basilico'));
  });

  test('base names drop preparation and size words', () {
    expect(ingredientBaseName('Zenzero fresco'), 'Zenzero');
    expect(ingredientBaseName('fresh ginger'), 'ginger');
    expect(ingredientBaseName('zenzero fresco grattugiato'), 'zenzero');
    expect(ingredientBaseName('carote a dadini'), 'carote');
    expect(ingredientBaseName('limoni bio'), 'limoni');
    expect(ingredientBaseName('farina di mandorle'), 'farina di mandorle');
    expect(ingredientBaseName('pomodori secchi'), 'pomodori secchi');
    expect(ingredientBaseName('fresco'), 'fresco');
  });
}
