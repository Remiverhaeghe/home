import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/ac_units.dart';
import 'package:home/logic/energy_insights.dart';
import 'package:home/logic/heating_costs.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/insights.dart';
import 'package:home/logic/pellet_runs.dart';

void main() {
  final vNow = DateTime(2026, 12, 7, 12);
  const vUnits = [
    AcUnit(name: 'Salon', host: 'a', sensorName: 'S1'),
    AcUnit(name: 'Chambre', host: 'b', sensorName: 'S2'),
    AcUnit(name: 'Bureau', host: 'c'),
  ];
  final vRuns = const AcRuns(
    logs: {
      'a': RunLog(minutesByDay: {'2026-12-07': 120}),
      'b': RunLog(minutesByDay: {'2026-12-06': 60}),
      'c': RunLog(minutesByDay: {'2026-12-06': 60}),
    },
    kwByHost: {'a': 1.0, 'b': 2.0, 'c': 1.0},
    pricePerKwh: 0.5,
  );
  final vHouse = const House()
      .withPlace('S1', const SensorPlace(room: 'Salon'))
      .withPlace('S2', const SensorPlace(room: 'Chambre'));

  group('coût par pièce', () {
    test('chaque clim va dans la pièce de son capteur, sans capteur sous la clé vide', () {
      final vCosts = costByRoom(pUnits: vUnits, pRuns: vRuns, pHouse: vHouse, pDays: 7, pNow: vNow);

      expect(vCosts, {'Salon': 1.0, 'Chambre': 1.0, '': 0.5});
    });

    test('sans puissance ni prix, la clim n\'apparaît pas', () {
      final vCosts = costByRoom(
        pUnits: vUnits,
        pRuns: const AcRuns(),
        pHouse: vHouse,
        pDays: 7,
        pNow: vNow,
      );

      expect(vCosts, isEmpty);
    });
  });

  group('saison de chauffe', () {
    test('elle commence le 1er octobre', () {
      expect(seasonStart(DateTime(2026, 12, 7)), DateTime(2026, 10, 1));
      expect(seasonStart(DateTime(2027, 3, 1)), DateTime(2026, 10, 1));
    });

    test('heures et coût sont additionnés, le poêle compris', () {
      final vPellet = const PelletRuns(
        minutesByDay: {'2026-12-01': 120},
        kgPerHour: 1.5,
        bagKg: 15,
        bagPrice: 6,
      );

      final vReport = seasonReport(pUnits: vUnits, pRuns: vRuns, pPellet: vPellet, pNow: vNow);

      expect(vReport.climHours, 4);
      expect(vReport.stoveHours, 2);
      expect(vReport.cost, closeTo(2.5 + 1.2, 1e-9));
      expect(vReport.truncated, isFalse);
    });

    test('une saison entière tient dans les jours gardés, le bilan n\'est pas partiel', () {
      final vReport = seasonReport(pUnits: vUnits, pRuns: vRuns, pNow: DateTime(2027, 2, 15));

      expect(vReport.days, 138);
      expect(vReport.truncated, isFalse);
      expect(keptRunDays, greaterThan(366));
    });

    test('un prix manquant laisse le coût inconnu', () {
      final vReport = seasonReport(pUnits: vUnits, pRuns: const AcRuns(), pNow: vNow);

      expect(vReport.cost, isNull);
    });
  });

  group('prix du kWh', () {
    test('pellets : prix du sac, poids et énergie par kg', () {
      final vPrices = fuelPrices(
        const PelletRuns(bagKg: 15, bagPrice: 7.2),
        const AcRuns(pricePerKwh: 0.2),
      );

      expect(vPrices!.pellet, closeTo(0.1, 1e-9));
      expect(vPrices.electric, 0.2);
    });

    test('sans prix du sac ou du kWh, pas de comparaison', () {
      expect(fuelPrices(const PelletRuns(), const AcRuns(pricePerKwh: 0.2)), isNull);
      expect(fuelPrices(const PelletRuns(bagPrice: 7), const AcRuns()), isNull);
    });
  });

  group('consigne du poêle', () {
    test(
      'sonde nettement plus chaude que la pièce : consigne relevée de la moitié de l\'écart',
      () {
        expect(stoveTargetAdvice(pTarget: 20, pProbeTemp: 22, pRoomMean: 18), 22);
        expect(stoveTargetAdvice(pTarget: 20, pProbeTemp: 22.2, pRoomMean: 20.5), isNull);
      },
    );

    test('la consigne reste dans les bornes du poêle', () {
      expect(stoveTargetAdvice(pTarget: 29, pProbeTemp: 35, pRoomMean: 20), 30);
    });
  });

  group('préchauffage', () {
    test('le temps mesuré pour 3 °C est ramené au gain voulu, arrondi aux 5 minutes', () {
      const vTime = HeatingTime(median: Duration(minutes: 63), count: 4);

      expect(preheatLead(vTime, 2)!.inMinutes, 45);
      expect(preheatLead(vTime, 3)!.inMinutes, 65);
    });

    test('plafonné à trois heures, rien sans mesure', () {
      const vTime = HeatingTime(median: Duration(hours: 5), count: 1);

      expect(preheatLead(vTime, 3), preheatMax);
      expect(preheatLead(null, 2), isNull);
      expect(preheatLead(vTime, 0), isNull);
    });
  });
}
