import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/probes.dart';
import 'package:home/logic/reading.dart';
import 'package:home/logic/readings_csv.dart';
import 'package:home/logic/room_spots.dart';

Sensor sensorAt(String pName, double pTemp, DateTime pAt) => Sensor(
  name: pName,
  readings: [Reading(at: pAt, temp: pTemp, humidity: 50)],
);

void main() {
  final vNow = DateTime(2026, 12, 7, 20);

  group('humidité des sondes', () {
    test('elle est gardée quand l\'appareil la donne, relue du fichier, absente sinon', () {
      final vLog = const ProbeLog()
          .record('clim:h', vNow, 21, pHumidity: 48)
          .record('poele', vNow, 24);

      final vBack = parseProbeLog(probeLogJson(vLog));

      expect(vBack.lastOf('clim:h')!.humidity, 48);
      expect(vBack.lastOf('poele')!.humidity, isNull);
    });

    test('un ancien fichier à deux colonnes se relit toujours', () {
      final vBack = parseProbeLog('{"poele":[["2026-12-07T20:00:00.000",22.5]]}');

      expect(vBack.lastOf('poele')!.temp, 22.5);
    });

    test('le CSV d\'une sonde laisse l\'humidité vide quand elle manque', () {
      final vLog = const ProbeLog()
          .record('clim:h', vNow, 21, pHumidity: 48)
          .record('clim:h', vNow.add(const Duration(minutes: 10)), 21.4);

      expect(
        probeReadingsCsv(vLog.of('clim:h')),
        'date;temperature_c;humidite_pct\n'
        '2026-12-07 20:00;21,0;48,0\n'
        '2026-12-07 20:10;21,4;\n',
      );
    });
  });

  group('décalage de mesure', () {
    test('seuls les nombres non nuls dans les bornes sont gardés, la virgule passe', () {
      expect(parseOffset('-0,5'), -0.5);
      expect(parseOffset(' 1.2 '), 1.2);
      expect(parseOffset(''), isNull);
      expect(parseOffset('abc'), isNull);
      expect(parseOffset('0'), isNull);
      expect(parseOffset('11'), isNull);
    });

    test('il survit à l\'enregistrement et corrige la mesure de la pièce', () {
      final vHouse = const House().withPlace(
        'Salon',
        const SensorPlace(room: 'Salon', offset: -0.5),
      );
      final vBack = parseHouse(houseJson(vHouse));
      expect(vBack.placeOf('Salon').offset, -0.5);

      final vRooms = roomSpots(
        pSensors: [sensorAt('Salon', 20, vNow), sensorAt('Hall', 22, vNow)],
        pProbes: const ProbeLog(),
        pProbeNames: const {},
        pHouse: vBack.withPlace('Hall', const SensorPlace(room: 'Salon')),
        pNow: vNow,
      );

      expect(vRooms.single.temps.map((pT) => pT.temp), [19.5, 22]);
    });
  });

  group('lecture de la pièce', () {
    final vHouse = const House()
        .withPlace('A', const SensorPlace(room: 'Salon', spot: SensorSpot.floor))
        .withPlace('B', const SensorPlace(room: 'Salon', spot: SensorSpot.body))
        .withPlace('poele', const SensorPlace(room: 'Salon', spot: SensorSpot.heat));

    test('la moyenne laisse de côté la source de chaleur', () {
      final vRoom = roomSpots(
        pSensors: [sensorAt('A', 19, vNow), sensorAt('B', 21, vNow)],
        pProbes: const ProbeLog().record('poele', vNow, 30),
        pProbeNames: const {'poele': 'Poêle'},
        pHouse: vHouse,
        pNow: vNow,
      ).single;

      expect(vRoom.mean, 20);
    });

    test('sans mesure hors source de chaleur, pas de moyenne', () {
      const vRoom = RoomSpots(
        room: 'Salon',
        temps: [SpotTemp(source: 'Poêle', temp: 30, at: DateTime(2026), spot: SensorSpot.heat)],
      );

      expect(vRoom.mean, isNull);
    });

    test('une mesure isolée trop chaude ou trop froide fait douter de son emplacement', () {
      final vRoom = roomSpots(
        pSensors: [sensorAt('A', 15, vNow), sensorAt('B', 19, vNow), sensorAt('C', 23, vNow)],
        pProbes: const ProbeLog(),
        pProbeNames: const {},
        pHouse: vHouse
            .withPlace('A', const SensorPlace(room: 'Salon'))
            .withPlace('C', const SensorPlace(room: 'Salon')),
        pNow: vNow,
      ).single;

      final vHints = vRoom.misplaced;

      expect(vHints.map((pH) => (pH.source, pH.tooWarm)), [('C', true), ('A', false)]);
    });

    test('un petit écart ou seulement deux mesures ne disent rien', () {
      final vRoom = roomSpots(
        pSensors: [sensorAt('A', 19, vNow), sensorAt('B', 24, vNow)],
        pProbes: const ProbeLog(),
        pProbeNames: const {},
        pHouse: vHouse,
        pNow: vNow,
      ).single;

      expect(vRoom.misplaced, isEmpty);
    });
  });

  group('stratification sur 24 h', () {
    final vHouse = const House()
        .withPlace('Bas', const SensorPlace(room: 'Salon', spot: SensorSpot.floor))
        .withPlace('Haut', const SensorPlace(room: 'Salon', spot: SensorSpot.high));

    Sensor series(String pName, List<double> pTemps) => Sensor(
      name: pName,
      readings: [
        for (final (vIndex, vTemp) in pTemps.indexed)
          Reading(
            at: vNow.subtract(Duration(hours: vIndex * 3)),
            temp: vTemp,
            humidity: 50,
          ),
      ],
    );

    test('l\'écart moyen entre le haut et le bas déclenche le conseil à partir de 2 °C', () {
      final vResult = stratifications(
        pSensors: [
          series('Bas', [18, 18, 18]),
          series('Haut', [21, 21, 21]),
        ],
        pProbes: const ProbeLog(),
        pProbeNames: const {},
        pHouse: vHouse,
        pNow: vNow,
      ).single;

      expect(vResult.delta, 3);
      expect(vResult.advice, isTrue);
    });

    test('les relevés de plus de 24 h et les pièces sans haut ou bas sont ignorés', () {
      final vOld = Sensor(
        name: 'Haut',
        readings: [Reading(at: vNow.subtract(const Duration(hours: 30)), temp: 25, humidity: 50)],
      );

      expect(
        stratifications(
          pSensors: [
            series('Bas', [18]),
            series('Haut', [19]),
            vOld,
          ],
          pProbes: const ProbeLog(),
          pProbeNames: const {},
          pHouse: vHouse,
          pNow: vNow,
        ).single.advice,
        isFalse,
      );
      expect(
        stratifications(
          pSensors: [
            series('Bas', [18]),
          ],
          pProbes: const ProbeLog(),
          pProbeNames: const {},
          pHouse: vHouse,
          pNow: vNow,
        ),
        isEmpty,
      );
    });
  });
}
