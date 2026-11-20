/// Metric units, stored by [code] in the database.
///
/// Mass and volume units have a [toBase] factor so quantities can be merged
/// (e.g. 500 g + 1 kg). Units without a dimension only merge with themselves.
enum Unit {
  g('g', Dimension.mass, 1),
  kg('kg', Dimension.mass, 1000),
  ml('ml', Dimension.volume, 1),
  cl('cl', Dimension.volume, 10),
  dl('dl', Dimension.volume, 100),
  l('l', Dimension.volume, 1000),
  piece('pcs', Dimension.count, 1),
  tsp('tsp', Dimension.other, 1),
  tbsp('tbsp', Dimension.other, 1),
  cup('cup', Dimension.other, 1),
  pinch('pinch', Dimension.other, 1),
  clove('clove', Dimension.other, 1),
  bunch('bunch', Dimension.other, 1),
  can('can', Dimension.other, 1);

  const Unit(this.code, this.dimension, this.toBase);

  final String code;
  final Dimension dimension;
  final double toBase;

  static Unit? fromCode(String? code) {
    if (code == null) return null;
    for (final u in values) {
      if (u.code == code) return u;
    }
    return null;
  }

  bool isCompatibleWith(Unit other) =>
      this == other ||
      (dimension == other.dimension &&
          (dimension == Dimension.mass || dimension == Dimension.volume));
}

enum Dimension { mass, volume, count, other }

/// Scales a quantity, e.g. from 4 to 6 servings with [factor] 1.5.
/// Grams and millilitres of 10 or more are rounded to whole numbers, since
/// "243.75 g" is false precision in a kitchen.
double scaleQuantity(double quantity, double factor, Unit? unit) {
  final scaled = quantity * factor;
  final isMeasured =
      unit?.dimension == Dimension.mass || unit?.dimension == Dimension.volume;
  return isMeasured && scaled >= 10 ? scaled.roundToDouble() : scaled;
}
