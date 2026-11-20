import 'package:flutter_test/flutter_test.dart';
import 'package:senja/domain/units.dart';

void main() {
  test('codes round trip', () {
    for (final u in Unit.values) {
      expect(Unit.fromCode(u.code), u);
    }
    expect(Unit.fromCode('oz'), isNull);
    expect(Unit.fromCode(null), isNull);
  });

  test('compatibility', () {
    expect(Unit.g.isCompatibleWith(Unit.kg), isTrue);
    expect(Unit.ml.isCompatibleWith(Unit.l), isTrue);
    expect(Unit.g.isCompatibleWith(Unit.ml), isFalse);
    expect(Unit.tsp.isCompatibleWith(Unit.tbsp), isFalse);
    expect(Unit.tsp.isCompatibleWith(Unit.tsp), isTrue);
  });

  test('scaling rounds grams and millilitres, not small amounts', () {
    expect(scaleQuantity(320, 0.75, Unit.g), 240);
    expect(scaleQuantity(325, 0.75, Unit.g), 244);
    expect(scaleQuantity(5, 0.5, Unit.g), 2.5);
    expect(scaleQuantity(3, 0.5, null), 1.5);
    expect(scaleQuantity(1, 1.5, Unit.tbsp), 1.5);
  });
}
