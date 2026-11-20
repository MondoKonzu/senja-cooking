enum Season {
  spring(1),
  summer(2),
  autumn(4),
  winter(8);

  const Season(this.bit);

  /// Bit used when storing a set of seasons as an integer mask.
  final int bit;

  static const allYearMask = 15;

  static int toMask(Set<Season> seasons) =>
      seasons.fold(0, (mask, s) => mask | s.bit);

  static Set<Season> fromMask(int mask) =>
      values.where((s) => mask & s.bit != 0).toSet();
}

enum Hemisphere { north, south }

/// Meteorological seasons: spring = Mar–May, summer = Jun–Aug, etc.
/// Southern hemisphere is shifted by six months.
Season seasonFor(DateTime date, {Hemisphere hemisphere = Hemisphere.north}) {
  const north = [
    Season.winter, Season.winter, // Jan, Feb
    Season.spring, Season.spring, Season.spring,
    Season.summer, Season.summer, Season.summer,
    Season.autumn, Season.autumn, Season.autumn,
    Season.winter, // Dec
  ];
  final season = north[date.month - 1];
  if (hemisphere == Hemisphere.north) return season;
  return switch (season) {
    Season.spring => Season.autumn,
    Season.summer => Season.winter,
    Season.autumn => Season.spring,
    Season.winter => Season.summer,
  };
}
