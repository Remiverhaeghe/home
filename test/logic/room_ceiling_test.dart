import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house_plan.dart';
import 'package:home/logic/room_ceiling.dart';

void main() {
  const vRoom = PlanRoom(
    name: 'Chambre',
    floor: 1,
    zones: [PlanZone(x: 1000, y: 2000, width: 4000, depth: 3000)],
  );
  const vPlan = HousePlan(rooms: [vRoom]);

  group('hauteur sous plafond', () {
    test('un plafond plat a la même hauteur partout', () {
      const vFlat = RoomCeiling(high: 2.5);

      expect(vFlat.isSloped, isFalse);
      expect(vFlat.heightAt(vRoom, 1000, 2000), 2.5);
      expect(vFlat.heightAt(vRoom, 5000, 5000), 2.5);
    });

    test('un rampant descend vers son mur bas, dans les quatre sens', () {
      const vLeft = RoomCeiling(high: 2.5, low: 1, lowSide: CeilingSide.left);
      const vRight = RoomCeiling(high: 2.5, low: 1, lowSide: CeilingSide.right);
      const vTop = RoomCeiling(high: 2.5, low: 1, lowSide: CeilingSide.top);
      const vBottom = RoomCeiling(high: 2.5, low: 1, lowSide: CeilingSide.bottom);

      expect(vLeft.isSloped, isTrue);
      expect(vLeft.heightAt(vRoom, 1000, 3500), closeTo(1, 1e-9));
      expect(vLeft.heightAt(vRoom, 5000, 3500), closeTo(2.5, 1e-9));
      expect(vLeft.heightAt(vRoom, 3000, 3500), closeTo(1.75, 1e-9));
      expect(vRight.heightAt(vRoom, 5000, 3500), closeTo(1, 1e-9));
      expect(vRight.heightAt(vRoom, 1000, 3500), closeTo(2.5, 1e-9));
      expect(vTop.heightAt(vRoom, 3000, 2000), closeTo(1, 1e-9));
      expect(vTop.heightAt(vRoom, 3000, 5000), closeTo(2.5, 1e-9));
      expect(vBottom.heightAt(vRoom, 3000, 5000), closeTo(1, 1e-9));
      expect(vBottom.heightAt(vRoom, 3000, 2000), closeTo(2.5, 1e-9));
    });

    test('hors de la pièce, la hauteur reste dans les bornes du rampant', () {
      const vLeft = RoomCeiling(high: 2.5, low: 1, lowSide: CeilingSide.left);

      expect(vLeft.heightAt(vRoom, -9000, 0), closeTo(1, 1e-9));
      expect(vLeft.heightAt(vRoom, 99000, 0), closeTo(2.5, 1e-9));
    });

    test('un « rampant » qui ne descend pas ou sans mur bas est plat', () {
      expect(const RoomCeiling(high: 2.5, low: 2.5, lowSide: CeilingSide.left).isSloped, isFalse);
      expect(const RoomCeiling(high: 2.5, low: 1).isSloped, isFalse);
      expect(const RoomCeiling(high: 2.5, lowSide: CeilingSide.left).isSloped, isFalse);
    });
  });

  group('normalisation et saisie', () {
    test('une hauteur hors bornes est refusée, un rampant qui ne descend pas devient plat', () {
      expect(normalizedCeiling(const RoomCeiling(high: 0.1)), isNull);
      expect(normalizedCeiling(const RoomCeiling(high: 9)), isNull);
      expect(normalizedCeiling(const RoomCeiling(high: 2.5))!.isSloped, isFalse);
      final vLow = normalizedCeiling(
        const RoomCeiling(high: 2.5, low: 0.1, lowSide: CeilingSide.top),
      );
      final vSame = normalizedCeiling(
        const RoomCeiling(high: 2.5, low: 3, lowSide: CeilingSide.top),
      );

      expect(vLow!.isSloped, isFalse);
      expect(vSame!.isSloped, isFalse);
      expect(
        normalizedCeiling(const RoomCeiling(high: 2.5, low: 1, lowSide: CeilingSide.top))!.low,
        1,
      );
    });

    test('la hauteur se saisit avec la virgule ou le point, dans les bornes', () {
      expect(parseCeilingHeight('2,5'), 2.5);
      expect(parseCeilingHeight(' 1.2 '), 1.2);
      expect(parseCeilingHeight('0,1'), isNull);
      expect(parseCeilingHeight('12'), isNull);
      expect(parseCeilingHeight('abc'), isNull);
      expect(parseCeilingHeight('NaN'), isNull);
    });
  });

  group('plan', () {
    test('le plafond se pose, se remplace et se retire', () {
      final vSet = setCeilingIn(
        vPlan,
        'Chambre',
        const RoomCeiling(high: 2.4, low: 1.1, lowSide: CeilingSide.right),
      );
      final vFlat = setCeilingIn(vSet, 'Chambre', const RoomCeiling(high: 2.6));
      final vCleared = setCeilingIn(vFlat, 'Chambre', null);

      expect(vSet.roomNamed('Chambre')!.ceiling!.lowSide, CeilingSide.right);
      expect(vFlat.roomNamed('Chambre')!.ceiling!.high, 2.6);
      expect(vFlat.roomNamed('Chambre')!.ceiling!.isSloped, isFalse);
      expect(vCleared.roomNamed('Chambre')!.ceiling, isNull);
    });

    test('une pièce inconnue ou un plafond hors bornes laissent le plan tel quel', () {
      expect(setCeilingIn(vPlan, 'Cave', const RoomCeiling(high: 2.5)), same(vPlan));
      expect(setCeilingIn(vPlan, 'Chambre', const RoomCeiling(high: 20)), same(vPlan));
    });

    test('le plafond survit aux autres modifications de la pièce', () {
      final vSet = setCeilingIn(vPlan, 'Chambre', const RoomCeiling(high: 2.4));
      final vRenamed = renameRoomIn(vSet, 'Chambre', 'Suite').$1;

      expect(vRenamed.roomNamed('Suite')!.ceiling!.high, 2.4);
    });

    test('il s\'écrit dans le fichier du plan et se relit', () {
      final vSet = setCeilingIn(
        vPlan,
        'Chambre',
        const RoomCeiling(high: 2.4, low: 1.1, lowSide: CeilingSide.bottom),
      );
      final vBack = parseHousePlan(housePlanJson(vSet)).roomNamed('Chambre')!.ceiling!;

      expect(vBack.high, 2.4);
      expect(vBack.low, 1.1);
      expect(vBack.lowSide, CeilingSide.bottom);
    });

    test('un plafond plat n\'écrit que sa hauteur, une pièce sans plafond rien', () {
      final vFlat = housePlanJson(setCeilingIn(vPlan, 'Chambre', const RoomCeiling(high: 2.5)));

      expect(vFlat, contains('"high": 2.5'));
      expect(vFlat, isNot(contains('lowSide')));
      expect(housePlanJson(vPlan), isNot(contains('ceiling')));
      expect(parseHousePlan(housePlanJson(vPlan)).roomNamed('Chambre')!.ceiling, isNull);
    });

    test('un plafond abîmé dans le fichier est ignoré sans casser la pièce', () {
      const vBroken =
          '{"version":1,"rooms":[{"name":"A","floor":0,"zones":[{"x":0,"y":0,"width":2000,"depth":2000}],'
          '"ceiling":{"high":"haut"}}],"devices":[]}';
      final vPlan = parseHousePlan(vBroken);

      expect(vPlan.roomNamed('A'), isNotNull);
      expect(vPlan.roomNamed('A')!.ceiling, isNull);
    });
  });
}
