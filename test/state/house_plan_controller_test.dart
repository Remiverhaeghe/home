import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/house_plan.dart';
import 'package:home/state/house_plan_controller.dart';
import 'package:home/storage/house_plan_store.dart';

void main() {
  late MemoryHousePlanStore vStore;
  late HousePlanController vController;

  setUp(() async {
    vStore = MemoryHousePlanStore();
    vController = HousePlanController(vStore);
    await vController.load(
      seed: const House(places: {'a': SensorPlace(room: 'Salon', floor: 0, area: 20)}),
    );
  });

  test('sans plan enregistré, il est tiré des pièces saisies et rien n\'est écrit', () {
    expect(vController.plan.rooms.map((pRoom) => pRoom.name), ['Salon']);
    expect(vStore.saved, isNull);
  });

  test('chaque modification s\'enregistre et prévient l\'écran', () async {
    var vNotified = 0;
    vController.addListener(() => vNotified++);

    expect(await vController.addRoom(name: 'Cuisine', floor: 0, width: 3000, depth: 3000), isNull);
    expect(vStore.saved!.roomNamed('Cuisine'), isNotNull);

    expect(await vController.renameRoom('Cuisine', 'Cuisinette'), isNull);
    expect(
      await vController.addZone('Cuisinette', zoneName: 'Coin', width: 2000, depth: 2000),
      isNull,
    );
    expect(await vController.resizeZone('Cuisinette', 1, 2500, 2000), isNull);
    await vController.renameZone('Cuisinette', 1, 'Coin repas');
    expect(vController.plan.roomNamed('Cuisinette')!.zones.last.name, 'Coin repas');
    expect(await vController.removeZone('Cuisinette', 1), isNull);

    expect(await vController.moveRoom('Cuisinette', 8000, 0), isNull);
    expect(
      await vController.placeDevice(PlanDeviceKind.clim, 'h1', floor: 0, x: 13000, y: 1000),
      isNull,
    );
    expect(vController.plan.devices.where((pDevice) => pDevice.ref == 'h1'), hasLength(1));
    await vController.removeDevice(PlanDeviceKind.clim, 'h1');
    expect(vController.plan.devices.where((pDevice) => pDevice.ref == 'h1'), isEmpty);

    await vController.removeRoom('Cuisinette');
    expect(vController.plan.roomNamed('Cuisinette'), isNull);
    expect(vNotified, greaterThan(8));
  });

  test('un refus ne change rien et n\'écrit rien', () async {
    expect(
      await vController.addRoom(name: 'Salon', floor: 0, width: 3000, depth: 3000),
      PlanProblem.duplicateName,
    );
    expect(await vController.moveRoom('Absente', 100, 0), PlanProblem.unknownRoom);
    expect(vStore.saved, isNull);
    expect(vController.plan.rooms, hasLength(1));
  });

  test(
    'un plan enregistré passe avant les pièces saisies, et on peut repartir de celles-ci',
    () async {
      await vController.addRoom(name: 'Cuisine', floor: 0, width: 3000, depth: 3000);
      final vReload = HousePlanController(vStore);
      await vReload.load(seed: const House());

      expect(vReload.plan.rooms.map((pRoom) => pRoom.name), ['Salon', 'Cuisine']);

      await vReload.resetFrom(const House(places: {'z': SensorPlace(room: 'Bureau', floor: 1)}));
      expect(vReload.plan.rooms.map((pRoom) => pRoom.name), ['Bureau']);
      expect(vStore.saved!.rooms.single.name, 'Bureau');
    },
  );
}
