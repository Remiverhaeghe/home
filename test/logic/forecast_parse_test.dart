import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/reading.dart';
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

  group('fichier de prévisions rangé', () {
    final vFetched = DateTime(2026, 12, 7, 18);
    final vReadings = [Reading(at: DateTime(2026, 12, 8, 3), temp: -2.5, humidity: 88)];

    test('il se relit tel quel quand il est récent', () {
      final vBack = parseForecastFile(
        forecastFileJson(vReadings, vFetched),
        vFetched.add(const Duration(hours: 2)),
      );

      expect(vBack.single.temp, -2.5);
      expect(vBack.single.at, DateTime(2026, 12, 8, 3));
    });

    test('trop vieux, il est ignoré', () {
      final vOld = vFetched.add(forecastMaxAge + const Duration(minutes: 1));

      expect(parseForecastFile(forecastFileJson(vReadings, vFetched), vOld), isEmpty);
    });

    test('abîmé ou d\'une autre version, il est ignoré', () {
      expect(parseForecastFile('pas du json', vFetched), isEmpty);
      expect(parseForecastFile('{"version":2}', vFetched), isEmpty);
      expect(parseForecastFile('{"version":1,"readings":[]}', vFetched), isEmpty);
    });
  });
}
