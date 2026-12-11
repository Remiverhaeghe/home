import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house_plan.dart';
import 'package:home/logic/plan_items.dart';
import 'package:home/logic/room_3d.dart';

void main() {
  const vCenter = Pt3(0, 0, 0);

  group('caméra', () {
    test('au départ, elle est à sa place de départ', () {
      expect(const Camera3().isStart, isTrue);
      expect(const Camera3().dragged(10, 0).isStart, isFalse);
    });

    test('un glissement latéral tourne la pièce, un glissement vertical l\'incline', () {
      final vTurned = const Camera3().dragged(100, 0);

      expect(vTurned.yaw, closeTo(room3dStartYaw + 100 * room3dTurnPerPixel, 1e-9));
      expect(vTurned.pitch, room3dStartPitch);
      expect(const Camera3().dragged(0, 20).pitch, greaterThan(room3dStartPitch));
    });

    test('l\'inclinaison reste dans ses bornes', () {
      expect(const Camera3().dragged(0, 10000).pitch, room3dMaxPitch);
      expect(const Camera3().dragged(0, -10000).pitch, room3dMinPitch);
    });
  });

  group('projection', () {
    const vCamera = Camera3(yaw: 0, pitch: 0.8);

    test('le point regardé tombe au centre de l\'écran', () {
      final vPoint = vCamera.project(vCenter, vCenter, radius: 3000, scale: 0.1);

      expect(vPoint.dx, closeTo(0, 1e-9));
      expect(vPoint.dy, closeTo(0, 1e-9));
      expect(vPoint.depth, closeTo(0, 1e-9));
    });

    test('plus haut monte à l\'écran, plus à droite va à droite', () {
      final vUp = vCamera.project(const Pt3(0, 0, 1000), vCenter, radius: 3000, scale: 0.1);
      final vRight = vCamera.project(const Pt3(1000, 0, 0), vCenter, radius: 3000, scale: 0.1);

      expect(vUp.dy, lessThan(0));
      expect(vRight.dx, greaterThan(0));
    });

    test('ce qui est plus loin de l\'œil a une plus grande profondeur et paraît plus petit', () {
      final vFar = vCamera.project(const Pt3(1000, 1000, 0), vCenter, radius: 3000, scale: 0.1);
      final vNear = vCamera.project(const Pt3(1000, -1000, 0), vCenter, radius: 3000, scale: 0.1);

      expect(vFar.depth, greaterThan(vNear.depth));
      expect(vFar.dx.abs(), lessThan(vNear.dx.abs()));
    });

    test('un quart de tour ramène le côté droit au fond', () {
      const vQuarter = Camera3(yaw: 1.5707963267948966, pitch: 0.8);
      final vPoint = vQuarter.project(const Pt3(1000, 0, 0), vCenter, radius: 3000, scale: 0.1);

      expect(vPoint.dx, closeTo(0, 1e-6));
      expect(vPoint.depth, greaterThan(0));
    });
  });

  group('murs', () {
    test('un rectangle a tout son contour, en pans de 500 mm au plus', () {
      const vRoom = PlanRoom(
        name: 'Salon',
        floor: 0,
        zones: [PlanZone(x: 0, y: 0, width: 6000, depth: 4000)],
      );
      final vWalls = roomWalls(vRoom);

      expect(vWalls, hasLength(40));
      expect(vWalls.every((pWall) => (pWall.bx - pWall.ax).abs() <= wallStep), isTrue);
    });

    test('une pièce en L n\'a pas de mur au raccord de ses zones', () {
      const vRoom = PlanRoom(
        name: 'Mezzanine',
        floor: 0,
        zones: [
          PlanZone(x: 0, y: 0, width: 2000, depth: 1000),
          PlanZone(x: 0, y: 1000, width: 1000, depth: 1000),
        ],
      );
      final vWalls = roomWalls(vRoom);

      expect(vWalls, hasLength(16));
      expect(vWalls.any((pWall) => pWall.midY == 1000 && pWall.midX < 1000), isFalse);
      expect(vWalls.any((pWall) => pWall.midY == 1000 && pWall.midX > 1000), isTrue);
    });

    test('chaque pan sait de quel côté est l\'extérieur', () {
      const vRoom = PlanRoom(
        name: 'Cellier',
        floor: 0,
        zones: [PlanZone(x: 0, y: 0, width: 1000, depth: 1000)],
      );
      final vWalls = roomWalls(vRoom);

      expect(vWalls.where((pWall) => pWall.outY == -1), hasLength(2));
      expect(vWalls.where((pWall) => pWall.outX == 1), hasLength(2));
      expect(vWalls.where((pWall) => pWall.outY == 1 && pWall.midY == 1000), hasLength(2));
    });
  });

  group('meubles', () {
    test('chaque meuble tient sous un plafond de 2,5 m et dépasse son socle', () {
      for (final vKind in PlanItemKind.values) {
        expect(room3dItemTop(vKind), lessThan(2500));
        expect(room3dItemTop(vKind), greaterThan(room3dItemBase(vKind)));
      }
    });

    test('seule la clim est accrochée en hauteur', () {
      expect(room3dItemBase(PlanItemKind.airConditioner), greaterThan(0));
      expect(room3dItemBase(PlanItemKind.sofa), 0);
    });
  });
}
