import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/weather.dart';

void main() {
  const vHouse = HouseLocation(label: 'Maison', latitude: 48.8566, longitude: 2.3522);

  test('la demande de prévisions ne porte que les coordonnées et le nombre de jours', () {
    final vUri = forecastUri(vHouse);

    expect(vUri.host, weatherHost);
    expect(vUri.queryParameters['forecast_days'], '3');
    expect(vUri.queryParameters['past_days'], '0');
    expect(vUri.queryParameters['latitude'], '48.8566');
    expect(vUri.queryParameters.keys, containsAll(['latitude', 'longitude', 'hourly']));
    expect(vUri.queryParameters.keys, isNot(contains('label')));
  });

  test('seules les heures à partir de maintenant sont gardées, les valeurs manquantes ignorées', () {
    const vJson =
        '{"hourly":{"time":["2026-12-10T10:00","2026-12-10T11:00","2026-12-10T12:00","2026-12-10T13:00"],'
        '"temperature_2m":[3.0,4.0,null,6.0],"relative_humidity_2m":[80,75,70,65]}}';

    final vReadings = parseForecast(vJson, pNow: DateTime(2026, 12, 10, 11, 30));

    expect(vReadings.map((pReading) => pReading.temp), [4.0, 6.0]);
  });

  test('une réponse inattendue donne une liste vide', () {
    expect(parseForecast('pas du json', pNow: DateTime(2026, 12, 10)), isEmpty);
    expect(parseForecast('{"hourly":{}}', pNow: DateTime(2026, 12, 10)), isEmpty);
  });
}
