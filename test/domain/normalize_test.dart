import 'package:flutter_test/flutter_test.dart';
import 'package:senja/domain/normalize.dart';

void main() {
  void same(String a, String b) => expect(
        normalizeIngredientName(a),
        normalizeIngredientName(b),
        reason: '"$a" should match "$b"',
      );

  void different(String a, String b) => expect(
        normalizeIngredientName(a),
        isNot(normalizeIngredientName(b)),
        reason: '"$a" should not match "$b"',
      );

  test('ignores case, accents, punctuation and extra spaces', () {
    same('Tomato', 'tomato');
    same('Caffè', 'caffe');
    same('  olive   oil ', 'Olive oil');
    same('extra-virgin olive oil', 'extra virgin olive oil');
  });

  test('English plurals', () {
    same('Tomatoes', 'tomato');
    same('onions', 'onion');
    same('berries', 'berry');
    same('eggs', 'egg');
    same('potatoes', 'potato');
    same('peaches', 'peach');
    same('glass', 'glass');
  });

  test('Italian plurals', () {
    same('pomodori', 'pomodoro');
    same('patate', 'patata');
    same('cipolle', 'cipolla');
    same('uova', 'uovo');
    same('Peperoni rossi', 'peperone rosso');
  });

  test('keeps different ingredients apart', () {
    different('rice', 'rise');
    different('egg', 'eggplant');
    different('olive oil', 'olive');
  });

  test('short words and numbers are left alone', () {
    expect(normalizeIngredientName('tea'), 'tea');
    expect(normalizeIngredientName('00 flour'), '00 flour');
  });

  test('title keys ignore case, accents and punctuation but not plurals', () {
    expect(titleKey('  Pasta e Fagioli! '), titleKey('pasta e fagioli'));
    expect(titleKey('Crème brûlée'), 'creme brulee');
    expect(titleKey('Pasta'), isNot(titleKey('Paste')));
  });
}
