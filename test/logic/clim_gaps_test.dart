import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/clim_gaps.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/probes.dart';
import 'package:home/logic/reading.dart';

void main() {
  final vStart = DateTime(2026, 12, 24, 12);
  Reading own(int pHours) =>
      Reading(at: vStart.add(Duration(hours: pHours)), temp: 20, humidity: 50);
  ProbeReading probe(int pHours, double pTemp) => ProbeReading(
    at: vStart.add(Duration(hours: pHours)),
    temp: pTemp,
  );

  test('la clim ne comble que les trous du capteur', () {
    final vKept = climInGaps(
      [own(0), own(1), own(10)],
      [probe(0, 18), probe(5, 17), probe(9, 16.5), probe(10, 16)],
    );

    expect(vKept.map((pReading) => pReading.temp), [17, 16.5]);
  });

  test('sans relevé du capteur, tout est un trou', () {
    expect(climInGaps(const [], [probe(1, 17), probe(2, 18)]), hasLength(2));
  });

  test('sans relevé de clim, rien n\'est comblé', () {
    expect(climInGaps([own(0)], const []), isEmpty);
  });

  test('roomClimReadings prend la clim de la pièce, pas le poêle ni une autre pièce', () {
    const vHouse = House(
      places: {
        'a': SensorPlace(room: 'Salon', floor: 0),
        'clim:1': SensorPlace(room: 'salon', floor: 0),
        'clim:2': SensorPlace(room: 'Chambre', floor: 1),
        'poele': SensorPlace(room: 'Salon', floor: 0),
      },
    );
    final vLog = ProbeLog({
      'clim:1': [probe(0, 17)],
      'clim:2': [probe(0, 15), probe(1, 15)],
      'poele': [probe(0, 30), probe(1, 30), probe(2, 30)],
    });

    expect(roomClimReadings(vHouse, vLog, 'a').single.temp, 17);
    expect(roomClimReadings(vHouse, vLog, 'inconnu'), isEmpty);
  });
}
