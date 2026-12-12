import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/night_presence.dart';
import 'package:home/logic/reading.dart';

final _now = DateTime(2026, 12, 10, 12);

/// La nuit qui finit à 7 h le [pDay] : relevés toutes les 20 minutes depuis 23 h la veille.
List<Reading> _night(int pDay, {required double pTempRise, required double pHumidityRise}) => [
  for (var vStep = 0; vStep <= 24; vStep++)
    Reading(
      at: DateTime(2026, 12, pDay - 1, 23).add(Duration(minutes: 20 * vStep)),
      temp: 18 + pTempRise * vStep / 24,
      humidity: 50 + pHumidityRise * vStep / 24,
    ),
];

void main() {
  test('des nuits où la pièce gagne chaleur et humidité ressemblent à une présence', () {
    final vReadings = [
      for (final vDay in [8, 9, 10]) ..._night(vDay, pTempRise: 0.6, pHumidityRise: 6),
    ];

    final vResult = nightPresence(vReadings, _now);

    expect(vResult!.judged, 3);
    expect(vResult.likely, 3);
  });

  test('des nuits plates ne ressemblent pas à une présence', () {
    final vReadings = [
      for (final vDay in [8, 9, 10]) ..._night(vDay, pTempRise: 0, pHumidityRise: 0),
    ];

    expect(nightPresence(vReadings, _now)!.likely, 0);
  });

  test('une nuit où la pièce a été chauffée ne compte pas comme présence', () {
    final vReadings = [
      for (final vDay in [8, 9, 10]) ..._night(vDay, pTempRise: 4, pHumidityRise: 6),
    ];

    expect(nightPresence(vReadings, _now)!.likely, 0);
  });

  test('moins de trois nuits jugées ne donnent rien', () {
    final vReadings = [
      for (final vDay in [9, 10]) ..._night(vDay, pTempRise: 0.6, pHumidityRise: 6),
    ];

    expect(nightPresence(vReadings, _now), isNull);
  });
}
