import 'package:flutter_test/flutter_test.dart';
import 'package:senja/domain/shopping.dart';
import 'package:senja/domain/units.dart';

Amount amount(double? quantity, [Unit? unit]) =>
    (quantity: quantity, unit: unit);

void main() {
  group('mergeAmounts', () {
    test('converts compatible units', () {
      expect(mergeAmounts(amount(500, Unit.g), amount(1, Unit.kg)),
          amount(1.5, Unit.kg));
      expect(mergeAmounts(amount(200, Unit.g), amount(300, Unit.g)),
          amount(500, Unit.g));
      expect(mergeAmounts(amount(600, Unit.g), amount(400, Unit.g)),
          amount(1000, Unit.g), reason: 'same unit stays as written');
      expect(mergeAmounts(amount(250, Unit.ml), amount(0.5, Unit.l)),
          amount(750, Unit.ml));
      expect(mergeAmounts(amount(5, Unit.cl), amount(20, Unit.ml)),
          amount(7, Unit.cl));
      expect(mergeAmounts(amount(2, Unit.dl), amount(1, Unit.l)),
          amount(1.2, Unit.l));
      expect(mergeAmounts(amount(3, Unit.cl), amount(1, Unit.dl)),
          amount(1.3, Unit.dl));
    });

    test('counts merge with counts and pieces', () {
      expect(mergeAmounts(amount(2), amount(3)), amount(5));
      expect(mergeAmounts(amount(2), amount(1, Unit.piece)),
          amount(3, Unit.piece));
    });

    test('other units only merge with themselves', () {
      expect(mergeAmounts(amount(1, Unit.tbsp), amount(2, Unit.tbsp)),
          amount(3, Unit.tbsp));
      expect(mergeAmounts(amount(1, Unit.tbsp), amount(1, Unit.tsp)), isNull);
      expect(mergeAmounts(amount(100, Unit.g), amount(1, Unit.l)), isNull);
      expect(mergeAmounts(amount(2), amount(100, Unit.g)), isNull);
    });

    test('an amount without quantity merges with anything', () {
      expect(mergeAmounts(amount(null), amount(100, Unit.g)),
          amount(100, Unit.g));
      expect(mergeAmounts(amount(2, Unit.tbsp), amount(null)),
          amount(2, Unit.tbsp));
      expect(mergeAmounts(amount(null), amount(null)), amount(null));
    });
  });

  test('parseShoppingEntry', () {
    expect(parseShoppingEntry(' 500 g flour '),
        (name: 'flour', quantity: 500.0, unit: Unit.g));
    expect(parseShoppingEntry('1,5kg potatoes'),
        (name: 'potatoes', quantity: 1.5, unit: Unit.kg));
    expect(parseShoppingEntry('2 eggs'),
        (name: 'eggs', quantity: 2.0, unit: null));
    expect(parseShoppingEntry('basil'),
        (name: 'basil', quantity: null, unit: null));
    expect(parseShoppingEntry('2 L milk'),
        (name: 'milk', quantity: 2.0, unit: Unit.l));
    expect(parseShoppingEntry('3 limes'),
        (name: 'limes', quantity: 3.0, unit: null),
        reason: 'only whole words are units');
  });

  test('parseShoppingEntry takes the amount before or after the name', () {
    (String, double?, Unit?) parse(String text) {
      final e = parseShoppingEntry(text);
      return (e.name, e.quantity, e.unit);
    }

    expect(parse('flour 500 g'), ('flour', 500, Unit.g));
    expect(parse('farina 500g'), ('farina', 500, Unit.g));
    expect(parse('Farina 00 1 kg'), ('Farina 00', 1, Unit.kg));
    expect(parse('uova 6'), ('uova', 6, null));
    expect(parse('flour: 500 g'), ('flour', 500, Unit.g));
    expect(parse('latte - 1,5 l'), ('latte', 1.5, Unit.l));
    expect(parse('2 spicchi aglio'), ('aglio', 2, Unit.clove));
    expect(parse('aglio 2 spicchi'), ('aglio', 2, Unit.clove));
    expect(parse('3 cucchiai di zucchero'), ('zucchero', 3, Unit.tbsp));
    expect(parse('basilico 1 mazzetto'), ('basilico', 1, Unit.bunch));
    expect(parse('500 g'), ('', 500, Unit.g));
    // Numbers that are part of the name stay there.
    expect(parse('Farina 00'), ('Farina 00', null, null));
    expect(parse('Pizza 4 stagioni'), ('Pizza 4 stagioni', null, null));
  });
}
