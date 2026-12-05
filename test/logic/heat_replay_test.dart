import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/heat_replay.dart';
import 'package:home/logic/reading.dart';

void main() {
  final vNow = DateTime(2026, 12, 5, 18);
  Reading reading(DateTime pAt, double pTemp) => Reading(at: pAt, temp: pTemp, humidity: 50);

  group('capteurs à une heure passée', () {
    final vSensor = Sensor(
      name: 'a',
      label: 'Salon',
      readings: [
        reading(vNow.subtract(const Duration(hours: 5)), 17),
        reading(vNow.subtract(const Duration(hours: 2)), 19),
        reading(vNow, 22),
      ],
    );

    test('garde les relevés jusqu\'à l\'heure demandée', () {
      final vResult = sensorsAt([vSensor], vNow.subtract(const Duration(hours: 1)));

      expect(vResult.single.last!.temp, 19);
      expect(vResult.single.readings, hasLength(2));
      expect(vResult.single.label, 'Salon');
    });

    test('un relevé tout juste à l\'heure compte', () {
      expect(sensorsAt([vSensor], vNow).single.last!.temp, 22);
    });

    test('un capteur sans relevé récent disparaît', () {
      final vStale = Sensor(
        name: 'b',
        readings: [reading(vNow.subtract(const Duration(hours: 5)), 17)],
      );

      expect(sensorsAt([vStale], vNow), isEmpty);
      expect(sensorsAt([vStale], vNow.subtract(const Duration(hours: 3))), hasLength(1));
    });

    test('un capteur qui n\'avait encore rien relevé disparaît', () {
      expect(sensorsAt([vSensor], vNow.subtract(const Duration(days: 1))), isEmpty);
      expect(sensorsAt([const Sensor(name: 'vide')], vNow), isEmpty);
    });

    test('l\'ancienneté permise se règle', () {
      final vResult = sensorsAt(
        [vSensor],
        vNow.subtract(const Duration(hours: 4)),
        maxAge: const Duration(hours: 6),
      );

      expect(vResult.single.last!.temp, 17);
    });
  });

  test('les moments vont de vingt-quatre heures avant à maintenant, par demi-heure', () {
    final vMoments = replayMoments(vNow);

    expect(vMoments, hasLength(49));
    expect(vMoments.first, vNow.subtract(const Duration(hours: 24)));
    expect(vMoments.last, vNow);
    expect(vMoments[1].difference(vMoments[0]), const Duration(minutes: 30));
  });
}
