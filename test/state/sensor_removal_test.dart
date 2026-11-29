import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/reading.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/label_store.dart';
import 'package:home/storage/sensor_store.dart';

void main() {
  Sensor sensor(String pName) => Sensor(
    name: pName,
    readings: [Reading(at: DateTime(2026, 11, 1), temp: 20, humidity: 50)],
  );

  test('retirer un capteur le sort de la liste, du fichier et des noms donnés', () async {
    final vStore = MemorySensorStore([sensor('a'), sensor('b')]);
    final vLabels = MemoryLabelStore({'a': 'Salon', 'b': 'Cave'});
    final vController = SensorsController(vStore, vLabels);
    await vController.load();
    var vNotified = 0;
    vController.addListener(() => vNotified++);

    expect(await vController.removeSensor('a'), isTrue);

    expect(vController.sensors.map((pSensor) => pSensor.name), ['b']);
    expect(vStore.saved.map((pSensor) => pSensor.name), ['b']);
    expect(vLabels.saved, {'b': 'Cave'});
    expect(vNotified, 1);
  });

  test('un capteur inconnu ne change rien', () async {
    final vStore = MemorySensorStore([sensor('a')]);
    final vController = SensorsController(vStore);
    await vController.load();

    expect(await vController.removeSensor('z'), isFalse);
    expect(vStore.saved, hasLength(1));
  });

  test('un décalage se range sans toucher au reste de l\'emplacement, et zéro le retire', () {
    const vPlace = SensorPlace(room: 'Salon', floor: 1, spot: SensorSpot.high, frostAt: 3);

    final vShifted = vPlace.withOffset(0.6);

    expect(vShifted.offset, 0.6);
    expect(vShifted.room, 'Salon');
    expect(vShifted.floor, 1);
    expect(vShifted.spot, SensorSpot.high);
    expect(vShifted.frostAt, 3);
    expect(vShifted.withOffset(0).offset, isNull);
    expect(vShifted.withOffset(null).offset, isNull);
  });

  test('réparer retire les relevés douteux de tous les capteurs et enregistre', () async {
    final vNow = DateTime(2026, 11, 29, 12);
    final vStore = MemorySensorStore([
      Sensor(
        name: 'a',
        readings: [
          Reading(at: vNow.subtract(const Duration(hours: 1)), temp: 20, humidity: 50),
          Reading(at: vNow.subtract(const Duration(hours: 2)), temp: 300, humidity: 50),
        ],
      ),
      sensor('b'),
    ]);
    final vController = SensorsController(vStore);
    await vController.load();
    var vNotified = 0;
    vController.addListener(() => vNotified++);

    expect(await vController.repairReadings(vNow), 1);

    expect(vController.sensors.first.readings, hasLength(1));
    expect(vStore.saved.first.readings, hasLength(1));
    expect(vNotified, 1);
  });

  test('réparer sans rien de douteux n\'écrit ni ne notifie', () async {
    final vStore = MemorySensorStore([sensor('a')]);
    final vController = SensorsController(vStore);
    await vController.load();
    var vNotified = 0;
    vController.addListener(() => vNotified++);

    expect(await vController.repairReadings(DateTime(2026, 11, 29)), 0);

    expect(vNotified, 0);
  });
}
