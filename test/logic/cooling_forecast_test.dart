import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/cooling_forecast.dart';
import 'package:home/logic/reading.dart';

void main() {
  final vNow = DateTime(2026, 12, 1, 22);

  /// Une pièce qui perd 0,5 °C par heure pendant [pHours] heures, un relevé tous les quarts d'heure,
  /// et finit à [pEnd] °C à l'instant [pNow].
  List<Reading> cooling({double pEnd = 19, int pHours = 6, DateTime? pLast}) {
    final vLast = pLast ?? vNow;

    return [
      for (var vStep = pHours * 4; vStep >= 0; vStep--)
        Reading(
          at: vLast.subtract(Duration(minutes: vStep * 15)),
          temp: pEnd + vStep * 0.125,
          humidity: 50,
        ),
    ];
  }

  test('la durée vient de la vitesse mesurée : 0,5 °C par heure', () {
    final vForecast = coolingForecast(cooling(), 16, vNow)!;

    expect(vForecast.minutesPerDegree, 120);
    expect(vForecast.hours, closeTo(6, 0.05));
    expect(vForecast.alreadyBelow, isFalse);
    expect(vForecast.tooLong, isFalse);
    expect(vForecast.startTemp, 19);
  });

  test('une pièce déjà sous la cible le dit, sans durée', () {
    final vForecast = coolingForecast(cooling(pEnd: 15), 16, vNow)!;

    expect(vForecast.alreadyBelow, isTrue);
    expect(vForecast.hours, 0);
  });

  test('au-delà de deux jours, la projection dit « trop long »', () {
    final vForecast = coolingForecast(cooling(pEnd: 30), 16, vNow)!;

    expect(vForecast.hours, closeTo(28, 0.5));
    expect(vForecast.tooLong, isFalse);
    expect(coolingForecast(cooling(pEnd: 45), 16, vNow)!.tooLong, isTrue);
  });

  test('pas de projection sans relevé récent ni sans baisse mesurée', () {
    expect(coolingForecast(const [], 16, vNow), isNull);
    expect(coolingForecast(cooling(), 16, vNow.add(const Duration(hours: 3))), isNull);
    final vFlat = [
      for (var vStep = 24; vStep >= 0; vStep--)
        Reading(at: vNow.subtract(Duration(minutes: vStep * 15)), temp: 20, humidity: 50),
    ];
    expect(coolingForecast(vFlat, 16, vNow), isNull);
  });

  test('les relevés de plus de trente jours ne comptent pas dans la vitesse', () {
    final vOld = cooling(pLast: vNow.subtract(const Duration(days: 40)), pEnd: 19);
    final vRecent = [
      for (var vStep = 8; vStep >= 0; vStep--)
        Reading(
          at: vNow.subtract(Duration(hours: vStep)),
          temp: 19 + vStep * 1.0,
          humidity: 50,
        ),
    ];

    final vForecast = coolingForecast([...vOld, ...vRecent], 16, vNow)!;

    // Récent : 1 °C par heure
    expect(vForecast.minutesPerDegree, 60);
    expect(vForecast.hours, closeTo(3, 0.05));
  });
}
