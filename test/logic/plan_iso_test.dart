import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house_plan.dart';
import 'package:home/logic/plan_iso.dart';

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
}
