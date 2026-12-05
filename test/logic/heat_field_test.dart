import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/heat_field.dart';
import 'package:home/logic/house_plan.dart';

void main() {
  // Deux pièces côte à côte, chacune de 4 m sur 4 m.
  const vPlan = HousePlan(
    rooms: [
      PlanRoom(
        name: 'Salon',
        floor: 0,
        zones: [PlanZone(x: 0, y: 0, width: 4000, depth: 4000)],
      ),
      PlanRoom(
        name: 'Chambre',
        floor: 0,
        zones: [PlanZone(x: 4000, y: 0, width: 4000, depth: 4000)],
      ),
    ],
  );
  const vSalon = HeatPoint(x: 2000, y: 2000, temp: 22, room: 'Salon');
  const vChambre = HeatPoint(x: 6000, y: 2000, temp: 16, room: 'Chambre');

  group('champ', () {
    test('hors de toute pièce, ou sans mesure, il n\'y a pas de valeur', () {
      const vField = HeatField(plan: vPlan, floor: 0, points: [vSalon, vChambre]);

      expect(vField.at(9000, 100), isNull);
      expect(vField.at(100, 5000), isNull);
      expect(const HeatField(plan: vPlan, floor: 0, points: []).at(100, 100), isNull);
      expect(const HeatField(plan: vPlan, floor: 1, points: [vSalon]).at(100, 100), isNull);
    });

    test('sur un capteur, le champ vaut sa température', () {
      const vField = HeatField(plan: vPlan, floor: 0, points: [vSalon, vChambre]);

      expect(vField.at(2000, 2000)!, closeTo(22, 0.15));
      expect(vField.at(6000, 2000)!, closeTo(16, 0.15));
    });

    test('un mur coupe le champ : un point près du mur reste proche de sa pièce', () {
      const vField = HeatField(plan: vPlan, floor: 0, points: [vSalon, vChambre]);
      final vSalonSide = vField.at(3900, 2000)!;
      final vChambreSide = vField.at(4100, 2000)!;

      expect(vSalonSide - vChambreSide, greaterThan(2));
      expect(vSalonSide, greaterThan(19));
      expect(vChambreSide, lessThan(19));
    });

    test('une pièce sans capteur reprend la valeur des voisines', () {
      const vField = HeatField(plan: vPlan, floor: 0, points: [vSalon]);

      expect(vField.at(6000, 2000)!, closeTo(22, 0.001));
    });

    test('un foyer allumé ajoute une bosse qui s\'éteint avec la distance', () {
      const vSource = HeatSource(x: 3000, y: 3000, boost: 3, radius: 1000);
      const vField = HeatField(plan: vPlan, floor: 0, points: [vSalon], sources: [vSource]);
      const vPlain = HeatField(plan: vPlan, floor: 0, points: [vSalon]);

      expect(vField.at(3000, 3000)! - vPlain.at(3000, 3000)!, closeTo(3, 0.001));
      expect(vField.at(500, 500)! - vPlain.at(500, 500)!, lessThan(0.05));
    });
  });

  group('grille', () {
    const vField = HeatField(plan: vPlan, floor: 0, points: [vSalon, vChambre]);

    test('couvre le rectangle demandé et marque l\'absence de pièce', () {
      final vGrid = heatGrid(vField, left: 0, top: 0, right: 8000, bottom: 6000, cols: 8);

      expect(vGrid.cols, 8);
      expect(vGrid.rows, 6);
      expect(vGrid.cell, 1000);
      expect(vGrid.valueAt(0, 0), isNotNull);
      expect(vGrid.valueAt(7, 3), isNotNull);
      expect(vGrid.valueAt(0, 5), isNull);
      expect(vGrid.valueAt(-1, 0), isNull);
      expect(vGrid.valueAt(8, 0), isNull);
      expect(vGrid.valueAt(0, 6), isNull);
    });

    test('un échantillon vaut le champ au centre de sa cellule', () {
      final vGrid = heatGrid(vField, left: 0, top: 0, right: 8000, bottom: 4000, cols: 8);

      expect(vGrid.valueAt(2, 2), vField.at(2500, 2500));
    });
  });

  group('courbes', () {
    test('un dégradé produit des courbes, majeures aux degrés entiers', () {
      const vWide = HousePlan(
        rooms: [
          PlanRoom(
            name: 'Grande',
            floor: 0,
            zones: [PlanZone(x: 0, y: 0, width: 8000, depth: 1000)],
          ),
        ],
      );
      const vRamp = HeatField(
        plan: vWide,
        floor: 0,
        points: [
          HeatPoint(x: 0, y: 500, temp: 16, room: 'Autre'),
          HeatPoint(x: 8000, y: 500, temp: 22, room: 'Autre'),
        ],
      );
      final vGrid = heatGrid(vRamp, left: 0, top: 0, right: 8000, bottom: 1000, cols: 80);
      final vContours = heatContours(vGrid);

      expect(vContours, isNotEmpty);
      expect(vContours.any((pContour) => pContour.major), isTrue);
      expect(vContours.any((pContour) => !pContour.major), isTrue);
    });

    test('un champ uniforme n\'a aucune courbe', () {
      const vFlat = HeatField(
        plan: vPlan,
        floor: 0,
        points: [HeatPoint(x: 2000, y: 2000, temp: 20.2, room: 'Salon')],
      );
      final vGrid = heatGrid(vFlat, left: 0, top: 0, right: 8000, bottom: 4000, cols: 16);

      expect(heatContours(vGrid), isEmpty);
    });

    test('une marche entre deux pièces fait une courbe le long du mur', () {
      const vField = HeatField(plan: vPlan, floor: 0, points: [vSalon, vChambre]);
      final vGrid = heatGrid(vField, left: 0, top: 0, right: 8000, bottom: 4000, cols: 16);

      expect(heatContours(vGrid).any((pContour) => pContour.col == 7), isTrue);
    });
  });

  group('couleurs', () {
    test('aux bornes et au-delà, la couleur de la borne', () {
      expect(heatRampMin, 10);
      expect(heatRampMax, 25);
      expect(heatRampColor(0), 0xFF070C1C);
      expect(heatRampColor(10), 0xFF070C1C);
      expect(heatRampColor(25), 0xFFFFCE60);
      expect(heatRampColor(40), 0xFFFFCE60);
    });

    test('entre deux repères, la couleur se mélange', () {
      expect(heatRampColor(14), 0xFF0E306C);
      expect(heatRampColor(20), 0xFFCE6E2E);
      final vMiddle = heatRampColor(15.5);
      final vRed = (vMiddle >> 16) & 0xFF;

      expect(vRed, greaterThan(0x0E));
      expect(vRed, lessThan(0x1E));
    });

    test('le texte est sombre sur le chaud, clair sur le froid', () {
      expect(heatIsWarm(21), isTrue);
      expect(heatIsWarm(17), isFalse);
    });
  });
}
