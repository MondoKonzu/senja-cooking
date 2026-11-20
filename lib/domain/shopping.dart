import 'units.dart';

/// An amount on the shopping list. A null [quantity] means "some", and a
/// null [unit] a plain count.
typedef Amount = ({double? quantity, Unit? unit});

/// Combines two amounts of the same ingredient, or returns null when they
/// can't be added up (e.g. 2 tbsp and 100 g):
/// - an amount without quantity merges with anything, keeping the other;
/// - plain counts merge with counts and pieces;
/// - masses (g, kg) and volumes (ml, cl, dl, l) are summed, shown in the
///   larger of the two units once the total reaches one of it, unless both
///   used the same unit;
/// - any other unit only merges with itself.
Amount? mergeAmounts(Amount a, Amount b) {
  final (qa, qb) = (a.quantity, b.quantity);
  if (qa == null) return b;
  if (qb == null) return a;
  final (ua, ub) = (a.unit, b.unit);
  if (_isCount(ua) && _isCount(ub)) return (quantity: qa + qb, unit: ua ?? ub);
  if (ua == null || ub == null || !ua.isCompatibleWith(ub)) return null;
  if (ua == ub) return (quantity: qa + qb, unit: ua);
  final base = qa * ua.toBase + qb * ub.toBase;
  final small = ua.toBase < ub.toBase ? ua : ub;
  final large = ua.toBase < ub.toBase ? ub : ua;
  return base >= large.toBase
      ? (quantity: base / large.toBase, unit: large)
      : (quantity: base / small.toBase, unit: small);
}

bool _isCount(Unit? u) => u == null || u == Unit.piece;

/// Reads a typed entry such as "500 g flour", "2 eggs", "1,5kg potatoes"
/// or "basil": an optional leading number, an optional unit code, then the
/// name. The name is empty when only an amount was typed.
({String name, double? quantity, Unit? unit}) parseShoppingEntry(
    String text) {
  text = text.trim();
  final m = RegExp(r'^(\d+(?:[.,]\d+)?)\s*(.*)$').firstMatch(text);
  if (m == null) return (name: text, quantity: null, unit: null);
  final quantity = double.parse(m[1]!.replaceAll(',', '.'));
  var rest = m[2]!.trim();
  final word = RegExp(r'^(\S+)\s*(.*)$').firstMatch(rest);
  Unit? unit;
  if (word != null) {
    unit = Unit.fromCode(word[1]!.toLowerCase());
    if (unit != null) rest = word[2]!.trim();
  }
  return (name: rest, quantity: quantity, unit: unit);
}
