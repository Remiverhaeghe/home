import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house_plan.dart';
import 'package:home/logic/plan_devices.dart';
import 'package:home/logic/plan_sketch.dart';
import 'package:home/logic/room_ceiling.dart';

void main() {
  PlanDeviceInfo clim(String pName, String pRef, {PlanDeviceKind pKind = PlanDeviceKind.clim}) =>
      PlanDeviceInfo(kind: pKind, ref: pRef, name: pName);

  test('le croquis donne les sept pièces, sans chevauchement et à la grille', () {
    final vPlan = sketchPlan(const HousePlan(), const []).plan;

    expect(vPlan.rooms.map((pRoom) => pRoom.name), [
      'Séjour',
      'Pièce à nommer',
      'Bureau',
      'Chambre 1',
      'Couloir',
      'Salle de bains',
      'Chambre 2',
    ]);
    expect(vPlan.roomNamed('Séjour')!.zones.map((pZone) => pZone.name), [
      'Cuisine',
      'Salle à manger',
      'Salon',
    ]);
    final vZones = [for (final vRoom in vPlan.rooms) ...vRoom.zones];
    for (var vA = 0; vA < vZones.length; vA++) {
      expect(vZones[vA].x % planGrid, 0);
      expect(validSide(vZones[vA].width) && validSide(vZones[vA].depth), isTrue);
      for (var vB = vA + 1; vB < vZones.length; vB++) {
        expect(vZones[vA].overlaps(vZones[vB]), isFalse, reason: '$vA contre $vB');
      }
    }
  });

  test('les clims reconnues par leur nom se posent dans la bonne pièce', () {
    final vResult = sketchPlan(const HousePlan(), [
      clim('Salon canapé', '192.168.1.20'),
      clim('Escalier', '192.168.1.21'),
      clim('Bureau', 'cle-bureau', pKind: PlanDeviceKind.onecta),
      clim('Chambre 1', '192.168.1.23'),
      clim('Chambre 2', '192.168.1.24'),
      clim('Clim 1', '192.168.1.25'),
      clim('Clim 2', '192.168.1.26'),
      const PlanDeviceInfo(kind: PlanDeviceKind.stove, ref: 'poele', name: 'Poêle'),
    ]);
    final vPlan = vResult.plan;
    String? roomOfRef(PlanDeviceKind pKind, String pRef) =>
        vPlan.roomOf(vPlan.deviceOf(pKind, pRef)!)?.name;

    expect(vResult.missing, isEmpty);
    expect(vResult.placed, 8);
    expect(roomOfRef(PlanDeviceKind.clim, '192.168.1.20'), 'Séjour');
    expect(vPlan.zoneOf(vPlan.deviceOf(PlanDeviceKind.clim, '192.168.1.20')!)!.name, 'Salon');
    expect(
      vPlan.zoneOf(vPlan.deviceOf(PlanDeviceKind.clim, '192.168.1.21')!)!.name,
      'Salle à manger',
    );
    expect(roomOfRef(PlanDeviceKind.onecta, 'cle-bureau'), 'Bureau');
    expect(roomOfRef(PlanDeviceKind.clim, '192.168.1.23'), 'Chambre 1');
    expect(roomOfRef(PlanDeviceKind.clim, '192.168.1.24'), 'Chambre 2');
    expect(vPlan.zoneOf(vPlan.deviceOf(PlanDeviceKind.clim, '192.168.1.25')!)!.name, 'Cuisine');
    expect(vPlan.zoneOf(vPlan.deviceOf(PlanDeviceKind.clim, '192.168.1.26')!)!.name, 'Cuisine');
    expect(vPlan.zoneOf(vPlan.deviceOf(PlanDeviceKind.stove, 'poele')!)!.name, 'Salon');
  });

  test('un appareil sans nom reconnu reste à placer à la main, sans être posé deux fois', () {
    final vResult = sketchPlan(const HousePlan(), [
      clim('Salon canapé', '192.168.1.20'),
      clim('Canapé de gauche', '192.168.1.99'),
      clim('Garage', '192.168.1.50'),
    ]);

    expect(vResult.plan.devices.map((pDevice) => pDevice.ref), ['192.168.1.20']);
    expect(vResult.missing, contains('Clim bureau'));
    expect(vResult.missing, contains('Poêle'));
    expect(vResult.missing, isNot(contains('Clim salon canapé')));
  });

  test('une pièce du même nom garde ses scènes et son plafond', () {
    const vCeiling = RoomCeiling(high: 5000);
    final vOld = HousePlan(
      rooms: [
        PlanRoom(
          name: 'Bureau',
          floor: 0,
          zones: const [PlanZone(x: 0, y: 0, width: 3000, depth: 3000)],
          ceiling: vCeiling,
        ),
        const PlanRoom(
          name: 'Autre',
          floor: 0,
          zones: [PlanZone(x: 5000, y: 0, width: 3000, depth: 3000)],
        ),
      ],
    );

    final vPlan = sketchPlan(vOld, const []).plan;

    expect(vPlan.roomNamed('Bureau')!.ceiling, same(vCeiling));
    expect(vPlan.roomNamed('Autre'), isNull);
  });
}
