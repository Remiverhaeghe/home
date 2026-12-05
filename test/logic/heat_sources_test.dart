import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/heat_field.dart';
import 'package:home/logic/heat_sources.dart';
import 'package:home/logic/house_plan.dart';
import 'package:home/logic/plan_devices.dart';

void main() {
  const vPlan = HousePlan(
    rooms: [
      PlanRoom(name: 'Salon', floor: 0, zones: [PlanZone(x: 0, y: 0, width: 6000, depth: 4000)]),
      PlanRoom(name: 'Étage', floor: 1, zones: [PlanZone(x: 0, y: 0, width: 4000, depth: 4000)]),
    ],
    devices: [
      PlacedDevice(kind: PlanDeviceKind.stove, ref: 'poele', floor: 0, x: 5000, y: 3000),
      PlacedDevice(kind: PlanDeviceKind.clim, ref: 'clim', floor: 0, x: 1000, y: 1000),
      PlacedDevice(kind: PlanDeviceKind.onecta, ref: 'cloud', floor: 0, x: 2000, y: 1000),
      PlacedDevice(kind: PlanDeviceKind.sensor, ref: 'a', floor: 0, x: 3000, y: 2000),
      PlacedDevice(kind: PlanDeviceKind.clim, ref: 'haut', floor: 1, x: 1000, y: 1000),
    ],
  );
  const vTemps = {'Salon': 18.0, 'Étage': 18.0};

  PlanDeviceInfo info(
    PlanDeviceKind pKind,
    String pRef, {
    bool? on = true,
    double? target,
  }) => PlanDeviceInfo(kind: pKind, ref: pRef, name: pRef, on: on, target: target);

  List<HeatSource> sources(List<PlanDeviceInfo> pInfos, {int floor = 0}) =>
      heatSourcesOf(plan: vPlan, floor: floor, infos: pInfos, roomTemps: vTemps);

  test('un poêle allumé est un foyer à sa place', () {
    final vResult = sources([info(PlanDeviceKind.stove, 'poele')]);

    expect(vResult, hasLength(1));
    expect((vResult.single.x, vResult.single.y), (5000, 3000));
    expect(vResult.single.boost, stoveHeatBoost);
    expect(vResult.single.radius, stoveHeatRadius);
  });

  test('un poêle éteint ou d\'état inconnu ne chauffe pas', () {
    expect(sources([info(PlanDeviceKind.stove, 'poele', on: false)]), isEmpty);
    expect(sources([info(PlanDeviceKind.stove, 'poele', on: null)]), isEmpty);
    expect(sources(const []), isEmpty);
  });

  test('une clim qui vise plus chaud ajoute une bosse proportionnée à l\'écart', () {
    final vResult = sources([info(PlanDeviceKind.clim, 'clim', target: 20)]);

    expect(vResult.single.boost, closeTo(1.2, 0.001));
    expect(vResult.single.radius, climHeatRadius);
  });

  test('l\'écart est plafonné, dans les deux sens', () {
    final vWarm = sources([info(PlanDeviceKind.clim, 'clim', target: 30)]);
    final vCool = sources([info(PlanDeviceKind.onecta, 'cloud', target: 5)]);

    expect(vWarm.single.boost, climHeatLimit);
    expect(vCool.single.boost, -climHeatLimit);
  });

  test('une clim qui vise la température de la pièce, ou sans consigne, est ignorée', () {
    expect(sources([info(PlanDeviceKind.clim, 'clim', target: 18.2)]), isEmpty);
    expect(sources([info(PlanDeviceKind.clim, 'clim')]), isEmpty);
  });

  test('une clim dont la pièce n\'a pas de température est ignorée', () {
    final vResult = heatSourcesOf(
      plan: vPlan,
      floor: 0,
      infos: [info(PlanDeviceKind.clim, 'clim', target: 22)],
      roomTemps: const {},
    );

    expect(vResult, isEmpty);
  });

  test('chaque étage ne compte que ses appareils, et un capteur n\'est jamais un foyer', () {
    final vInfos = [
      info(PlanDeviceKind.clim, 'haut', target: 22),
      info(PlanDeviceKind.clim, 'clim', target: 22),
      info(PlanDeviceKind.sensor, 'a', on: null),
    ];

    expect(sources(vInfos), hasLength(1));
    expect(sources(vInfos, floor: 1), hasLength(1));
  });
}
