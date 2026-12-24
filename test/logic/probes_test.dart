import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/probes.dart';
import 'package:home/logic/reading.dart';
import 'package:home/logic/room_spots.dart';

void main() {
  final vNow = DateTime(2026, 12, 7, 20);

  group('journal des sondes', () {
    test('un relevé trop proche du précédent est ignoré', () {
      var vLog = const ProbeLog().record('poele', vNow, 20);
      final vSame = vLog.record('poele', vNow.add(const Duration(minutes: 2)), 21);

      expect(identical(vSame, vLog), isTrue);
      vLog = vLog.record('poele', vNow.add(const Duration(minutes: 6)), 21);
      expect(vLog.of('poele').map((pR) => pR.temp), [20, 21]);
      expect(vLog.lastOf('absente'), isNull);
    });

    test('seuls les derniers relevés sont gardés', () {
      var vLog = const ProbeLog();
      for (var vStep = 0; vStep < probeKeep + 10; vStep++) {
        vLog = vLog.record('poele', vNow.add(Duration(minutes: vStep * 6)), vStep.toDouble());
      }

      expect(vLog.of('poele'), hasLength(probeKeep));
      expect(vLog.of('poele').first.temp, 10);
    });

    test('le fichier se relit, une entrée abîmée est ignorée', () {
      final vLog = const ProbeLog().record(acProbeId('192.168.1.20'), vNow, 21.5);

      final vBack = parseProbeLog(probeLogJson(vLog));
      expect(vBack.lastOf('clim:192.168.1.20')!.temp, 21.5);
      expect(vBack.lastOf('clim:192.168.1.20')!.at, vNow);

      final vBad = parseProbeLog('{"poele":[["pas une date",20],["2026-12-07T20:00:00",21],[1]]}');
      expect(vBad.of('poele').map((pR) => pR.temp), [21]);
      expect(parseProbeLog('n\'importe quoi').series, isEmpty);
    });
  });

  group('position dans la pièce', () {
    test('la position est rangée dans maison.json et relue', () {
      final vHouse = const House().withPlace(
        'poele',
        const SensorPlace(room: 'Salon', floor: 0, spot: SensorSpot.heat),
      );

      expect(parseHouse(houseJson(vHouse)).placeOf('poele').spot, SensorSpot.heat);
      expect(
        parseHouse(
          '{"version":1,"places":{"A":{"room":"Salon","spot":"inconnue"}}}',
        ).placeOf('A').spot,
        isNull,
      );
    });

    test('dehors, pas de position ; une position seule suffit à garder l\'emplacement', () {
      final vOutdoor = const House().withPlace(
        'A',
        const SensorPlace(outdoor: true, spot: SensorSpot.high),
      );
      expect(vOutdoor.placeOf('A').spot, isNull);
      expect(const SensorPlace(spot: SensorSpot.floor).isEmpty, isFalse);
    });
  });

  group('écarts dans une pièce', () {
    const vHouse = House(
      places: {
        'Salon': SensorPlace(room: 'Salon', floor: 0, spot: SensorSpot.body),
        'poele': SensorPlace(room: 'Salon', floor: 0, spot: SensorSpot.heat),
        'clim:h': SensorPlace(room: 'Salon', floor: 0, spot: SensorSpot.high),
        'Cave': SensorPlace(room: 'Cave', floor: -1),
      },
    );

    Sensor sensor(String pName, double pTemp, [DateTime? pAt]) => Sensor(
      name: pName,
      readings: [Reading(at: pAt ?? vNow, temp: pTemp, humidity: 50)],
    );

    test('capteurs et sondes d\'une même pièce, du plus froid au plus chaud', () {
      final vLog = const ProbeLog().record('poele', vNow, 24).record('clim:h', vNow, 22.5);

      final vRooms = roomSpots(
        pSensors: [sensor('Salon', 19.5), sensor('Cave', 12)],
        pProbes: vLog,
        pProbeNames: const {'poele': 'Poêle', 'clim:h': 'Clim salon'},
        pHouse: vHouse,
        pNow: vNow,
      );

      expect(vRooms, hasLength(1));
      expect(vRooms.single.room, 'Salon');
      expect(vRooms.single.temps.map((pT) => pT.source), ['Salon', 'Clim salon', 'Poêle']);
      expect(vRooms.single.spread, 4.5);
      expect(vRooms.single.warmest.spot, SensorSpot.heat);
    });

    test('une mesure de plus de deux heures ne compte pas, une pièce seule non plus', () {
      final vLog = const ProbeLog().record('poele', vNow.subtract(const Duration(hours: 3)), 24);

      final vRooms = roomSpots(
        pSensors: [sensor('Salon', 19.5)],
        pProbes: vLog,
        pProbeNames: const {'poele': 'Poêle'},
        pHouse: vHouse,
        pNow: vNow,
      );

      expect(vRooms, isEmpty);
    });
  });

  group('écart de la sonde d\'une clim', () {
    final vBase = DateTime(2026, 12, 7, 8);

    List<ProbeReading> series(double Function(int) pTemp, {int pCount = 6, int pStep = 10}) => [
      for (var vIndex = 0; vIndex < pCount; vIndex++)
        ProbeReading(
          at: vBase.add(Duration(minutes: vIndex * pStep)),
          temp: pTemp(vIndex),
        ),
    ];

    test('la médiane des écarts, insensible à une valeur isolée', () {
      final vProbe = series((pIndex) => pIndex == 2 ? 30 : 21);
      final vSensor = series((_) => 18);

      expect(probeOffset(vProbe, vSensor), 3);
    });

    test('moins de cinq paires proches : pas d\'écart', () {
      expect(probeOffset(series((_) => 21, pCount: 4), series((_) => 18)), isNull);
    });

    test('des mesures trop éloignées ne se rapprochent pas', () {
      final vFar = [
        for (var vIndex = 0; vIndex < 8; vIndex++)
          ProbeReading(at: vBase.add(Duration(hours: 5 + vIndex)), temp: 18),
      ];

      expect(probeOffset(series((_) => 21), vFar), isNull);
    });

    test('nombre pair de paires : moyenne des deux du milieu', () {
      final vProbe = series((pIndex) => 20.0 + pIndex, pCount: 6);
      final vSensor = series((_) => 18);

      expect(probeOffset(vProbe, vSensor), 4.5);
    });
  });

  test('la fraîcheur d\'une sonde suit 3 h et 12 h', () {
    final vNow = DateTime(2026, 12, 24, 12);
    ProbeReading at(Duration pAgo) => ProbeReading(at: vNow.subtract(pAgo), temp: 20);

    expect(probeFreshness(null, vNow), ProbeFreshness.none);
    expect(probeFreshness(at(const Duration(hours: 1)), vNow), ProbeFreshness.fresh);
    expect(probeFreshness(at(probeStaleAfter), vNow), ProbeFreshness.stale);
    expect(probeFreshness(at(probeSilentAfter), vNow), ProbeFreshness.silent);
  });
}
