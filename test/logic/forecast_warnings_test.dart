import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/forecast_warnings.dart';
import 'package:home/logic/outdoor_now.dart';

DayForecast _day({double? pMin, double? pSnow}) =>
    DayForecast(date: DateTime(2026, 12, 6), sky: SkyKind.clear, tempMin: pMin, snowCm: pSnow);

void main() {
  test('sans prévision, rien n\'est annoncé', () {
    expect(forecastWarnings(const []), isEmpty);
  });

  test('un minimum à 0 °C ou moins annonce le gel', () {
    final vWarnings = forecastWarnings([_day(pMin: -2.5)]);

    expect(vWarnings.single.kind, ForecastWarningKind.frost);
    expect(vWarnings.single.value, -2.5);
    expect(forecastWarnings([_day(pMin: 0)]).single.kind, ForecastWarningKind.frost);
    expect(forecastWarnings([_day(pMin: 0.1)]), isEmpty);
  });

  test('la neige s\'annonce à partir d\'un demi-centimètre', () {
    expect(forecastWarnings([_day(pSnow: 0.4)]), isEmpty);
    expect(forecastWarnings([_day(pSnow: 2)]).single.kind, ForecastWarningKind.snow);
  });

  test('gel et neige ensemble : le gel d\'abord, et seul demain compte', () {
    final vWarnings = forecastWarnings([_day(pMin: -1, pSnow: 3), _day(pMin: -8, pSnow: 9)]);

    expect(vWarnings.map((pWarning) => pWarning.kind), [
      ForecastWarningKind.frost,
      ForecastWarningKind.snow,
    ]);
    expect(vWarnings.first.value, -1);
  });
}
