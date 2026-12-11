import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house_plan.dart';
import 'package:home/logic/plan_backdrop.dart';
import 'package:home/logic/plan_backdrop_ops.dart';

void main() {
  const vPlan = HousePlan(
    rooms: [
      PlanRoom(
        name: 'Salon',
        floor: 0,
        zones: [PlanZone(x: 1000, y: 2000, width: 4000, depth: 3000)],
      ),
      PlanRoom(
        name: 'Chambre',
        floor: 0,
        zones: [PlanZone(x: 5000, y: 2000, width: 3000, depth: 3000)],
      ),
    ],
  );

  test('l\'image se pose sur le coin haut gauche des pièces, à leur largeur', () {
    final vBackdrop = setBackdropIn(vPlan, floor: 0, aspect: 0.75).backdrop!;

    expect((vBackdrop.x, vBackdrop.y, vBackdrop.width), (1000, 2000, 7000));
    expect(vBackdrop.depth, 5250);
    expect(vBackdrop.opacity, 0.5);
  });

  test('sans pièce sur l\'étage, elle prend dix mètres depuis l\'origine', () {
    final vBackdrop = setBackdropIn(vPlan, floor: 4, aspect: 1).backdrop!;

    expect((vBackdrop.x, vBackdrop.y, vBackdrop.width), (0, 0, 10000));
  });

  test('un rapport impossible est refusé', () {
    expect(setBackdropIn(vPlan, floor: 0, aspect: 0.001).backdrop, isNull);
    expect(setBackdropIn(vPlan, floor: 0, aspect: 50).backdrop, isNull);
  });

  group('réglage', () {
    final vWith = setBackdropIn(vPlan, floor: 0, aspect: 0.5);

    test('déplacer ramène à la grille', () {
      final vMoved = moveBackdropIn(vWith, 130, -240).backdrop!;

      expect((vMoved.x, vMoved.y), (1100, 1800));
      expect(identical(moveBackdropIn(vPlan, 1, 1), vPlan), isTrue);
    });

    test('la largeur est contrôlée et le coin ne bouge pas', () {
      final vResult = resizeBackdropIn(vWith, 12000);

      expect(vResult.$1.backdrop!.width, 12000);
      expect(vResult.$1.backdrop!.x, 1000);
      expect(resizeBackdropIn(vWith, 100).$2, PlanProblem.badSize);
      expect(resizeBackdropIn(vWith, 200000).$2, PlanProblem.badSize);
      expect(resizeBackdropIn(vPlan, 5000).$2, PlanProblem.unknownRoom);
    });

    test('la transparence reste entre un dixième et un', () {
      expect(opacityBackdropIn(vWith, 0.8).backdrop!.opacity, 0.8);
      expect(opacityBackdropIn(vWith, 0).backdrop!.opacity, backdropMinOpacity);
      expect(opacityBackdropIn(vWith, 3).backdrop!.opacity, backdropMaxOpacity);
      expect(identical(opacityBackdropIn(vPlan, 0.5), vPlan), isTrue);
    });

    test('ajuster recale l\'image sur les pièces', () {
      final vMoved = moveBackdropIn(resizeBackdropIn(vWith, 3000).$1, 900, 900);
      final vFit = fitBackdropIn(vMoved).backdrop!;

      expect((vFit.x, vFit.y, vFit.width), (1000, 2000, 7000));
      expect(identical(fitBackdropIn(vPlan), vPlan), isTrue);
    });

    test('retirer efface l\'image', () {
      expect(clearBackdropIn(vWith).backdrop, isNull);
    });

    test('les mètres saisis sont convertis et bornés', () {
      expect(parseBackdropMeters('12,5'), 12500);
      expect(parseBackdropMeters('0,1'), isNull);
      expect(parseBackdropMeters('500'), isNull);
      expect(parseBackdropMeters('x'), isNull);
    });
  });

  group('fichier', () {
    test('l\'image fait l\'aller-retour du fichier', () {
      final vFull = setBackdropIn(vPlan, floor: 0, aspect: 0.5);

      final vBack = parseHousePlan(housePlanJson(vFull)).backdrop!;

      expect((vBack.floor, vBack.x, vBack.y, vBack.width), (0, 1000, 2000, 7000));
      expect((vBack.aspect, vBack.opacity), (0.5, 0.5));
    });

    test('sans image, la clé n\'est pas écrite', () {
      expect(housePlanJson(vPlan).contains('backdrop'), isFalse);
    });

    test('une image abîmée est ignorée', () {
      expect(parseBackdrop('texte'), isNull);
      expect(parseBackdrop({'floor': 0, 'x': 0, 'y': 0, 'width': 10, 'aspect': 1}), isNull);
      expect(parseBackdrop({'floor': 0, 'x': 0, 'y': 0, 'width': 5000, 'aspect': 0}), isNull);
      expect(parseBackdrop({'floor': 0, 'x': 'a', 'y': 0, 'width': 5000, 'aspect': 1}), isNull);
      final vOk = parseBackdrop({'floor': 1, 'x': 0, 'y': 0, 'width': 5000, 'aspect': 2});
      expect(vOk!.opacity, 0.5);
      expect(
        parseBackdrop({
          'floor': 1,
          'x': 0,
          'y': 0,
          'width': 5000,
          'aspect': 2,
          'opacity': 9,
        })!.opacity,
        backdropMaxOpacity,
      );
    });
  });
}
