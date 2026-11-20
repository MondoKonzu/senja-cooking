import 'package:flutter_test/flutter_test.dart';
import 'package:senja/domain/season.dart';

void main() {
  test('northern hemisphere meteorological seasons', () {
    expect(seasonFor(DateTime(2026, 1, 15)), Season.winter);
    expect(seasonFor(DateTime(2026, 3, 1)), Season.spring);
    expect(seasonFor(DateTime(2026, 7, 31)), Season.summer);
    expect(seasonFor(DateTime(2026, 10, 23)), Season.autumn);
    expect(seasonFor(DateTime(2026, 12, 1)), Season.winter);
  });

  test('southern hemisphere is shifted', () {
    expect(seasonFor(DateTime(2026, 1, 15), hemisphere: Hemisphere.south),
        Season.summer);
    expect(seasonFor(DateTime(2026, 10, 23), hemisphere: Hemisphere.south),
        Season.spring);
  });

  test('mask round trip', () {
    final seasons = {Season.spring, Season.autumn};
    expect(Season.fromMask(Season.toMask(seasons)), seasons);
    expect(Season.fromMask(Season.allYearMask), Season.values.toSet());
    expect(Season.fromMask(0), isEmpty);
  });
}
