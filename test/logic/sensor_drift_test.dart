import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/alerts.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/reading.dart';
import 'package:home/logic/sensor_drift.dart';

void main() {
  final vNow = DateTime(2026, 11, 29, 12);

  /// Un relevé par heure sur [pDays] jours ; le décalage de [pOffsetAfter] commence [pAfterDays]
  /// jours avant maintenant.
  Sensor sensor(
    String pName, {
    double pBase = 20,
    double pOffsetAfter = 0,
    double pAfterDays = 3,
    double pHumidity = 50,
    int pDays = 8,
    Duration pShift = Duration.zero,
  }) {
    final vFrom = vNow.subtract(Duration(days: pDays));
    final vCut = vNow.subtract(Duration(hours: (pAfterDays * 24).round()));
    final vReadings = <Reading>[];
    for (var vAt = vFrom; !vAt.isAfter(vNow); vAt = vAt.add(const Duration(hours: 1))) {
      final vShifted = vAt.add(pShift);
      vReadings.add(
        Reading(
          at: vShifted,
          temp: pBase + (vAt.isAfter(vCut) ? pOffsetAfter : 0),
          humidity: pHumidity,
        ),
      );
    }

    return Sensor(name: pName, readings: vReadings);
  }

  const vRooms = {'A': 'salon', 'B': 'salon', 'C': 'cuisine'};

  test('deux capteurs qui restent d\'accord ne dérivent pas', () {
    expect(sensorDrifts([sensor('A'), sensor('B', pBase: 21)], vRooms, vNow), isEmpty);
  });

  test('un capteur dont l\'écart grandit est signalé avec son voisin', () {
    final vDrifts = sensorDrifts([sensor('A'), sensor('B', pOffsetAfter: 1.6)], vRooms, vNow);

    expect(vDrifts, hasLength(1));
    expect(vDrifts.single.sensorName, 'B');
    expect(vDrifts.single.otherName, 'A');
    expect(vDrifts.single.change, closeTo(1.6, 0.05));
    expect(vDrifts.single.humidity, isFalse);
  });

  test('une humidité qui s\'écarte de plus de huit points est signalée', () {
    final vB = sensor('B', pHumidity: 60);
    final vShifted = Sensor(
      name: 'B',
      readings: [
        for (final vReading in vB.readings)
          Reading(
            at: vReading.at,
            temp: vReading.temp,
            humidity: vReading.at.isAfter(vNow.subtract(const Duration(days: 3))) ? 72 : 60,
          ),
      ],
    );

    final vDrifts = sensorDrifts([sensor('A'), vShifted], vRooms, vNow);

    expect(vDrifts.single.humidity, isTrue);
    expect(vDrifts.single.change, closeTo(12, 0.3));
  });

  test('pas de verdict sans assez de relevés ni sans voisin ni entre pièces', () {
    expect(
      sensorDrifts([sensor('A', pDays: 1), sensor('B', pOffsetAfter: 3, pDays: 1)], vRooms, vNow),
      isEmpty,
    );
    expect(sensorDrifts([sensor('A'), sensor('C', pOffsetAfter: 3)], vRooms, vNow), isEmpty);
    expect(sensorDrifts([sensor('A', pOffsetAfter: 3)], vRooms, vNow), isEmpty);
    expect(sensorDrifts([sensor('A'), sensor('B', pOffsetAfter: 3)], const {}, vNow), isEmpty);
  });

  test('des relevés trop éloignés dans le temps ne font pas de paire', () {
    final vA = sensor('A');
    final vB = sensor('B', pOffsetAfter: 3, pShift: const Duration(minutes: 30));

    expect(sensorDrifts([vA, vB], vRooms, vNow), isEmpty);
  });

  test('l\'écart moyen entre deux capteurs se mesure sur la période donnée', () {
    final vGap = meanGap(
      sensor('B', pBase: 22).readings,
      sensor('A').readings,
      vNow.subtract(const Duration(days: 2)),
      vNow,
      pHumidity: false,
    );

    expect(vGap, closeTo(2, 0.001));
    expect(
      meanGap(const [], sensor('A').readings, vNow, vNow, pHumidity: false),
      isNull,
    );
  });

  test('les pièces des capteurs laissent de côté dehors et sans pièce', () {
    const vHouse = House(
      places: {
        'A': SensorPlace(room: ' Salon '),
        'B': SensorPlace(room: 'Jardin', outdoor: true),
        'C': SensorPlace(),
      },
    );

    expect(sensorRooms(vHouse), {'A': 'salon'});
  });

  test('l\'alerte de dérive est donnée pour le capteur qui s\'écarte, au niveau information', () {
    final vSensors = [sensor('A'), sensor('B', pOffsetAfter: 1.6)];

    final vAlerts = evaluateAlerts(vSensors, vNow, pRooms: vRooms);

    expect(vAlerts.map((pAlert) => pAlert.key), contains('B|drift'));
    expect(vAlerts.where((pAlert) => pAlert.kind == AlertKind.drift), hasLength(1));
    expect(defaultAlertLevel(AlertKind.drift), AlertLevel.info);
    expect(
      alertSummary([const SensorAlert(sensorName: 'B', kind: AlertKind.drift)]),
      'Dérive : B',
    );
    expect(evaluateAlerts(vSensors, vNow).any((pAlert) => pAlert.kind == AlertKind.drift), isFalse);
  });

  test('un capteur muet ne dérive pas', () {
    final vOld = vNow.subtract(const Duration(hours: 5));
    final vMute = Sensor(
      name: 'B',
      readings: [
        for (final vReading in sensor('B', pOffsetAfter: 1.6).readings)
          if (!vReading.at.isAfter(vOld)) vReading,
      ],
    );

    final vAlerts = evaluateAlerts([sensor('A'), vMute], vNow, pRooms: vRooms);

    expect(vAlerts.any((pAlert) => pAlert.kind == AlertKind.drift), isFalse);
  });
}
