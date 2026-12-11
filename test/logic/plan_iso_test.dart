import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house_plan.dart';
import 'package:home/logic/plan_iso.dart';
import 'package:home/logic/plan_items.dart';

void main() {
  const vPlan = HousePlan(
    rooms: [
      PlanRoom(name: 'Salon', floor: 0, zones: [PlanZone(x: 0, y: 0, width: 4000, depth: 3000)]),
      PlanRoom(name: 'Chambre', floor: 1, zones: [PlanZone(x: 0, y: 0, width: 3000, depth: 3000)]),
    ],
  );

  test('un point au-dessus du sol monte à l\'écran, un point plus loin descend', () {
    expect(isoProject(0, 0).u, 0);
    expect(isoProject(1000, 0).u, greaterThan(0));
    expect(isoProject(0, 1000).u, lessThan(0));
    expect(isoProject(1000, 1000).v, 1000);
    expect(isoProject(0, 0, 900).v, -900);
  });

  test('l\'étage le plus haut est en haut de la vue, séparé du suivant', () {
    final vLayout = isoLayout(vPlan);

    expect(vLayout.floors.map((pFloor) => pFloor.floor), [1, 0]);
    final vUpper = vLayout.floorAt(1)!;
    final vLower = vLayout.floorAt(0)!;
    expect(vLower.minV - vUpper.maxV, closeTo(isoGap, 1e-6));
    expect(vLayout.width, greaterThan(0));
    expect(vLayout.height, greaterThan(0));
    expect(vLayout.floorAt(5), isNull);
    expect(vLayout.isEmpty, isFalse);
  });

  test('toucher le sol d\'une pièce la retrouve, hors des pièces rien', () {
    final vLayout = isoLayout(vPlan);
    final vSalon = vLayout.floorAt(0)!;
    final vChambre = vLayout.floorAt(1)!;
    final vInSalon = vLayout.point(vSalon, 2000, 1500);
    final vInChambre = vLayout.point(vChambre, 1500, 1500);

    expect(isoRoomAt(vPlan, vLayout, vInSalon.u, vInSalon.v)?.name, 'Salon');
    expect(isoRoomAt(vPlan, vLayout, vInChambre.u, vInChambre.v)?.name, 'Chambre');
    expect(isoRoomAt(vPlan, vLayout, vLayout.maxU + 100, vLayout.maxV + 100), isNull);
  });

  test('un plan vide donne une vue vide', () {
    expect(isoLayout(const HousePlan()).isEmpty, isTrue);
  });

  group('meubles en isométrique', () {
    const vTable = PlanItem(
      id: 't',
      kind: PlanItemKind.rectTable,
      floor: 0,
      x: 2000,
      y: 1500,
      width: 1600,
      depth: 800,
    );

    test('l\'emprise suit la rotation', () {
      final vFlat = isoItemBox(vTable);
      expect((vFlat.left, vFlat.top, vFlat.right, vFlat.bottom), (1200, 1100, 2800, 1900));
      final vTurned = isoItemBox(vTable.copyWith(rotation: 90));
      expect((vTurned.left, vTurned.top, vTurned.right, vTurned.bottom), (1600, 700, 2400, 2300));
    });

    test('les meubles restent sous les murs dessinés', () {
      for (final vKind in PlanItemKind.values) {
        expect(isoItemHeight(vKind), lessThan(isoWall));
      }
      expect(isoItemHeight(PlanItemKind.shelf), greaterThan(isoItemHeight(PlanItemKind.chair)));
    });

    test('une fenêtre se dessine plus haut qu\'une porte et suit le sens du mur', () {
      const vWindow = PlanItem(
        id: 'w',
        kind: PlanItemKind.window,
        floor: 0,
        x: 2000,
        y: 0,
        width: 1200,
        depth: planOpeningDepth,
      );
      final vHorizontal = isoOpeningSpan(vWindow);
      expect((vHorizontal.x0, vHorizontal.x1), (1400, 2600));
      expect(vHorizontal.y0, vHorizontal.y1);
      expect(vHorizontal.bottom, greaterThan(0));
      final vVertical = isoOpeningSpan(vWindow.copyWith(rotation: 90));
      expect(vVertical.x0, vVertical.x1);
      expect(vVertical.y1, greaterThan(vVertical.y0));
      const vDoorItem = PlanItem(
        id: 'd',
        kind: PlanItemKind.door,
        floor: 0,
        x: 2000,
        y: 0,
        width: 900,
        depth: planOpeningDepth,
      );
      final vDoor = isoOpeningSpan(vDoorItem);
      expect(vDoor.bottom, 0);
    });
  });
}
