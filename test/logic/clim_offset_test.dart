import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/clim_offset.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/probes.dart';
import 'package:home/logic/reading.dart';

final _now = DateTime(2026, 12, 3, 12);

/// Relevés toutes les 10 minutes sur [pHours] heures, à la température [pTemp].
List<Reading> _readings(double pTemp, {int pHours = 6}) => [
  for (var vStep = 0; vStep < pHours * 6; vStep++)
    Reading(
      at: _now.subtract(Duration(minutes: vStep * 10)),
      temp: pTemp,
      humidity: 50,
    ),
].reversed.toList();

ProbeLog _probeAt(String pId, double pTemp, {int pHours = 6}) {
  var vLog = const ProbeLog();
  for (final vReading in _readings(pTemp, pHours: pHours)) {
    vLog = vLog.record(pId, vReading.at, vReading.temp);
  }

  return vLog;
}

void main() {
  const vId = 'onecta:d/c';
  final vHouse = const House()
      .withPlace(vId, const SensorPlace(room: 'Salon'))
      .withPlace('S1', const SensorPlace(room: 'Salon'));

  test('une clim qui lit plus chaud que le capteur de la pièce est repérée', () {
    final vOffsets = climOffsets(
      pSensors: [Sensor(name: 'S1', readings: _readings(20))],
      pProbes: _probeAt(vId, 22.5),
      pProbeNames: const {vId: 'Salon canapé'},
      pHouse: vHouse,
      pNow: _now,
    );

    expect(vOffsets, hasLength(1));
    expect(vOffsets.single.room, 'Salon');
    expect(vOffsets.single.gap, closeTo(2.5, 0.01));
  });

  test('une clim sans pièce ou sans capteur dans sa pièce est ignorée', () {
    final vSensors = [Sensor(name: 'S1', readings: _readings(20))];
    final vProbes = _probeAt(vId, 22);

    expect(
      climOffsets(
        pSensors: vSensors,
        pProbes: vProbes,
        pProbeNames: const {vId: 'Salon canapé'},
        pHouse: const House(),
        pNow: _now,
      ),
      isEmpty,
    );
    expect(
      climOffsets(
        pSensors: vSensors,
        pProbes: vProbes,
        pProbeNames: const {vId: 'Salon canapé'},
        pHouse: const House().withPlace(vId, const SensorPlace(room: 'Salon')),
        pNow: _now,
      ),
      isEmpty,
    );
  });

  test('un capteur près d\'une source de chaleur ne compte pas', () {
    final vHot = const House()
        .withPlace(vId, const SensorPlace(room: 'Salon'))
        .withPlace('S1', const SensorPlace(room: 'Salon', spot: SensorSpot.heat));

    expect(
      climOffsets(
        pSensors: [Sensor(name: 'S1', readings: _readings(20))],
        pProbes: _probeAt(vId, 22),
        pProbeNames: const {vId: 'Salon canapé'},
        pHouse: vHot,
        pNow: _now,
      ),
      isEmpty,
    );
  });

  test('trop peu de relevés : aucun écart annoncé', () {
    expect(
      climOffsets(
        pSensors: [Sensor(name: 'S1', readings: _readings(20, pHours: 1))],
        pProbes: _probeAt(vId, 22, pHours: 1),
        pProbeNames: const {vId: 'Salon canapé'},
        pHouse: vHouse,
        pNow: _now,
      ),
      isEmpty,
    );
  });

  test('le décalage donné au capteur est retiré de l\'écart', () {
    final vShifted = const House()
        .withPlace(vId, const SensorPlace(room: 'Salon'))
        .withPlace('S1', const SensorPlace(room: 'Salon', offset: 1));
    final vOffsets = climOffsets(
      pSensors: [Sensor(name: 'S1', readings: _readings(20))],
      pProbes: _probeAt(vId, 22),
      pProbeNames: const {vId: 'Salon canapé'},
      pHouse: vShifted,
      pNow: _now,
    );

    expect(vOffsets.single.gap, closeTo(1, 0.01));
  });
}
