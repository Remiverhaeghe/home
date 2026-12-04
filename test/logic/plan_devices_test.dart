import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house_plan.dart';
import 'package:home/logic/plan_devices.dart';

void main() {
  test(
    'la température d\'une pièce est la moyenne de ses capteurs, une pièce sans mesure est absente',
    () {
      var vPlan = const HousePlan(
        rooms: [
          PlanRoom(
            name: 'Salon',
            floor: 0,
            zones: [PlanZone(x: 0, y: 0, width: 4000, depth: 4000)],
          ),
          PlanRoom(
            name: 'Cave',
            floor: 0,
            zones: [PlanZone(x: 5000, y: 0, width: 3000, depth: 3000)],
          ),
        ],
      );
      for (final vPoint in [('a', 1000), ('b', 2000), ('c', 3000)]) {
        vPlan = placeDeviceOn(
          vPlan,
          PlanDeviceKind.sensor,
          vPoint.$1,
          floor: 0,
          x: vPoint.$2,
          y: 1000,
        ).$1;
      }
      vPlan = placeDeviceOn(vPlan, PlanDeviceKind.clim, 'd', floor: 0, x: 1000, y: 2000).$1;
      vPlan = placeDeviceOn(vPlan, PlanDeviceKind.sensor, 'e', floor: 0, x: 6000, y: 1000).$1;
      const vInfos = [
        PlanDeviceInfo(kind: PlanDeviceKind.sensor, ref: 'a', name: 'A', temp: 20, humidity: 40),
        PlanDeviceInfo(kind: PlanDeviceKind.sensor, ref: 'b', name: 'B', temp: 22, humidity: 50),
        PlanDeviceInfo(kind: PlanDeviceKind.sensor, ref: 'c', name: 'C'),
        PlanDeviceInfo(kind: PlanDeviceKind.clim, ref: 'd', name: 'D', temp: 30),
      ];

      expect(roomTemperatures(vPlan, vInfos), {'Salon': 21});
      expect(roomHumidities(vPlan, vInfos), {'Salon': 45});
    },
  );

  test(
    'les appareils rangés dans une pièce se retrouvent, à la casse près, sans les déjà posés',
    () {
      const vInfos = [
        PlanDeviceInfo(kind: PlanDeviceKind.sensor, ref: 'a', name: 'A', room: 'Salon'),
        PlanDeviceInfo(kind: PlanDeviceKind.sensor, ref: 'b', name: 'B', room: ' salon '),
        PlanDeviceInfo(kind: PlanDeviceKind.sensor, ref: 'c', name: 'C', room: 'Cuisine'),
        PlanDeviceInfo(kind: PlanDeviceKind.clim, ref: 'd', name: 'D'),
      ];
      final vPlan = placeDeviceOn(
        const HousePlan(
          rooms: [
            PlanRoom(
              name: 'Salon',
              floor: 0,
              zones: [PlanZone(x: 0, y: 0, width: 4000, depth: 4000)],
            ),
          ],
        ),
        PlanDeviceKind.sensor,
        'a',
        floor: 0,
        x: 1000,
        y: 1000,
      ).$1;

      expect(unplacedFor(vPlan, vInfos, 'Salon').map((pInfo) => pInfo.ref), ['b']);
      expect(unplacedFor(vPlan, vInfos, 'Garage'), isEmpty);
    },
  );

  groupTests();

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

void groupTests() {
  const vInfos = [
    PlanDeviceInfo(kind: PlanDeviceKind.sensor, ref: 'a', name: 'Capteur', temp: 20),
    PlanDeviceInfo(kind: PlanDeviceKind.clim, ref: '1', name: 'Clim 1', on: true, target: 21),
    PlanDeviceInfo(kind: PlanDeviceKind.onecta, ref: '2', name: 'Clim 2', on: false, target: 22.5),
    PlanDeviceInfo(kind: PlanDeviceKind.clim, ref: '3', name: 'Clim inconnue'),
    PlanDeviceInfo(kind: PlanDeviceKind.stove, ref: 'poele', name: 'Poêle', on: true, target: 20),
    PlanDeviceInfo(kind: PlanDeviceKind.relay, ref: 'Velux', name: 'Velux'),
  ];

  test('un groupe ne règle que les clims dont l\'état est connu', () {
    expect(climsOf(vInfos).map((pInfo) => pInfo.ref), ['1', '2']);
  });

  test('tout éteindre vise ce qui fonctionne, poêle compris, jamais un relais', () {
    expect(runningHeaters(vInfos).map((pInfo) => pInfo.ref), ['1', 'poele']);
  });

  test('la consigne commune est la moyenne des clims, au demi-degré', () {
    expect(averageTarget(vInfos), 22);
    expect(averageTarget(const []), isNull);
    expect(averageTarget([vInfos.first]), isNull);
  });
}
