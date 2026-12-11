import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house_plan.dart';
import 'package:home/logic/outdoor_now.dart';
import 'package:home/logic/plan_badges.dart';

OutdoorNow sky(SkyKind pSky, {double? pRain}) =>
    OutdoorNow(sky: pSky, isDay: true, temp: 8, humidity: 90, rainMm: pRain);

void main() {
  const vPlan = HousePlan(
    rooms: [
      PlanRoom(name: 'Chambre', floor: 1, zones: [PlanZone(x: 0, y: 0, width: 3000, depth: 3000)]),
      PlanRoom(name: 'Salon', floor: 0, zones: [PlanZone(x: 0, y: 0, width: 4000, depth: 3000)]),
    ],
    devices: [
      PlacedDevice(kind: PlanDeviceKind.relay, ref: 'Velux chambre', floor: 1, x: 1500, y: 1500),
      PlacedDevice(kind: PlanDeviceKind.relay, ref: 'Velux salon', floor: 0, x: 500, y: 500),
      PlacedDevice(kind: PlanDeviceKind.sensor, ref: 'Velux chambre', floor: 0, x: 500, y: 500),
    ],
  );

  group('isRaining', () {
    test('ciel de pluie, bruine ou orage, ou pluie mesurée', () {
      expect(isRaining(sky(SkyKind.rain)), isTrue);
      expect(isRaining(sky(SkyKind.drizzle)), isTrue);
      expect(isRaining(sky(SkyKind.thunder)), isTrue);
      expect(isRaining(sky(SkyKind.cloudy, pRain: 0.4)), isTrue);
    });

    test('ciel sec ou inconnu', () {
      expect(isRaining(sky(SkyKind.cloudy)), isFalse);
      expect(isRaining(sky(SkyKind.clear, pRain: 0)), isFalse);
      expect(isRaining(null), isFalse);
    });
  });

  group('veluxRainRooms', () {
    test('la pièce du Velux ouvert, quand il pleut', () {
      expect(
        veluxRainRooms(pPlan: vPlan, pOpenVelux: {'Velux chambre'}, pRaining: true),
        {'Chambre'},
      );
    });

    test('rien sans pluie, sans Velux ouvert ou pour un autre appareil de même nom', () {
      expect(veluxRainRooms(pPlan: vPlan, pOpenVelux: {'Velux chambre'}, pRaining: false), isEmpty);
      expect(veluxRainRooms(pPlan: vPlan, pOpenVelux: {}, pRaining: true), isEmpty);
      expect(veluxRainRooms(pPlan: vPlan, pOpenVelux: {'Inconnu'}, pRaining: true), isEmpty);
    });
  });

  test('la pastille de pluie remplace une pastille moins grave', () {
    final vBadges = withVeluxRain({'Chambre': PlanBadge.windowOpen, 'Salon': PlanBadge.frost}, {
      'Chambre',
    });

    expect(vBadges['Chambre'], PlanBadge.veluxRain);
    expect(vBadges['Salon'], PlanBadge.frost);
    expect(PlanBadge.veluxRain.index, lessThan(PlanBadge.frost.index));
  });
}
