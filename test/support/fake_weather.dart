import 'package:home/logic/house.dart';
import 'package:home/logic/outdoor_now.dart';
import 'package:home/logic/reading.dart';
import 'package:home/net/weather_link.dart';

/// Service météo de test : des relevés à volonté, le nombre d'appels et une panne à volonté.
class FakeWeatherLink implements WeatherLink {
  FakeWeatherLink([List<Reading>? readings, List<Reading>? forecast])
    : readings = readings ?? [],
      forecastReadings = forecast ?? [];

  List<Reading> readings;
  List<Reading> forecastReadings;
  OutdoorNow? conditionsNow;
  var conditionsCalls = 0;
  var forecastCalls = 0;
  var fail = false;
  var calls = 0;
  int? lastPastDays;

  @override
  Future<List<Reading>> fetch(HouseLocation pLocation, {int pPastDays = 7}) async {
    calls++;
    lastPastDays = pPastDays;
    if (fail) {
      throw const WeatherException('injoignable');
    }

    return readings;
  }

  @override
  Future<List<Reading>> forecast(HouseLocation pLocation, {int pDays = 3}) async {
    forecastCalls++;
    if (fail) {
      throw const WeatherException('injoignable');
    }

    return forecastReadings;
  }

  @override
  Future<OutdoorNow> conditions(HouseLocation pLocation) async {
    conditionsCalls++;
    final vNow = conditionsNow;
    if (fail || vNow == null) {
      throw const WeatherException('injoignable');
    }

    return vNow;
  }
}
