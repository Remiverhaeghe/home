import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house_plan.dart';
import 'package:home/logic/plan_devices.dart';

void main() {
  const vSalon = PlanRoom(
    name: 'Salon',
    floor: 0,
    zones: [PlanZone(x: 0, y: 0, width: 4000, depth: 4000)],
  );
  const vInfos = [
    PlanDeviceInfo(kind: PlanDeviceKind.sensor, ref: 'a', name: 'Salon'),
    PlanDeviceInfo(kind: PlanDeviceKind.clim, ref: '192.168.1.20', name: 'Clim', on: true),
  ];

  test('les appareils déjà posés ne sont plus proposés', () {
    final vPlan = placeDeviceOn(
      const HousePlan(rooms: [vSalon]),
      PlanDeviceKind.sensor,
      'a',
      floor: 0,
      x: 1000,
      y: 1000,
    ).$1;

    expect(unplacedDevices(vPlan, vInfos).map((pInfo) => pInfo.ref), ['192.168.1.20']);
    expect(unplacedDevices(const HousePlan(), vInfos), hasLength(2));
  });

  test('un appareil posé retrouve sa description, ou null si la source a disparu', () {
    const vDevice = PlacedDevice(
      kind: PlanDeviceKind.clim,
      ref: '192.168.1.20',
      floor: 0,
      x: 0,
      y: 0,
    );
    const vGone = PlacedDevice(kind: PlanDeviceKind.stove, ref: 'poele', floor: 0, x: 0, y: 0);

    expect(infoOf(vInfos, vDevice)?.name, 'Clim');
    expect(infoOf(vInfos, vGone), isNull);
  });
}
