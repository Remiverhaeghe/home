import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../logic/house.dart';
import '../logic/outdoor_now.dart';
import '../logic/reading.dart';
import '../logic/weather.dart';

class WeatherException implements Exception {
  const WeatherException(this.message);

  final String message;

  @override
  String toString() => 'WeatherException: $message';
}

/// Liaison avec le service météo ; remplacée par une fausse dans les tests.
abstract interface class WeatherLink {
  Future<List<Reading>> fetch(HouseLocation pLocation, {int pPastDays = 7});

  /// Prévisions horaires des [pDays] prochains jours.
  Future<List<Reading>> forecast(HouseLocation pLocation, {int pDays = 3});

  /// Conditions du moment : ciel, ressenti, vent, pluie.
  Future<OutdoorNow> conditions(HouseLocation pLocation);
}

/// HTTPS vers le seul serveur météo : l'adresse est construite par [weatherUri], qui n'accepte
/// que ce serveur, et seules les coordonnées de la maison partent.
class HttpWeatherLink implements WeatherLink {
  static const _timeout = Duration(seconds: 15);

  Future<String> _get(Uri pUri) async {
    final vClient = HttpClient()..connectionTimeout = _timeout;
    try {
      final vRequest = await vClient.getUrl(pUri).timeout(_timeout);
      final vResponse = await vRequest.close().timeout(_timeout);
      if (vResponse.statusCode != 200) {
        throw WeatherException('code ${vResponse.statusCode}');
      }

      return await vResponse.transform(utf8.decoder).join().timeout(_timeout);
    } on SocketException {
      throw const WeatherException('injoignable');
    } on HandshakeException {
      throw const WeatherException('injoignable');
    } on TimeoutException {
      throw const WeatherException('injoignable');
    } finally {
      vClient.close(force: true);
    }
  }

  @override
  Future<List<Reading>> fetch(HouseLocation pLocation, {int pPastDays = 7}) async {
    final vText = await _get(weatherUri(pLocation, pPastDays: pPastDays));
    final vReadings = parseWeather(vText, pNow: DateTime.now());
    if (vReadings.isEmpty) {
      throw const WeatherException('réponse inattendue');
    }

    return vReadings;
  }

  @override
  Future<List<Reading>> forecast(HouseLocation pLocation, {int pDays = 3}) async {
    final vText = await _get(forecastUri(pLocation, pDays: pDays));
    final vReadings = parseForecast(vText, pNow: DateTime.now());
    if (vReadings.isEmpty) {
      throw const WeatherException('réponse inattendue');
    }

    return vReadings;
  }

  @override
  Future<OutdoorNow> conditions(HouseLocation pLocation) async {
    final vNow = parseConditions(await _get(conditionsUri(pLocation)));
    if (vNow == null) {
      throw const WeatherException('réponse inattendue');
    }

    return vNow;
  }
}
