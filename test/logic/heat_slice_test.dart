import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/heat_field.dart';
import 'package:home/logic/heat_slice.dart';
import 'package:home/logic/house_plan.dart';
import 'package:home/logic/room_ceiling.dart';

void main() {
  const vSalon = PlanRoom(
    name: 'Salon',
    floor: 0,
    zones: [PlanZone(x: 0, y: 0, width: 6000, depth: 4000)],
  );
  const vL = PlanRoom(
    name: 'Mezzanine',
    floor: 0,
    zones: [
      PlanZone(x: 6000, y: 0, width: 1000, depth: 1000),
      PlanZone(x: 7000, y: 1000, width: 1000, depth: 3000),
    ],
  );
  const vPlan = HousePlan(rooms: [vSalon, vL]);
  const vPoints = [HeatPoint(x: 3000, y: 2000, temp: 20, room: 'Salon')];

  HeatField field({List<HeatSource> sources = const []}) =>
      HeatField(plan: vPlan, floor: 0, points: vPoints, sources: sources);

  test('la coupe couvre la pièce, du plafond au sol', () {
    final vSlice = heatSlice(field(), vSalon, ceiling: 2.4, cols: 10, rows: 6);

    expect(vSlice.cols, 10);
    expect(vSlice.rows, 6);
    expect(vSlice.width, 6000);
    expect(vSlice.height, 2400);
    expect(vSlice.line, 2000);
    expect(vSlice.valueAt(0, 0), isNotNull);
  });

  test(
    'l\'air chaud monte : le plafond est plus chaud que le sol, la moyenne reste celle du champ',
    () {
      final vSlice = heatSlice(field(), vSalon, ceiling: 2.5, cols: 10, rows: 10);
      final vCeiling = vSlice.valueAt(5, 0)!;
      final vFloor = vSlice.valueAt(5, 9)!;

      expect(vCeiling, greaterThan(vFloor));
      expect(vCeiling - vFloor, closeTo(heatStratPerMeter * 2.5 * 0.9, 0.001));
      expect((vCeiling + vFloor) / 2, closeTo(field().at(3300, 2000)!, 0.05));
    },
  );

  test('sans hauteur donnée, la coupe prend la hauteur supposée', () {
    final vSlice = heatSlice(field(), vSalon);

    expect(vSlice.height, (heatDefaultCeiling * 1000).round());
  });

  test('un foyer allumé se voit le long de la coupe', () {
    const vStove = HeatSource(x: 5000, y: 2000, boost: 3, radius: 800);
    final vPlain = heatSlice(field(), vSalon, cols: 12, rows: 4);
    final vHot = heatSlice(field(sources: [vStove]), vSalon, cols: 12, rows: 4);

    expect(vHot.valueAt(10, 1)! - vPlain.valueAt(10, 1)!, greaterThan(1));
    expect(vHot.valueAt(0, 1)! - vPlain.valueAt(0, 1)!, lessThan(0.1));
  });

  test('là où la ligne de coupe sort de la pièce, il n\'y a pas de valeur', () {
    final vSlice = heatSlice(field(), vL, cols: 8, rows: 4);

    expect(vSlice.valueAt(0, 0), isNotNull);
    expect(vSlice.valueAt(7, 0), isNull);
    expect(vSlice.valueAt(-1, 0), isNull);
    expect(vSlice.valueAt(8, 0), isNull);
    expect(vSlice.valueAt(0, 4), isNull);
  });

  group('sous un rampant', () {
    const vLeftLow = RoomCeiling(high: 2.5, low: 1, lowSide: CeilingSide.left);

    test('la hauteur du plafond décroît vers le mur bas, la coupe prend la plus haute', () {
      final vSlice = heatSlice(field(), vSalon, shape: vLeftLow, cols: 10, rows: 10);

      expect(vSlice.height, closeTo(2500 - 75, 1));
      expect(vSlice.columnHeights.first, lessThan(vSlice.columnHeights.last));
      expect(vSlice.columnHeights.first, closeTo(1075, 1));
    });

    test('les cases au-dessus du plafond n\'ont pas de valeur, les autres en ont', () {
      final vSlice = heatSlice(field(), vSalon, shape: vLeftLow, cols: 10, rows: 10);

      // Côté bas, le haut de la coupe est sous le plafond de l'autre côté mais hors de celui-ci.
      expect(vSlice.valueAt(0, 0), isNull);
      expect(vSlice.valueAt(0, 9), isNotNull);
      expect(vSlice.valueAt(9, 0), isNotNull);
    });

    test('un plafond plat saisi donne la même coupe que la hauteur seule', () {
      final vShaped = heatSlice(field(), vSalon, shape: const RoomCeiling(high: 2.4), cols: 8);
      final vPlain = heatSlice(field(), vSalon, ceiling: 2.4, cols: 8);

      expect(vShaped.height, vPlain.height);
      expect(vShaped.columnHeights, vPlain.columnHeights);
      for (var vRow = 0; vRow < vPlain.rows; vRow++) {
        expect(vShaped.valueAt(3, vRow), vPlain.valueAt(3, vRow));
      }
    });

    test('le plafond saisi l\'emporte sur la hauteur de la fiche', () {
      final vSlice = heatSlice(field(), vSalon, ceiling: 2.0, shape: const RoomCeiling(high: 3));

      expect(vSlice.height, 3000);
    });
  });
}
