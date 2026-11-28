import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/alert_history.dart';
import 'package:home/logic/alerts.dart';
import 'package:home/logic/device_alerts.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/pellet_runs.dart';
import 'package:home/logic/reading.dart';

Reading at(DateTime pNow, int pMinutesAgo, double pTemp, {double pHumidity = 50}) => Reading(
  at: pNow.subtract(Duration(minutes: pMinutesAgo)),
  temp: pTemp,
  humidity: pHumidity,
);

void main() {
  final vNow = DateTime(2026, 12, 7, 12);

  group('fenêtre ouverte', () {
    test('une chute de 2 °C en 20 minutes est repérée', () {
      expect(isDroppingFast([at(vNow, 15, 20.5), at(vNow, 0, 18)]), isTrue);
    });

    test('une baisse lente, trop courte ou un seul relevé ne comptent pas', () {
      expect(isDroppingFast([at(vNow, 40, 21), at(vNow, 0, 18)]), isFalse);
      expect(isDroppingFast([at(vNow, 15, 19), at(vNow, 0, 18)]), isFalse);
      expect(isDroppingFast([at(vNow, 3, 21), at(vNow, 0, 18)]), isFalse);
      expect(isDroppingFast([at(vNow, 0, 18)]), isFalse);
    });

    test('l\'alerte est signalée pour une pièce, pas pour un capteur dehors', () {
      final vSensors = [
        Sensor(name: 'Salon', readings: [at(vNow, 15, 21), at(vNow, 0, 18)]),
      ];

      expect(evaluateAlerts(vSensors, vNow).map((pA) => pA.kind), contains(AlertKind.window));
      expect(
        evaluateAlerts(vSensors, vNow, pOutdoor: const {'Salon'}).map((pA) => pA.kind),
        isNot(contains(AlertKind.window)),
      );
    });
  });

  group('seuils par pièce', () {
    final vSensors = [
      Sensor(name: 'Cave', readings: [at(vNow, 0, 7, pHumidity: 65)]),
      Sensor(name: 'Salon', readings: [at(vNow, 0, 7, pHumidity: 65)]),
    ];

    test('un seuil propre remplace le seuil général pour ce capteur seulement', () {
      final vAlerts = evaluateAlerts(
        vSensors,
        vNow,
        pLimits: const {'Cave': SensorLimits(frost: 8, humidity: 60)},
      );

      expect(vAlerts.map((pA) => pA.key), unorderedEquals(['Cave|frost', 'Cave|humidity']));
    });

    test('sans seuil propre, le général s\'applique', () {
      expect(evaluateAlerts(vSensors, vNow), isEmpty);
    });

    test('les seuils se rangent dans la maison et se relisent', () {
      final vHouse = const House().withPlace(
        'Cave',
        const SensorPlace(room: 'Cave', frostAt: 8, humidityAt: 60),
      );

      final vBack = parseHouse(houseJson(vHouse));

      expect(vBack.placeOf('Cave').frostAt, 8);
      expect(vBack.placeOf('Cave').humidityAt, 60);
      expect(sensorLimits(vBack)['Cave']!.humidity, 60);
      expect(sensorLimits(vBack).containsKey('Salon'), isFalse);
    });

    test('un seuil hors bornes est refusé, la virgule acceptée', () {
      expect(parseFrostAt('3,5'), 3.5);
      expect(parseFrostAt('20'), isNull);
      expect(parseFrostAt(''), isNull);
      expect(parseHumidityAt('50'), isNull);
      expect(parseHumidityAt('62'), 62);
    });
  });

  group('appareils', () {
    final vCold = [
      for (var vMin = 120; vMin >= 0; vMin -= 20) at(vNow, vMin, 18 + (vMin == 0 ? 0.1 : 0)),
    ];
    final vWarming = [
      for (var vMin = 120; vMin >= 0; vMin -= 20) at(vNow, vMin, 18 + (120 - vMin) / 60),
    ];

    DeviceStatus device({
      bool pStove = false,
      bool pOn = true,
      double pHours = 3,
      bool pReachable = true,
      List<Reading>? pReadings,
    }) => DeviceStatus(
      name: 'Salon',
      isStove: pStove,
      on: pOn,
      todayHours: pHours,
      reachable: pReachable,
      roomReadings: pReadings ?? vCold,
    );

    test('en marche depuis des heures et la pièce ne bouge pas : sans effet', () {
      expect(deviceAlerts([device()], vNow).map((pA) => pA.kind), [AlertKind.acNoEffect]);
      expect(deviceAlerts([device(pStove: true)], vNow).map((pA) => pA.kind), [
        AlertKind.stoveNoEffect,
      ]);
    });

    test('pièce qui se réchauffe, appareil éteint ou marche récente : rien', () {
      expect(deviceAlerts([device(pReadings: vWarming)], vNow), isEmpty);
      expect(deviceAlerts([device(pOn: false)], vNow), isEmpty);
      expect(deviceAlerts([device(pHours: 1)], vNow), isEmpty);
    });

    test('sans assez de relevés pour couvrir la durée, on ne conclut pas', () {
      expect(
        deviceAlerts([
          device(pReadings: [at(vNow, 0, 18)]),
        ], vNow),
        isEmpty,
      );
      expect(
        deviceAlerts([
          device(pReadings: [at(vNow, 30, 18), at(vNow, 0, 18)]),
        ], vNow),
        isEmpty,
      );
      expect(deviceAlerts([device(pReadings: const [])], vNow), isEmpty);
    });

    test('une clim qui ne répond pas est injoignable, pas « sans effet »', () {
      expect(deviceAlerts([device(pReachable: false)], vNow).map((pA) => pA.kind), [
        AlertKind.acUnreachable,
      ]);
    });

    test('le stock bas est signalé', () {
      final vLow = PelletRuns(
        minutesByDay: const {'2026-12-01': 600, '2026-12-02': 600, '2026-12-03': 600},
        kgPerHour: 1,
        bagKg: 15,
        stockBags: 1,
        stockAt: DateTime(2026, 12, 1),
      );

      expect(stockAlert(vLow, vNow), isNotNull);
      expect(stockAlert(const PelletRuns(), vNow), isNull);
    });
  });

  group('historique', () {
    final vEntries = [
      AlertEntry(
        at: vNow.subtract(const Duration(days: 10)),
        sensorName: 'A',
        kind: AlertKind.frost,
      ),
      AlertEntry(
        at: vNow.subtract(const Duration(days: 2)),
        sensorName: 'A',
        kind: AlertKind.frost,
      ),
      AlertEntry(
        at: vNow.subtract(const Duration(days: 1)),
        sensorName: 'B',
        kind: AlertKind.humidity,
      ),
      AlertEntry(
        at: vNow.subtract(const Duration(hours: 5)),
        sensorName: 'B',
        kind: AlertKind.humidity,
      ),
    ];

    test('le résumé compte la dernière semaine par sorte', () {
      expect(weeklyAlertCounts(vEntries, vNow), {AlertKind.frost: 1, AlertKind.humidity: 2});
    });

    test('le CSV garde les colonnes, même avec un point-virgule dans le nom', () {
      final vCsv = alertHistoryCsv([
        AlertEntry(
          at: DateTime(2026, 12, 7, 9, 5),
          sensorName: 'Cave; nord',
          kind: AlertKind.frost,
        ),
      ]);

      expect(vCsv, 'date;capteur;type\n2026-12-07 09:05;Cave, nord;frost\n');
    });
  });
}
