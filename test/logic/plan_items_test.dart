import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house_plan.dart';
import 'package:home/logic/plan_item_ops.dart';
import 'package:home/logic/plan_items.dart';
import 'package:home/logic/plan_sketch.dart';

void main() {
  const vSalon = PlanRoom(
    name: 'Salon',
    floor: 0,
    zones: [PlanZone(x: 0, y: 0, width: 4000, depth: 3000)],
  );
  const vChambre = PlanRoom(
    name: 'Chambre',
    floor: 0,
    zones: [PlanZone(x: 4000, y: 0, width: 3000, depth: 3000)],
  );
  const vPlan = HousePlan(rooms: [vSalon, vChambre]);

  HousePlan add(HousePlan pPlan, PlanItemKind pKind, int pX, int pY) {
    final vResult = addItemTo(pPlan, pKind, floor: 0, x: pX, y: pY);
    if (vResult.$2 != null) {
      throw StateError('pose refusée : ${vResult.$2}');
    }

    return vResult.$1;
  }

  group('pose', () {
    test('un meuble prend la taille par défaut, sur la grille, avec un numéro neuf', () {
      final vFirst = add(vPlan, PlanItemKind.rectTable, 2040, 1510);
      final vBoth = add(vFirst, PlanItemKind.chair, 1000, 1000);

      final vTable = vBoth.items.first;
      expect(vTable.id, 1);
      expect((vTable.x, vTable.y), (2000, 1500));
      expect((vTable.width, vTable.depth), (1600, 800));
      expect(vBoth.items.last.id, 2);
    });

    test('un meuble hors de toute pièce est refusé', () {
      final vResult = addItemTo(vPlan, PlanItemKind.sofa, floor: 0, x: 9000, y: 1000);

      expect(vResult.$2, PlanProblem.outsideRoom);
      expect(vResult.$1.items, isEmpty);
    });

    test('une porte se colle au mur le plus proche et prend son sens', () {
      final vTop = add(vPlan, PlanItemKind.door, 1230, 120).items.single;
      expect((vTop.x, vTop.y, vTop.rotation), (1200, 0, 0));

      final vBottom = add(vPlan, PlanItemKind.window, 2000, 2900).items.single;
      expect((vBottom.x, vBottom.y, vBottom.rotation), (2000, 3000, 0));

      final vSide = add(vPlan, PlanItemKind.doubleDoor, 40, 1480).items.single;
      expect((vSide.x, vSide.y, vSide.rotation), (0, 1500, 90));
    });

    test('une ouverture loin de tout mur est refusée', () {
      final vResult = addItemTo(vPlan, PlanItemKind.bayWindow, floor: 0, x: 2000, y: 1500);

      expect(vResult.$2, PlanProblem.outsideRoom);
    });

    test('chaque type a une taille valide et les ouvertures sont minces', () {
      for (final vKind in PlanItemKind.values) {
        final vSize = vKind.defaultSize;
        expect(validItemSide(vSize.width), isTrue, reason: vKind.name);
        expect(validItemSide(vSize.depth), isTrue, reason: vKind.name);
      }
      expect(PlanItemKind.values.where((pKind) => pKind.isOpening), hasLength(5));
      expect(PlanItemKind.door.defaultSize.depth, planOpeningDepth);
    });
  });

  group('réglage', () {
    final vWith = add(add(vPlan, PlanItemKind.sofa, 2000, 1500), PlanItemKind.window, 1000, 50);

    test('déplacer un meuble le ramène à la grille et le garde dans une pièce', () {
      final vResult = moveItemIn(vWith, 1, 5010, 1020);

      expect(vResult.$2, isNull);
      expect((vResult.$1.itemById(1)!.x, vResult.$1.itemById(1)!.y), (5000, 1000));
      expect(moveItemIn(vWith, 1, 9000, 9000).$2, PlanProblem.outsideRoom);
      expect(moveItemIn(vWith, 99, 0, 0).$2, PlanProblem.unknownRoom);
    });

    test('déplacer une fenêtre vers un autre mur change son sens', () {
      final vResult = moveItemIn(vWith, 2, 3950, 1500);

      final vWindow = vResult.$1.itemById(2)!;
      expect((vWindow.x, vWindow.y, vWindow.rotation), (4000, 1500, 90));
    });

    test('pivoter tourne d\'un quart de tour et échange largeur et profondeur', () {
      final vTurned = rotateItemIn(vWith, 1);
      final vSofa = vTurned.itemById(1)!;

      expect(vSofa.rotation, 90);
      expect((vSofa.footprintWidth, vSofa.footprintDepth), (900, 2000));
      expect(rotateItemIn(rotateItemIn(rotateItemIn(vTurned, 1), 1), 1).itemById(1)!.rotation, 0);
    });

    test('une ouverture ne pivote pas, un numéro inconnu ne change rien', () {
      expect(rotateItemIn(vWith, 2).itemById(2)!.rotation, 0);
      expect(identical(rotateItemIn(vWith, 99), vWith), isTrue);
    });

    test('la taille est contrôlée, l\'épaisseur d\'une ouverture reste', () {
      final vResult = resizeItemIn(vWith, 1, 2400, 1000);
      expect((vResult.$1.itemById(1)!.width, vResult.$1.itemById(1)!.depth), (2400, 1000));
      expect(resizeItemIn(vWith, 1, 50, 1000).$2, PlanProblem.badSize);
      expect(resizeItemIn(vWith, 1, 1000, 30000).$2, PlanProblem.badSize);
      expect(resizeItemIn(vWith, 99, 1000, 1000).$2, PlanProblem.unknownRoom);

      final vWindow = resizeItemIn(vWith, 2, 1800, 5000).$1.itemById(2)!;
      expect((vWindow.width, vWindow.depth), (1800, planOpeningDepth));
    });

    test('le nom est nettoyé, le retrait supprime l\'élément', () {
      expect(relabelItemIn(vWith, 1, '  Canapé d\'angle ').itemById(1)!.label, 'Canapé d\'angle');
      expect(identical(relabelItemIn(vWith, 99, 'x'), vWith), isTrue);
      expect(removeItemFrom(vWith, 1).items.map((pItem) => pItem.id), [2]);
    });
  });

  group('avec les pièces', () {
    final vWith = add(
      add(add(vPlan, PlanItemKind.roundTable, 2000, 1500), PlanItemKind.door, 1000, 40),
      PlanItemKind.chair,
      5000,
      1000,
    );

    test('déplacer une pièce emporte ses meubles et ses ouvertures', () {
      final vResult = moveRoomIn(vWith, 'Salon', 0, 1000);

      expect(vResult.$2, isNull);
      expect(vResult.$1.itemById(1)!.y, 2500);
      expect(vResult.$1.itemById(2)!.y, 1000);
      expect(vResult.$1.itemById(3)!.y, 1000);
    });

    test('supprimer une pièce retire ses éléments', () {
      final vResult = removeRoomFrom(vWith, 'Salon');

      expect(vResult.items.map((pItem) => pItem.id), [3]);
      expect(vWith.itemsIn('Chambre').map((pItem) => pItem.id), [3]);
      expect(vWith.itemsIn('Inconnue'), isEmpty);
    });

    test('le croquis garde les éléments qui tombent dans une pièce', () {
      final vSketch = sketchPlan(const HousePlan(), const []).plan;
      final vZone = vSketch.rooms.first.zones.first;
      final vOld = HousePlan(
        rooms: const [vSalon],
        items: [
          PlanItem(
            id: 1,
            kind: PlanItemKind.chair,
            floor: 0,
            x: vZone.x + 500,
            y: vZone.y + 500,
            width: 450,
            depth: 450,
          ),
          const PlanItem(
            id: 2,
            kind: PlanItemKind.chair,
            floor: 0,
            x: -9000,
            y: -9000,
            width: 450,
            depth: 450,
          ),
        ],
      );

      expect(sketchPlan(vOld, const []).plan.items.map((pItem) => pItem.id), [1]);
    });
  });

  group('emplacement proposé', () {
    test('un meuble va au centre de la première pièce, sans empiler les suivants', () {
      final vFirst = itemDropSpot(vPlan, 0, PlanItemKind.chair)!;
      expect((vFirst.x, vFirst.y), (1400, 1500));

      final vOne = add(vPlan, PlanItemKind.chair, vFirst.x, vFirst.y);
      final vSecond = itemDropSpot(vOne, 0, PlanItemKind.chair)!;
      expect(vSecond.x, isNot(vFirst.x));
    });

    test('une ouverture va au milieu du mur du haut', () {
      final vSpot = itemDropSpot(vPlan, 0, PlanItemKind.window)!;
      expect((vSpot.x, vSpot.y), (2000, 0));
      expect(addItemTo(vPlan, PlanItemKind.window, floor: 0, x: vSpot.x, y: vSpot.y).$2, isNull);
    });

    test('sans pièce sur l\'étage, rien n\'est proposé', () {
      expect(itemDropSpot(vPlan, 3, PlanItemKind.sofa), isNull);
    });

    test('les mètres saisis sont convertis et bornés', () {
      expect(parseItemMeters('0,9'), 900);
      expect(parseItemMeters(' 1.25 '), 1250);
      expect(parseItemMeters('0,05'), isNull);
      expect(parseItemMeters('25'), isNull);
      expect(parseItemMeters('abc'), isNull);
    });
  });

  group('copie et pièce visée', () {
    test('copier un meuble le décale et garde taille, sens et nom', () {
      var vOne = add(vPlan, PlanItemKind.sofa, 2000, 1500);
      vOne = rotateItemIn(relabelItemIn(vOne, 1, 'Canapé'), 1);

      final vResult = duplicateItemIn(vOne, 1);
      final vCopy = vResult.$1.itemById(2)!;

      expect(vResult.$2, isNull);
      expect((vCopy.x, vCopy.y), (2600, 2100));
      expect((vCopy.width, vCopy.depth, vCopy.rotation, vCopy.label), (2000, 900, 90, 'Canapé'));
    });

    test('copier une ouverture la glisse d\'un mètre le long du mur', () {
      final vTop = add(vPlan, PlanItemKind.window, 1000, 0);
      expect(duplicateItemIn(vTop, 1).$1.itemById(2)!.x, 2000);

      final vSide = add(vPlan, PlanItemKind.door, 0, 1000);
      final vCopy = duplicateItemIn(vSide, 1).$1.itemById(2)!;
      expect((vCopy.x, vCopy.y, vCopy.rotation), (0, 2000, 90));
    });

    test('une copie qui sortirait de la pièce est refusée', () {
      final vEdge = add(vPlan, PlanItemKind.chair, 6900, 2900);

      expect(duplicateItemIn(vEdge, 1).$2, PlanProblem.outsideRoom);
      expect(duplicateItemIn(vEdge, 99).$2, PlanProblem.unknownRoom);
    });

    test('l\'emplacement proposé peut viser une pièce précise', () {
      final vSpot = itemDropSpot(vPlan, 0, PlanItemKind.chair, room: 'Chambre')!;

      expect((vSpot.x, vSpot.y), (4900, 1500));
      expect(itemDropSpot(vPlan, 0, PlanItemKind.chair, room: 'Inconnue'), isNull);
    });
  });

  group('fichier', () {
    test('les éléments font l\'aller-retour du fichier', () {
      var vFull = add(vPlan, PlanItemKind.bed, 2000, 1500);
      vFull = add(vFull, PlanItemKind.frenchDoor, 1000, 20);
      vFull = rotateItemIn(vFull, 1);
      vFull = relabelItemIn(vFull, 1, 'Lit parents');

      final vBack = parseHousePlan(housePlanJson(vFull));

      expect(vBack.items.length, 2);
      expect(vBack.itemById(1)!.rotation, 90);
      expect(vBack.itemById(1)!.label, 'Lit parents');
      expect(vBack.itemById(2)!.kind, PlanItemKind.frenchDoor);
    });

    test('un plan sans élément n\'écrit pas la clé', () {
      expect(housePlanJson(vPlan).contains('"items"'), isFalse);
      expect(parseHousePlan(housePlanJson(vPlan)).items, isEmpty);
    });

    test('un élément abîmé est ignoré, un numéro en double est remplacé', () {
      final vItems = parseItems([
        {'id': 1, 'kind': 'chair', 'floor': 0, 'x': 0, 'y': 0, 'width': 450, 'depth': 450},
        {'id': 1, 'kind': 'sofa', 'floor': 0, 'x': 0, 'y': 0, 'width': 2000, 'depth': 900},
        {'id': 3, 'kind': 'inconnu', 'floor': 0, 'x': 0, 'y': 0, 'width': 450, 'depth': 450},
        {'id': 4, 'kind': 'bed', 'floor': 0, 'x': 0, 'y': 0, 'width': 10, 'depth': 450},
        {
          'id': 5,
          'kind': 'bed',
          'floor': 0,
          'x': 0,
          'y': 0,
          'width': 1600,
          'depth': 2000,
          'rotation': 45,
        },
        {'id': 6, 'kind': 'bed', 'floor': 0, 'x': 'a', 'y': 0, 'width': 1600, 'depth': 2000},
        'texte',
      ]);

      expect(vItems.map((pItem) => pItem.kind), [PlanItemKind.chair, PlanItemKind.sofa]);
      expect(vItems.map((pItem) => pItem.id).toSet(), hasLength(2));
      expect(parseItems('pas une liste'), isEmpty);
      expect(parseItems(null), isEmpty);
    });
  });
}
