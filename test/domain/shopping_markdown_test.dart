import 'package:flutter_test/flutter_test.dart';
import 'package:senja/domain/shopping_markdown.dart';
import 'package:senja/domain/units.dart';

ShoppingLine item(String name,
        {double? quantity, Unit? unit, bool checked = false}) =>
    (name: name, quantity: quantity, unit: unit, checked: checked);

/// Like the app's formatAmount: decimal comma and unit labels in Italian.
String italian(double q, Unit? unit) {
  final n = q.toString().replaceFirst(RegExp(r'\.0$'), '').replaceAll('.', ',');
  if (unit == null) return n;
  const singular = {
    Unit.piece: 'pz', Unit.tsp: 'cucchiaino', Unit.tbsp: 'cucchiaio', //
    Unit.cup: 'tazza', Unit.pinch: 'pizzico', Unit.clove: 'spicchio',
    Unit.bunch: 'mazzetto', Unit.can: 'lattina',
  };
  const plural = {
    Unit.piece: 'pz', Unit.tsp: 'cucchiaini', Unit.tbsp: 'cucchiai', //
    Unit.cup: 'tazze', Unit.pinch: 'pizzichi', Unit.clove: 'spicchi',
    Unit.bunch: 'mazzetti', Unit.can: 'lattine',
  };
  return '$n ${(q > 1 ? plural : singular)[unit] ?? unit.code}';
}

/// Like the app's formatAmount in English.
String english(double q, Unit? unit) {
  final n = q.toString().replaceFirst(RegExp(r'\.0$'), '');
  if (unit == null) return n;
  const plural = {
    Unit.cup: 'cups', Unit.pinch: 'pinches', Unit.clove: 'cloves', //
    Unit.bunch: 'bunches', Unit.can: 'cans',
  };
  return '$n ${q > 1 ? plural[unit] ?? unit.code : unit.code}';
}

void main() {
  test('writes a task list, items to buy first', () {
    final text = shoppingListMarkdown('Weekend', [
      item('latte', quantity: 1, unit: Unit.l, checked: true),
      item('farina', quantity: 500, unit: Unit.g),
      item('uova', quantity: 2),
      item('basilico'),
    ], italian);
    expect(text, '# Weekend\n\n'
        '- [ ] 500 g farina\n'
        '- [ ] 2 uova\n'
        '- [ ] basilico\n'
        '- [x] 1 l latte\n');
  });

  test('round trip with every unit, in Italian and English', () {
    for (final format in [italian, english]) {
      for (final unit in [null, ...Unit.values]) {
        for (final q in [1.0, 2.0, 1.5]) {
          final items = [
            item('farina di riso', quantity: q, unit: unit),
            item('sale'),
            item('pane', quantity: q, unit: unit, checked: true),
          ];
          final read =
              parseShoppingMarkdown(shoppingListMarkdown('Spesa', items, format));
          expect(read?.name, 'Spesa');
          expect(read?.items, items, reason: '${format(q, unit)} ($unit)');
        }
      }
    }
  });

  test('reads other list styles, skipping prose', () {
    final read = parseShoppingMarkdown('\uFEFF'
        'Some intro\r\n'
        '* 200g di spaghetti\r\n'
        '+ [X] 3 eggs\r\n'
        '1. 2 spicchi d\'aglio\r\n'
        '---\r\n'
        '## Later heading\r\n'
        '[ ] olive oil\r\n'
        '-\r\n'
        '- [ ]\r\n');
    expect(read?.name, isNull);
    expect(read?.items, [
      item('spaghetti', quantity: 200, unit: Unit.g),
      item('eggs', quantity: 3, checked: true),
      item('aglio', quantity: 2, unit: Unit.clove),
      item('olive oil'),
    ]);
  });

  test('a heading names the list, only before the items', () {
    expect(parseShoppingMarkdown('# Cena di Natale #\n- pane')?.name,
        'Cena di Natale');
    expect(parseShoppingMarkdown('- pane\n# Altro')?.name, isNull);
  });

  test('an amount alone is kept as the name', () {
    expect(parseShoppingMarkdown('- 500 g')?.items, [item('500 g')]);
  });

  test('text without a list is not a shopping list', () {
    expect(parseShoppingMarkdown(''), isNull);
    expect(parseShoppingMarkdown('nonsense'), isNull);
    expect(parseShoppingMarkdown('# Title\n\nJust some notes.\n---\n'),
        isNull);
  });

  test('QR payload reads back', () {
    final payload = shoppingQrPayload(
        shoppingListMarkdown('Weekend', [item('pane')], english));
    expect(payload, '# Weekend\n\n- [ ] pane');
    expect(parseShoppingMarkdown(payload)?.items, [item('pane')]);
  });
}
