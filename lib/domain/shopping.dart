import 'ingredient_line.dart';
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

/// Reads a typed entry with the amount before or after the name: "500 g
/// flour", "flour 500 g", "farina 500g", "2 spicchi aglio", "eggs 6" or
/// "basil". Units are read in English and Italian, as words or codes
/// ([splitLeadingAmount], [splitTrailingAmount]); a separator between name
/// and amount ("flour: 500 g", "flour - 500 g") is dropped. The name is
/// empty when only an amount was typed.
({String name, double? quantity, Unit? unit}) parseShoppingEntry(
    String text) {
  text = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  final leading = splitLeadingAmount(text);
  if (leading.quantity != null) {
    return (
      name: _cleanName(leading.rest),
      quantity: leading.quantity,
      unit: leading.unit,
    );
  }
  final trailing = splitTrailingAmount(text);
  return (
    name: _cleanName(trailing.rest),
    quantity: trailing.quantity,
    unit: trailing.unit,
  );
}

String _cleanName(String name) =>
    name.replaceAll(RegExp(r'^[\s:,\-–]+|[\s:,\-–]+$'), '');
