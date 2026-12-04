import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/house_plan.dart';

HousePlan _plan() {
  var vPlan = const HousePlan();
  vPlan = addRoomTo(vPlan, name: 'Salon', floor: 0, width: 6000, depth: 4000).$1;
  vPlan = addRoomTo(vPlan, name: 'Cuisine', floor: 0, width: 3000, depth: 4000).$1;

  return vPlan;
}

void main() {
  group('pièces', () {
    test('une pièce se pose au premier emplacement libre, sans chevaucher', () {
      final vPlan = _plan();

      expect(vPlan.rooms.map((pRoom) => pRoom.name), ['Salon', 'Cuisine']);
      final vSalon = vPlan.roomNamed('Salon')!;
      final vCuisine = vPlan.roomNamed('Cuisine')!;
      expect(vSalon.zones.single.x, 0);
      expect(vSalon.zones.single.y, 0);
      expect(vSalon.area, 24);
      expect(vSalon.zones.single.overlaps(vCuisine.zones.single), isFalse);
      expect(vPlan.floors, [0]);
    });

    test('un nom vide, déjà pris (casse comprise) ou des côtés hors bornes sont refusés', () {
      final vPlan = _plan();

      expect(
        addRoomTo(vPlan, name: ' ', floor: 0, width: 3000, depth: 3000).$2,
        PlanProblem.emptyName,
      );
      expect(
        addRoomTo(vPlan, name: 'salon', floor: 1, width: 3000, depth: 3000).$2,
        PlanProblem.duplicateName,
      );
      expect(
        addRoomTo(vPlan, name: 'Bureau', floor: 0, width: 100, depth: 3000).$2,
        PlanProblem.badSize,
      );
      expect(
        addRoomTo(vPlan, name: 'Bureau', floor: 0, width: 3000, depth: 99999).$2,
        PlanProblem.badSize,
      );
    });

    test('renommer vérifie le nom, supprimer retire la pièce et ses appareils', () {
      var vPlan = _plan();
      final vSpot = devicePoint(vPlan, vPlan.roomNamed('Salon')!);
      vPlan = placeDeviceOn(vPlan, PlanDeviceKind.clim, 'h1', floor: 0, x: vSpot.x, y: vSpot.y).$1;

      expect(renameRoomIn(vPlan, 'Absent', 'X').$2, PlanProblem.unknownRoom);
      expect(renameRoomIn(vPlan, 'Salon', 'Cuisine').$2, PlanProblem.duplicateName);
      expect(renameRoomIn(vPlan, 'Salon', ' Séjour ').$1.roomNamed('Séjour'), isNotNull);
      expect(renameRoomIn(vPlan, 'Cuisine', 'Cuisine').$2, isNull);

      final vWithout = removeRoomFrom(vPlan, 'Salon');
      expect(vWithout.roomNamed('Salon'), isNull);
      expect(vWithout.devices, isEmpty);
      expect(removeRoomFrom(vPlan, 'Absent'), same(vPlan));
    });

    test('déplacer une pièce emmène ses appareils et refuse de chevaucher une voisine', () {
      var vPlan = _plan();
      final vCuisine = vPlan.roomNamed('Cuisine')!;
      final vSpot = devicePoint(vPlan, vCuisine);
      vPlan = placeDeviceOn(
        vPlan,
        PlanDeviceKind.sensor,
        'c1',
        floor: 0,
        x: vSpot.x,
        y: vSpot.y,
      ).$1;

      final (vMoved, vProblem) = moveRoomIn(vPlan, 'Cuisine', 0, 10000);
      expect(vProblem, isNull);
      expect(vMoved.roomNamed('Cuisine')!.zones.single.y, vCuisine.zones.single.y + 10000);
      expect(vMoved.devices.single.y, vPlan.devices.single.y + 10000);
      expect(vMoved.roomOf(vMoved.devices.single)!.name, 'Cuisine');

      expect(moveRoomIn(vPlan, 'Cuisine', -vCuisine.left, -vCuisine.top).$2, PlanProblem.overlap);
      expect(moveRoomIn(vPlan, 'Absent', 100, 0).$2, PlanProblem.unknownRoom);
    });

    test('le déplacement se ramène à la grille et se colle aux bords voisins', () {
      final vPlan = _plan();
      final vSalon = vPlan.roomNamed('Salon')!;

      final vFree = snapMove(vPlan, 'Cuisine', 3040, 0);
      expect(vFree.dx % planGrid, 0);

      // Le salon finit à 6000 : la cuisine, tirée vers sa droite, se colle à ce bord
      final vCuisine = vPlan.roomNamed('Cuisine')!;
      final vNear = snapMove(vPlan, 'Cuisine', vSalon.right - vCuisine.left + 120, 0);
      expect(vCuisine.left + vNear.dx, vSalon.right);

      expect(snapMove(vPlan, 'Absent', 130, 70), (dx: 130, dy: 70));
    });
  });

  test('les mètres saisis se convertissent en millimètres dans les côtés acceptés', () {
    expect(parseMeters('4,5'), 4500);
    expect(parseMeters(' 3.25 '), 3250);
    expect(parseMeters('0,4'), isNull);
    expect(parseMeters('31'), isNull);
    expect(parseMeters('beaucoup'), isNull);
    expect(parseMeters(''), isNull);
    expect(snapToGrid(1449), 1400);
    expect(snapToGrid(1450), 1500);
  });

  group('zones', () {
    test('une zone se colle à la pièce, se renomme, se redimensionne et se retire', () {
      var vPlan = _plan();
      final (vWith, vAdd) = addZoneTo(
        vPlan,
        'Salon',
        zoneName: ' Coin repas ',
        width: 2000,
        depth: 3000,
      );
      expect(vAdd, isNull);
      vPlan = vWith;
      final vSalon = vPlan.roomNamed('Salon')!;
      expect(vSalon.zones, hasLength(2));
      expect(vSalon.zones.last.name, 'Coin repas');
      expect(vSalon.zones.first.overlaps(vSalon.zones.last), isFalse);
      expect(vSalon.area, 24 + 6);

      vPlan = renameZoneIn(vPlan, 'Salon', 1, 'Repas');
      expect(vPlan.roomNamed('Salon')!.zones.last.name, 'Repas');
      expect(renameZoneIn(vPlan, 'Absent', 0, 'x'), same(vPlan));

      final (vBigger, vResize) = resizeZoneIn(vPlan, 'Salon', 1, 2000, 3500);
      expect(vResize, isNull);
      expect(vBigger.roomNamed('Salon')!.zones.last.depth, 3500);
      expect(resizeZoneIn(vPlan, 'Salon', 1, 10, 3000).$2, PlanProblem.badSize);
      expect(resizeZoneIn(vPlan, 'Salon', 5, 2000, 3000).$2, PlanProblem.unknownRoom);

      final (vBack, vRemove) = removeZoneFrom(vPlan, 'Salon', 1);
      expect(vRemove, isNull);
      expect(vBack.roomNamed('Salon')!.zones, hasLength(1));
      expect(removeZoneFrom(vBack, 'Salon', 0).$2, PlanProblem.unknownRoom);
    });

    test('une zone qui ne rentre nulle part, ou aux côtés faux, est refusée', () {
      final vPlan = _plan();

      expect(
        addZoneTo(vPlan, 'Salon', zoneName: '', width: 50, depth: 3000).$2,
        PlanProblem.badSize,
      );
      expect(
        addZoneTo(vPlan, 'Absent', zoneName: '', width: 3000, depth: 3000).$2,
        PlanProblem.unknownRoom,
      );
    });

    test('réduire une zone ramène dans la pièce les appareils qui tombaient dehors', () {
      var vPlan = _plan();
      vPlan = placeDeviceOn(vPlan, PlanDeviceKind.clim, 'h1', floor: 0, x: 5500, y: 3500).$1;

      final (vSmaller, _) = resizeZoneIn(vPlan, 'Salon', 0, 3000, 2000);
      final vDevice = vSmaller.deviceOf(PlanDeviceKind.clim, 'h1')!;

      expect(vSmaller.roomOf(vDevice)?.name, 'Salon');
      expect(vDevice.x, lessThan(3000));
    });

    test('les appareils se rangent par zone', () {
      var vPlan = _plan();
      vPlan = addZoneTo(vPlan, 'Salon', zoneName: 'Repas', width: 2000, depth: 3000).$1;
      final vSalon = vPlan.roomNamed('Salon')!;
      final vRepas = vSalon.zones.last;
      vPlan = placeDeviceOn(vPlan, PlanDeviceKind.clim, 'h1', floor: 0, x: 500, y: 500).$1;
      vPlan = placeDeviceOn(
        vPlan,
        PlanDeviceKind.clim,
        'h2',
        floor: 0,
        x: vRepas.x + 500,
        y: vRepas.y + 500,
      ).$1;

      expect(vPlan.devicesIn('Salon'), hasLength(2));
      expect(vPlan.devicesIn('Salon', zone: vRepas).single.ref, 'h2');
      expect(vPlan.zoneOf(vPlan.deviceOf(PlanDeviceKind.clim, 'h2')!)!.name, 'Repas');
      expect(vPlan.devicesIn('Absent'), isEmpty);
    });
  });

  group('appareils', () {
    test('un appareil se pose dans une pièce, ramené à la grille, et se déplace sans doublon', () {
      var vPlan = _plan();

      final (vPlaced, vProblem) = placeDeviceOn(
        vPlan,
        PlanDeviceKind.sensor,
        'Salon',
        floor: 0,
        x: 1040,
        y: 960,
      );
      expect(vProblem, isNull);
      vPlan = vPlaced;
      expect(vPlan.devices.single.x, 1000);
      expect(vPlan.devices.single.y, 1000);

      vPlan = placeDeviceOn(vPlan, PlanDeviceKind.sensor, 'Salon', floor: 0, x: 2000, y: 2000).$1;
      expect(vPlan.devices, hasLength(1));
      expect(vPlan.devices.single.x, 2000);
    });

    test('hors de toute pièce, la pose est refusée ; retirer enlève l\'appareil', () {
      var vPlan = _plan();

      expect(
        placeDeviceOn(vPlan, PlanDeviceKind.stove, 'poele', floor: 0, x: 50000, y: 50000).$2,
        PlanProblem.outsideRoom,
      );
      expect(
        placeDeviceOn(vPlan, PlanDeviceKind.stove, 'poele', floor: 2, x: 1000, y: 1000).$2,
        PlanProblem.outsideRoom,
      );

      vPlan = placeDeviceOn(vPlan, PlanDeviceKind.stove, 'poele', floor: 0, x: 1000, y: 1000).$1;
      vPlan = removeDeviceFrom(vPlan, PlanDeviceKind.stove, 'poele');
      expect(vPlan.devices, isEmpty);
    });

    test('des appareils posés d\'un coup ne se superposent pas', () {
      var vPlan = _plan();
      final vSalon = vPlan.roomNamed('Salon')!;
      final vPoints = <(int, int)>{};
      for (var vAt = 0; vAt < 6; vAt++) {
        final vSpot = devicePoint(vPlan, vSalon);
        vPoints.add((vSpot.x, vSpot.y));
        vPlan = placeDeviceOn(
          vPlan,
          PlanDeviceKind.sensor,
          's$vAt',
          floor: 0,
          x: vSpot.x,
          y: vSpot.y,
        ).$1;
      }

      expect(vPoints, hasLength(6));
      expect(vPlan.devices.every((pDevice) => vPlan.roomOf(pDevice)?.name == 'Salon'), isTrue);
    });
  });

  group('migration et fichier', () {
    const vHouse = House(
      places: {
        'a': SensorPlace(room: 'Salon', floor: 0, area: 36),
        'b': SensorPlace(room: 'Salon', floor: 0),
        'c': SensorPlace(room: 'Chambre', floor: 1, area: 14),
        'd': SensorPlace(outdoor: true),
        'e': SensorPlace(room: 'Cave'),
        'f': SensorPlace(room: 'Cuisine', floor: 0),
        'g': SensorPlace(room: 'Garage', floor: 0, area: 100),
      },
    );

    test('les pièces saisies deviennent des pièces carrées avec leurs capteurs', () {
      final vPlan = planFromHouse(vHouse);

      expect(vPlan.rooms.map((pRoom) => pRoom.name), ['Cuisine', 'Garage', 'Salon', 'Chambre']);
      expect(vPlan.roomNamed('Salon')!.zones.single.width, 6000);
      expect(vPlan.roomNamed('Cuisine')!.area, closeTo(12, 0.5));
      expect(vPlan.roomNamed('Cave'), isNull);
      expect(
        vPlan.devices.map((pDevice) => pDevice.ref),
        unorderedEquals(['a', 'b', 'c', 'f', 'g']),
      );
      expect(vPlan.devices.every((pDevice) => vPlan.roomOf(pDevice) != null), isTrue);
      final vZones = vPlan.roomsOn(0).expand((pRoom) => pRoom.zones).toList();
      for (var vA = 0; vA < vZones.length; vA++) {
        for (var vB = vA + 1; vB < vZones.length; vB++) {
          expect(vZones[vA].overlaps(vZones[vB]), isFalse);
        }
      }
    });

    test('le fichier se relit à l\'identique', () {
      var vPlan = planFromHouse(vHouse);
      vPlan = addZoneTo(vPlan, 'Salon', zoneName: 'Repas', width: 2000, depth: 3000).$1;
      final vRead = parseHousePlan(housePlanJson(vPlan));

      expect(vRead.rooms.map((pRoom) => pRoom.name), vPlan.rooms.map((pRoom) => pRoom.name));
      expect(vRead.roomNamed('Salon')!.zones.last.name, 'Repas');
      expect(
        vRead.devices.map((pDevice) => pDevice.ref),
        vPlan.devices.map((pDevice) => pDevice.ref),
      );
      expect(vRead.roomNamed('Salon')!.area, vPlan.roomNamed('Salon')!.area);
    });

    test('un fichier abîmé ou des entrées fausses sont ignorés', () {
      expect(parseHousePlan('pas du json').isEmpty, isTrue);
      expect(parseHousePlan('[]').isEmpty, isTrue);
      expect(parseHousePlan('{"rooms": 3, "devices": 4}').isEmpty, isTrue);

      const vText = '''
{"version": 1,
 "rooms": [
  {"name": "Salon", "floor": 0, "zones": [{"x": 0, "y": 0, "width": 4000, "depth": 3000}]},
  {"name": "Salon", "floor": 0, "zones": [{"x": 9000, "y": 0, "width": 4000, "depth": 3000}]},
  {"name": "", "floor": 0, "zones": [{"x": 0, "y": 0, "width": 4000, "depth": 3000}]},
  {"name": "Vide", "floor": 0, "zones": [{"x": 0, "y": 0, "width": 5, "depth": 3000}]},
  {"name": "Sans étage", "zones": []},
  "n'importe quoi"
 ],
 "devices": [
  {"kind": "clim", "ref": "h1", "floor": 0, "x": 1000, "y": 1000},
  {"kind": "inconnu", "ref": "h2", "floor": 0, "x": 1000, "y": 1000},
  {"kind": "clim", "ref": "h3", "floor": 0, "x": 90000, "y": 1000},
  {"kind": "clim", "floor": 0, "x": 1000, "y": 1000},
  42
 ]}''';
      final vPlan = parseHousePlan(vText);

      expect(vPlan.rooms.map((pRoom) => pRoom.name), ['Salon']);
      expect(vPlan.roomNamed('Salon')!.zones.single.x, 0);
      expect(vPlan.devices.map((pDevice) => pDevice.ref), ['h1']);
    });
  });
}
