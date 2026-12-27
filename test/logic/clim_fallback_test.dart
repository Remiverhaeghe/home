import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/clim_fallback.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/probes.dart';
import 'package:home/logic/reading.dart';
import 'package:home/logic/rooms.dart';

void main() {
  final vNow = DateTime(2026, 12, 26, 12);
  final vHouse = const House()
      .withPlace('cap1', const SensorPlace(room: 'Salon', floor: 0))
      .withPlace('cap2', const SensorPlace(room: 'Salon', floor: 0))
      .withPlace('cap3', const SensorPlace(room: 'Chambre', floor: 1))
      .withPlace('clim:10.0.0.5', const SensorPlace(room: 'Salon', floor: 0))
      .withPlace('clim:10.0.0.6', const SensorPlace(room: 'Chambre', floor: 1))
      .withPlace('poele', const SensorPlace(room: 'Salon', floor: 0));

  Sensor sensor(String pName, DateTime pAt, double pTemp) => Sensor(
    name: pName,
    readings: [Reading(at: pAt, temp: pTemp, humidity: 50)],
  );

  ProbeLog probes(Map<String, (DateTime, double)> pLast) => ProbeLog({
    for (final vEntry in pLast.entries)
      vEntry.key: [ProbeReading(at: vEntry.value.$1, temp: vEntry.value.$2)],
  });

  final vOld = vNow.subtract(const Duration(days: 2));
  final vRecent = vNow.subtract(const Duration(minutes: 10));

  test('capteurs périmés : la clim de la pièce donne la température', () {
    final vResult = withClimFallback(
      pSensors: [sensor('cap1', vOld, 19), sensor('cap2', vOld, 21)],
      pProbes: probes({'clim:10.0.0.5': (vRecent, 16.5)}),
      pProbeNames: const {'clim:10.0.0.5': 'Clim salon'},
      pHouse: vHouse,
      pNow: vNow,
    );
    final vRooms = roomStatuses(vResult.sensors, vHouse);

    expect(vResult.rooms, {'salon'});
    expect(vRooms.single.temp, 16.5);
    expect(vRooms.single.humidity, 50);
    expect(vResult.sensors.single.title, 'Clim salon');
  });

  test('un capteur frais dans la pièce garde le fonctionnement normal', () {
    final vResult = withClimFallback(
      pSensors: [sensor('cap1', vOld, 19), sensor('cap2', vRecent, 21)],
      pProbes: probes({'clim:10.0.0.5': (vRecent, 16.5)}),
      pProbeNames: const {},
      pHouse: vHouse,
      pNow: vNow,
    );

    expect(vResult.rooms, isEmpty);
    expect(vResult.sensors.length, 2);
  });

  test('sans clim fraîche, les capteurs périmés restent ; la sonde du poêle ne compte jamais', () {
    final vResult = withClimFallback(
      pSensors: [sensor('cap3', vOld, 18)],
      pProbes: probes({'clim:10.0.0.6': (vOld, 20), 'poele': (vRecent, 40)}),
      pProbeNames: const {},
      pHouse: vHouse,
      pNow: vNow,
    );
    final vSalon = withClimFallback(
      pSensors: [sensor('cap1', vOld, 19)],
      pProbes: probes({'poele': (vRecent, 40)}),
      pProbeNames: const {},
      pHouse: vHouse,
      pNow: vNow,
    );

    expect(vResult.rooms, isEmpty);
    expect(vResult.sensors.single.name, 'cap3');
    expect(vSalon.rooms, isEmpty);
    expect(vSalon.sensors.single.name, 'cap1');
  });

  test('chaque pièce est jugée à part, la clim donne sa propre humidité quand elle l\'a', () {
    final vProbes = ProbeLog({
      'clim:10.0.0.6': [ProbeReading(at: vRecent, temp: 20.5, humidity: 61)],
    });
    final vResult = withClimFallback(
      pSensors: [sensor('cap1', vRecent, 21), sensor('cap3', vOld, 18)],
      pProbes: vProbes,
      pProbeNames: const {},
      pHouse: vHouse,
      pNow: vNow,
    );
    final vRooms = {for (final vRoom in roomStatuses(vResult.sensors, vHouse)) vRoom.room: vRoom};

    expect(vResult.rooms, {'chambre'});
    expect(vRooms['Salon']!.temp, 21);
    expect(vRooms['Chambre']!.temp, 20.5);
    expect(vRooms['Chambre']!.humidity, 61);
  });

  test('isFrozen : vrai au-delà de trois heures seulement', () {
    final vNow = DateTime(2026, 12, 27, 12);
    Sensor at(Duration pAge) => Sensor(
      name: 'a',
      readings: [Reading(at: vNow.subtract(pAge), temp: 20, humidity: 50)],
    );

    expect(isFrozen(at(const Duration(hours: 4)), vNow), isTrue);
    expect(isFrozen(at(const Duration(hours: 1)), vNow), isFalse);
    expect(isFrozen(const Sensor(name: 'b', readings: []), vNow), isFalse);
  });
}
