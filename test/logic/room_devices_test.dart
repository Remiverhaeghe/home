import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house_plan.dart';
import 'package:home/logic/plan_devices.dart';
import 'package:home/logic/room_devices.dart';

void main() {
  const vPlan = HousePlan(
    rooms: [
      PlanRoom(name: 'Salon', floor: 0, zones: [PlanZone(x: 0, y: 0, width: 4000, depth: 4000)]),
    ],
    devices: [
      PlacedDevice(kind: PlanDeviceKind.stove, ref: 'poele', floor: 0, x: 1000, y: 1000),
      PlacedDevice(kind: PlanDeviceKind.sensor, ref: 'a', floor: 0, x: 2000, y: 2000),
    ],
  );
  const vStove = PlanDeviceInfo(kind: PlanDeviceKind.stove, ref: 'poele', name: 'Poêle', on: true);
  const vClim = PlanDeviceInfo(
    kind: PlanDeviceKind.onecta,
    ref: 'c',
    name: 'Clim salon',
    on: false,
    room: 'Salon',
  );
  const vOther = PlanDeviceInfo(
    kind: PlanDeviceKind.clim,
    ref: 'h',
    name: 'Clim chambre',
    room: 'Chambre',
  );
  const vSensor = PlanDeviceInfo(kind: PlanDeviceKind.sensor, ref: 'a', name: 'a', room: 'Salon');

  test(
    'capteurs compris, les appareils posés passent d\'abord, puis ceux que l\'appli range dans la pièce',
    () {
      final vResult = roomDevices(vPlan, [vClim, vOther, vSensor, vStove], 'Salon');

      expect(vResult.map((pInfo) => pInfo.ref), ['poele', 'a', 'c']);
    },
  );

  test('un appareil posé et rangé dans la pièce ne compte qu\'une fois', () {
    const vPlaced = PlanDeviceInfo(
      kind: PlanDeviceKind.stove,
      ref: 'poele',
      name: 'Poêle',
      room: 'Salon',
    );

    expect(roomDevices(vPlan, [vPlaced], 'Salon'), hasLength(1));
  });

  test('une pièce sans appareil donne une liste vide', () {
    expect(roomDevices(vPlan, [vOther], 'Salon'), isEmpty);
    expect(roomDevices(const HousePlan(), [vClim], 'Salon'), hasLength(1));
  });
}
