import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house_plan.dart';
import 'package:home/logic/plan_devices.dart';
import 'package:home/logic/probe_gap.dart';

void main() {
  PlanDeviceInfo sensor(String pRef, double pTemp, String? pRoom) =>
      PlanDeviceInfo(kind: PlanDeviceKind.sensor, ref: pRef, name: pRef, temp: pTemp, room: pRoom);

  PlanDeviceInfo clim({bool pOn = true, double? pTemp = 24, String? pRoom = 'Salon'}) =>
      PlanDeviceInfo(
        kind: PlanDeviceKind.clim,
        ref: 'c',
        name: 'Clim salon',
        on: pOn,
        temp: pTemp,
        room: pRoom,
      );

  test('une sonde bien plus chaude que la pièce donne un écart', () {
    final vGaps = probeGaps([clim(), sensor('a', 20, 'Salon'), sensor('b', 21, 'Salon')]);

    expect(vGaps, hasLength(1));
    expect(vGaps.single.sensor, 20.5);
    expect(vGaps.single.gap, 3.5);
  });

  test('en dessous du seuil, pas d\'écart', () {
    expect(probeGaps([clim(), sensor('a', 21.5, 'Salon')]), isEmpty);
  });

  test('une sonde plus froide que la pièce compte aussi', () {
    expect(probeGaps([clim(pTemp: 16), sensor('a', 21, 'Salon')]).single.gap, -5);
  });

  test('sans pièce, sans mesure, éteinte ou sans capteur dans la pièce : rien', () {
    final vSalon = sensor('a', 18, 'Salon');

    expect(probeGaps([clim(pRoom: null), vSalon]), isEmpty);
    expect(probeGaps([clim(pTemp: null), vSalon]), isEmpty);
    expect(probeGaps([clim(pOn: false), vSalon]), isEmpty);
    expect(probeGaps([clim(), sensor('a', 18, 'Chambre')]), isEmpty);
  });

  test('le seuil se règle', () {
    expect(probeGaps([clim(), sensor('a', 22, 'Salon')], pThreshold: 2), hasLength(1));
  });
}
