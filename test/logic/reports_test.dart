import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/reading.dart';
import 'package:home/logic/reports.dart';
import 'package:home/logic/units.dart';

void main() {
  final vNow = DateTime(2026, 12, 7, 20, 30);
  const vHouse = House(
    places: {
      'Salon': SensorPlace(room: 'Salon', floor: 0),
      'Chambre': SensorPlace(room: 'Chambre', floor: 1),
      'Jardin': SensorPlace(room: 'Jardin', outdoor: true),
    },
  );

  Reading at(DateTime pAt, double pTemp, [double pHumidity = 50]) =>
      Reading(at: pAt, temp: pTemp, humidity: pHumidity);

  group('bilan du soir', () {
    test('sans relevé aujourd\'hui, rien à dire', () {
      final vSensors = [
        Sensor(name: 'Salon', readings: [at(vNow.subtract(const Duration(days: 1)), 20)]),
      ];

      expect(buildEveningSummary(vSensors, vHouse, vNow), isNull);
    });

    test('extrêmes du jour avec l\'heure, sans le dehors', () {
      final vSensors = [
        Sensor(
          name: 'Salon',
          readings: [
            at(DateTime(2026, 12, 7, 7, 5), 17.5, 40),
            at(DateTime(2026, 12, 7, 18), 22, 48),
          ],
        ),
        Sensor(name: 'Chambre', readings: [at(DateTime(2026, 12, 7, 12), 19, 66)]),
        Sensor(name: 'Jardin', readings: [at(DateTime(2026, 12, 7, 6), -4, 95)]),
      ];

      final vSummary = buildEveningSummary(vSensors, vHouse, vNow)!;

      expect(vSummary.title, 'Bilan de la journée');
      expect(vSummary.body, contains('Plus froid : Salon (17,5 °C à 07:05).'));
      expect(vSummary.body, contains('Plus chaud : Salon (22,0 °C à 18:00).'));
      expect(vSummary.body, contains('Plus humide : Chambre (66 % à 12:00).'));
    });
  });

  group('bilan de la semaine', () {
    test('sans relevé cette semaine, rien à dire', () {
      final vSensors = [
        Sensor(name: 'Salon', readings: [at(vNow.subtract(const Duration(days: 9)), 20)]),
      ];

      expect(buildWeeklySummary(vSensors, vHouse, vNow), isNull);
    });

    test('moyenne comparée à la semaine d\'avant et pièce la plus fraîche', () {
      final vSensors = [
        Sensor(
          name: 'Salon',
          readings: [
            at(vNow.subtract(const Duration(days: 2)), 21),
            at(vNow.subtract(const Duration(days: 10)), 19),
          ],
        ),
        Sensor(name: 'Chambre', readings: [at(vNow.subtract(const Duration(days: 3)), 17)]),
      ];

      final vSummary = buildWeeklySummary(vSensors, vHouse, vNow)!;

      expect(vSummary.title, 'Bilan de la semaine');
      expect(vSummary.body, contains('Température moyenne : 19,0 °C (+0,0 °C par rapport'));
      expect(vSummary.body, contains('Pièce la plus fraîche : Chambre (17,0 °C en moyenne).'));
    });

    test('sans semaine d\'avant, pas de comparaison', () {
      final vSensors = [
        Sensor(name: 'Salon', readings: [at(vNow.subtract(const Duration(days: 1)), 20)]),
      ];

      final vSummary = buildWeeklySummary(vSensors, vHouse, vNow)!;

      expect(vSummary.body, isNot(contains('par rapport')));
    });

    test('les capteurs à la limite en signal sont cités, sinon rien', () {
      final vSensors = [
        Sensor(name: 'Salon', readings: [at(vNow.subtract(const Duration(days: 1)), 20)]),
      ];

      final vWith = buildWeeklySummary(vSensors, vHouse, vNow, pBorderline: ['Cave', 'Salon'])!;
      final vWithout = buildWeeklySummary(vSensors, vHouse, vNow)!;

      expect(vWith.body, contains('Signal à la limite depuis plusieurs jours : Cave, Salon.'));
      expect(vWithout.body, isNot(contains('Signal à la limite')));
    });
  });

  test('le bilan du lundi ne part que le lundi', () {
    final vMonday = DateTime(2026, 12, 7, 9);

    expect(weeklyDue(vMonday, pLastSent: null), isTrue);
    expect(weeklyDue(DateTime(2026, 12, 8, 9), pLastSent: null), isFalse);
    expect(weeklyDue(vMonday, pLastSent: DateTime(2026, 12, 7, 8, 5)), isFalse);
  });

  group('unités choisies', () {
    final vFahrenheit = Units(temperature: TemperatureUnit.fahrenheit, clock12h: true);

    test('le bilan du soir parle en °F et en 12 h', () {
      final vSensors = [
        Sensor(name: 'Salon', readings: [at(DateTime(2026, 12, 7, 18, 30), 21.5, 48)]),
      ];

      final vSummary = buildEveningSummary(vSensors, vHouse, vNow, pUnits: vFahrenheit)!;

      expect(vSummary.body, contains('70,7 °F à'));
      expect(vSummary.body, contains('6:30 PM'));
      expect(vSummary.body, isNot(contains('°C')));
    });

    test('le bilan de la semaine convertit la moyenne et l\'écart', () {
      final vSensors = [
        Sensor(
          name: 'Salon',
          readings: [
            at(vNow.subtract(const Duration(days: 2)), 21),
            at(vNow.subtract(const Duration(days: 10)), 19),
          ],
        ),
      ];

      final vSummary = buildWeeklySummary(vSensors, vHouse, vNow, pUnits: vFahrenheit)!;

      expect(vSummary.body, contains('Température moyenne : 69,8 °F (+3,6 °F par rapport'));
    });
  });
}
