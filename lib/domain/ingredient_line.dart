import 'recipe_input.dart';
import 'units.dart';

/// Reads a free-text ingredient line from a web recipe, such as
/// "1 1/2 cups flour, sifted", "200g di spaghetti", "2 cloves garlic
/// (minced)" or "Salt to taste", into a structured ingredient.
///
/// Leading quantities can be decimals, fractions ("1/2", "½", "1 ½") or
/// ranges ("2-3", the first number is kept). Unit words are matched in
/// English and Italian, singular or plural. Ounces and pounds are converted
/// to grams, since the app is metric only. Text after the first comma, and
/// text in parentheses, becomes the note, and so do preparation words
/// around the name ("finely chopped onions", "cipolla tritata", "carote a
/// dadini"; see [_preparation]), so the same ingredient gets the same name
/// in every recipe. A line without a usable quantity keeps the whole text
/// as the name, with no quantity ("to taste").
IngredientInput parseIngredientLine(String line) {
  var text = line.replaceAll(RegExp(r'\s+'), ' ').trim();
  final notes = <String>[];
  text = text.replaceAllMapped(RegExp(r'\s*\(([^)]*)\)'), (m) {
    final inner = m[1]!.trim();
    if (inner.isNotEmpty) notes.add(inner);
    return '';
  }).trim();

  final leading = splitLeadingAmount(text);
  var quantity = leading.quantity;
  var unit = leading.unit;
  text = leading.rest;
  if (quantity == null) {
    // Italian sites often write "Spaghetti 320 g" or "Tuorli 6".
    final trailing = splitTrailingAmount(text);
    quantity = trailing.quantity;
    unit = trailing.unit;
    text = trailing.rest;
  }

  // Without a quantity, "to taste" is what the app shows anyway.
  text = text
      .replaceFirst(
          RegExp(r',?\s*\b(to taste|as needed|q\.?\s?b\.?|quanto basta)$',
              caseSensitive: false),
          '')
      .trim();

  final comma = text.indexOf(',');
  if (comma > 0) {
    notes.insert(0, text.substring(comma + 1).trim());
    text = text.substring(0, comma).trim();
  }
  final (bare, preparation) = _splitPreparation(text);
  if (preparation != null) {
    text = bare;
    notes.insert(0, preparation);
  }
  final name = text.isEmpty ? line.trim() : text;
  final note = notes.where((n) => n.isNotEmpty).join(', ');
  return IngredientInput(
    name: name,
    quantity: quantity,
    unit: unit,
    note: note.isEmpty ? null : note,
  );
}

/// Reads the amount at the start of [text], such as "500 g", "1,5 kg",
/// "1 1/2 cups", "2 spicchi d'aglio" or "3", and returns it with the rest
/// of the text as written. Unit words are matched like in
/// [parseIngredientLine], ounces and pounds become grams, and "of"/"di"
/// after the unit is dropped. Without a leading number the quantity is null
/// and the rest is the whole text.
({double? quantity, Unit? unit, String rest}) splitLeadingAmount(
    String text) {
  final number = _leadingQuantity.firstMatch(text);
  final quantity = number == null ? null : _parseQuantity(number[1]!);
  if (quantity == null) return (quantity: null, unit: null, rest: text);
  var rest = text.substring(number!.end).trim();
  final word = RegExp(r'^([^\s,.]+)\.?\s*').firstMatch(rest);
  final alias = word == null ? null : _unitAliases[word[1]!.toLowerCase()];
  if (alias != null) rest = rest.substring(word!.end).trim();
  // "200 g di farina", "2 cups of flour".
  rest = rest.replaceFirst(
      RegExp(r"^(of\b|di\b|d['’])\s*", caseSensitive: false), '');
  final (q, unit) = _applyUnit(quantity, alias);
  return (quantity: q, unit: unit, rest: rest);
}

/// Reads the amount at the end of [text], as in "Spaghetti 320 g",
/// "farina 500g" or "Tuorli 6", like [splitLeadingAmount]. A last word
/// that is not a unit means there is no amount ("Pizza 4 stagioni").
({double? quantity, Unit? unit, String rest}) splitTrailingAmount(
    String text) {
  final m = _trailingQuantity.firstMatch(text);
  final word = m?[3];
  final alias = word == null ? null : _unitAliases[word.toLowerCase()];
  final q = m == null || (word != null && alias == null)
      ? null
      : _parseQuantity(m[2]!);
  if (q == null) return (quantity: null, unit: null, rest: text);
  final (quantity, unit) = _applyUnit(q, alias);
  return (quantity: quantity, unit: unit, rest: m![1]!.trim());
}

/// Converts [quantity] to the unit of [alias] (ounces to grams, rounded).
(double, Unit?) _applyUnit(double quantity, (Unit, double)? alias) {
  if (alias == null) return (quantity, null);
  final (unit, factor) = alias;
  return (factor == 1 ? quantity : (quantity * factor).roundToDouble(), unit);
}

/// [name] without its preparation and size words ("Zenzero fresco" is
/// "Zenzero", "fresh ginger" is "ginger"), as written otherwise: what
/// the Cook tab groups ingredients under.
String ingredientBaseName(String name) =>
    _splitPreparation(name.replaceAll(RegExp(r'\s+'), ' ').trim()).$1;

/// Takes preparation words off the start and end of [name]: leading ones
/// as English writes them, trailing ones as Italian does (with "and"/"e"
/// between two of them, and "a dadini" style phrases). Returns the rest and
/// the words taken, in order, or a null preparation when there are none.
/// At least one word stays the name.
(String, String?) _splitPreparation(String name) {
  final words = name.split(' ');
  bool prep(int i) =>
      i >= 0 && i < words.length && _preparation.contains(words[i].toLowerCase());
  bool joiner(int i) => _joiners.contains(words[i].toLowerCase());

  var start = 0;
  while (start < words.length - 1 &&
      (prep(start) || (joiner(start) && start > 0 && prep(start + 1)))) {
    start++;
  }
  var end = words.length;
  while (end - 1 > start) {
    final last = words[end - 1].toLowerCase();
    if (prep(end - 1)) {
      end--;
    } else if (end - 2 > start &&
        words[end - 2].toLowerCase() == 'a' &&
        _cuts.contains(last)) {
      end -= 2; // "a dadini"
    } else if (joiner(end - 1) && end < words.length) {
      end--; // "sbucciata e tritata"
    } else {
      break;
    }
  }
  if (start == 0 && end == words.length) return (name, null);
  final taken = [...words.sublist(0, start), ...words.sublist(end)];
  var rest = words.sublist(start, end).join(' ');
  // "Fresh basil" becomes "Basil" with the note "fresh".
  if (start > 0 && words.first != words.first.toLowerCase()) {
    rest = rest[0].toUpperCase() + rest.substring(1);
  }
  return (rest, taken.join(' ').toLowerCase());
}

const _joiners = {'and', 'e', '&'};

/// Italian cuts, after "a": "a dadini", "a fette".
const _cuts = {
  'dadini', 'cubetti', 'fette', 'fettine', 'rondelle', 'pezzetti', //
  'pezzi', 'julienne', 'listarelle', 'spicchi', 'tocchetti',
};

/// How an ingredient is prepared or sized, not what it is. Kept out on
/// purpose: words that name another product, such as "ground" (beef),
/// "dried" (oregano), "whole" (milk), "pelati", "frozen" or "cooked".
final _preparation = {
  // English, usually before the name.
  'chopped', 'finely', 'roughly', 'coarsely', 'thinly', 'freshly', 'diced',
  'minced', 'sliced', 'grated', 'shredded', 'peeled', 'crushed', 'halved',
  'quartered', 'cubed', 'julienned', 'trimmed', 'rinsed', 'drained',
  'softened', 'melted', 'beaten', 'sifted', 'packed', 'fresh', 'large',
  'small', 'medium', 'deseeded', 'pitted', 'zested', 'organic', 'ripe',
  // Italian, usually after the name, in every gender and number.
  for (final stem in [
    'tritat', 'sminuzzat', 'affettat', 'grattugiat', 'sbucciat', 'tagliat',
    'schiacciat', 'ammorbidit', 'sbattut', 'tostat', 'mondat', 'lavat',
    'sgocciolat', 'snocciolat', 'pulit', 'fresc', 'piccol', 'medi',
  ])
    for (final ending in ['o', 'a', 'i', 'e', 'hi', 'he'])
      if (!(stem != 'fresc' && (ending == 'hi' || ending == 'he')) &&
          !(stem == 'fresc' && (ending == 'i' || ending == 'e')))
        '$stem$ending',
  'fuso', 'fusa', 'fusi', 'fuse', 'grande', 'grandi', 'finemente',
  'grossolanamente', 'sottilmente', 'bio', 'biologico', 'biologica',
  'biologici', 'biologiche', 'maturo', 'matura', 'maturi', 'mature',
};

const _fractions = {
  '½': 0.5, '⅓': 1 / 3, '⅔': 2 / 3, '¼': 0.25, '¾': 0.75, //
  '⅕': 0.2, '⅛': 0.125, '⅜': 0.375, '⅝': 0.625, '⅞': 0.875,
};

/// "1", "1.5", "1,5", "1/2", "1 1/2", "1½", "1 ½", "½", or a range of these
/// ("2-3", "2 to 3", "2–3").
final _leadingQuantity = RegExp(
  r'^((?:\d+(?:[.,]\d+)?)?\s*(?:\d+/\d+|[½⅓⅔¼¾⅕⅛⅜⅝⅞])?)'
  r'(?:\s*(?:-|–|to|a)\s*\d+(?:[.,]\d+)?(?:/\d+)?)?(?=\s|$|[a-zA-Z])',
);

/// "Spaghetti 320 g", "Tuorli 6", "Burro 1/2 cup": name, number, unit.
final _trailingQuantity = RegExp(
  r'^(.*\S)\s+(\d+(?:[.,]\d+)?(?:\s+\d+/\d+)?|\d+/\d+|[½⅓⅔¼¾⅕⅛⅜⅝⅞])'
  r'\s*([^\s\d,.]+)?\.?$',
);

double? _parseQuantity(String text) {
  text = text.trim();
  if (text.isEmpty) return null;
  var total = 0.0;
  for (final part in text.split(RegExp(r'\s+|(?=[½⅓⅔¼¾⅕⅛⅜⅝⅞])'))) {
    if (part.isEmpty) continue;
    final fraction = _fractions[part];
    if (fraction != null) {
      total += fraction;
    } else if (part.contains('/')) {
      final [a, b] = part.split('/');
      final d = int.parse(b);
      if (d == 0) return null;
      total += int.parse(a) / d;
    } else {
      total += double.parse(part.replaceAll(',', '.'));
    }
  }
  return total > 0 ? total : null;
}

const _gramsPerOunce = 28.35;
const _gramsPerPound = 453.6;

/// Unit words and how much of the unit one of them is.
final _unitAliases = <String, (Unit, double)>{
  for (final w in ['g', 'gr', 'grams', 'gram', 'grammi', 'grammo'])
    w: (Unit.g, 1),
  for (final w in ['kg', 'kilo', 'kilos', 'kilograms', 'kilogram'])
    w: (Unit.kg, 1),
  for (final w in ['ml', 'millilitres', 'milliliters', 'millilitri'])
    w: (Unit.ml, 1),
  for (final w in [
    'cl', 'centilitre', 'centilitres', 'centiliter', 'centiliters', //
    'centilitro', 'centilitri',
  ])
    w: (Unit.cl, 1),
  for (final w in [
    'dl', 'decilitre', 'decilitres', 'deciliter', 'deciliters', //
    'decilitro', 'decilitri',
  ])
    w: (Unit.dl, 1),
  for (final w in ['l', 'litre', 'litres', 'liter', 'liters', 'litro', 'litri'])
    w: (Unit.l, 1),
  for (final w in ['oz', 'ounce', 'ounces']) w: (Unit.g, _gramsPerOunce),
  for (final w in ['lb', 'lbs', 'pound', 'pounds']) w: (Unit.g, _gramsPerPound),
  for (final w in [
    'tsp', 'teaspoon', 'teaspoons', 'cucchiaino', 'cucchiaini', //
  ])
    w: (Unit.tsp, 1),
  for (final w in [
    'tbsp', 'tbs', 'tablespoon', 'tablespoons', 'cucchiaio', 'cucchiai',
  ])
    w: (Unit.tbsp, 1),
  for (final w in ['cup', 'cups', 'tazza', 'tazze']) w: (Unit.cup, 1),
  for (final w in ['pinch', 'pinches', 'pizzico', 'pizzichi'])
    w: (Unit.pinch, 1),
  for (final w in ['clove', 'cloves', 'spicchio', 'spicchi'])
    w: (Unit.clove, 1),
  for (final w in [
    'bunch', 'bunches', 'mazzo', 'mazzi', 'mazzetto', 'mazzetti', //
  ])
    w: (Unit.bunch, 1),
  for (final w in ['can', 'cans', 'tin', 'tins', 'lattina', 'lattine'])
    w: (Unit.can, 1),
  for (final w in ['pcs', 'pc', 'piece', 'pieces', 'pezzo', 'pezzi', 'pz'])
    w: (Unit.piece, 1),
};
