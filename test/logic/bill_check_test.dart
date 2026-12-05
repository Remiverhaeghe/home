import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/bill_check.dart';
import 'package:home/logic/heating_costs.dart';

void main() {
  const vLog = RunLog(
    minutesByDay: {'2026-10-03': 120, '2026-10-20': 60, '2026-11-01': 600},
    offPeakByDay: {'2026-10-03': 60},
  );

  test('la clé d\'un mois a toujours deux chiffres', () {
    expect(monthKey(2026, 3), '2026-03');
    expect(monthKey(2026, 11), '2026-11');
  });

  group('coût estimé d\'un mois', () {
    test('heures du mois, puissance et prix du kWh', () {
      const vRuns = AcRuns(
        logs: {
          'h': RunLog(minutesByDay: {'2026-10-03': 120, '2026-10-20': 60, '2026-11-01': 600}),
        },
        kwByHost: {'h': 2},
        pricePerKwh: 0.25,
      );

      expect(acMonthCost(vRuns, ['h'], 2026, 10), closeTo(1.5, 1e-9));
      expect(acMonthCost(vRuns, ['h'], 2026, 11), closeTo(5, 1e-9));
    });

    test('les heures creuses sont comptées à leur prix', () {
      const vRuns = AcRuns(
        logs: {'h': vLog},
        kwByHost: {'h': 2},
        pricePerKwh: 0.25,
        offPeakPrice: 0.15,
      );

      expect(acMonthCost(vRuns, ['h'], 2026, 10), closeTo(1.3, 1e-9));
    });

    test('plusieurs clims s\'additionnent', () {
      const vRuns = AcRuns(
        logs: {'a': vLog, 'b': vLog},
        kwByHost: {'a': 2, 'b': 1},
        pricePerKwh: 0.25,
      );

      expect(acMonthCost(vRuns, ['a', 'b'], 2026, 11), closeTo(7.5, 1e-9));
    });

    test('sans jour gardé dans le mois, sans puissance ou sans prix : null', () {
      const vRuns = AcRuns(logs: {'h': vLog}, kwByHost: {'h': 2}, pricePerKwh: 0.25);

      expect(acMonthCost(vRuns, ['h'], 2026, 9), isNull);
      expect(
        acMonthCost(const AcRuns(logs: {'h': vLog}, pricePerKwh: 0.25), ['h'], 2026, 10),
        isNull,
      );
      expect(
        acMonthCost(const AcRuns(logs: {'h': vLog}, kwByHost: {'h': 2}), ['h'], 2026, 10),
        isNull,
      );
    });
  });

  group('écart avec la facture', () {
    test('une facture plus haute que l\'estimation', () {
      final vCheck = billCheck(pEstimated: 60, pReal: 90)!;

      expect(vCheck.gap, 30);
      expect(vCheck.ratio, 1.5);
      expect(vCheck.mostlyOther, isFalse);
    });

    test('une facture plus basse que l\'estimation', () {
      final vCheck = billCheck(pEstimated: 100, pReal: 80)!;

      expect(vCheck.gap, -20);
      expect(vCheck.ratio, 0.8);
    });

    test('plus du double : le reste de la maison pèse plus que les clims', () {
      expect(billCheck(pEstimated: 50, pReal: 100)!.mostlyOther, isTrue);
      expect(billCheck(pEstimated: 50, pReal: 99)!.mostlyOther, isFalse);
    });

    test('sans l\'un des deux ou avec une estimation nulle : null', () {
      expect(billCheck(pEstimated: null, pReal: 80), isNull);
      expect(billCheck(pEstimated: 50, pReal: null), isNull);
      expect(billCheck(pEstimated: 0, pReal: 80), isNull);
      expect(billCheck(pEstimated: 50, pReal: 0), isNull);
    });
  });

  group('factures rangées dans les réglages de coût', () {
    test('une facture se range, se relit et se retire', () {
      final vRuns = const AcRuns().withBill('2026-10', 82.5);

      expect(parseAcRuns(acRunsJson(vRuns)).bills, {'2026-10': 82.5});
      expect(vRuns.withBill('2026-10', null).bills, isEmpty);
      expect(vRuns.withBill('2026-10', 0).bills, isEmpty);
      expect(vRuns.withBill('2026-10', -3).bills, isEmpty);
    });

    test('une facture est gardée par les lectures et par les réglages', () {
      final vRuns = const AcRuns().withBill('2026-10', 82.5);

      expect(vRuns.record('h', DateTime(2026, 12, 7), pOn: true).bills, {'2026-10': 82.5});
      expect(
        vRuns.withSettings(pKwByHost: const {}, pPricePerKwh: 0.2, pMonthlyBudget: null).bills,
        {'2026-10': 82.5},
      );
    });

    test('un fichier sans factures, ou avec des valeurs fausses, donne aucune facture', () {
      expect(parseAcRuns('{"version":1}').bills, isEmpty);
      expect(
        parseAcRuns('{"version":1,"factures":{"2026-10":-4,"2026-11":"x","2026-12":70}}').bills,
        {'2026-12': 70},
      );
      expect(parseAcRuns('{"version":1,"factures":[1]}').bills, isEmpty);
    });
  });

  group('tarif de la maison', () {
    test('l\'abonnement se retire de la facture avant la comparaison', () {
      expect(billEnergy(90, 15), 75);
      expect(billEnergy(90, null), 90);
      expect(billEnergy(null, 15), isNull);
      expect(billEnergy(10, 15), isNull);
    });

    test('fournisseur et abonnement passent par le fichier et les réglages', () {
      final vRuns = const AcRuns().withSettings(
        pKwByHost: const {},
        pPricePerKwh: 0.22,
        pMonthlyBudget: null,
        pProvider: '  Fournisseur Test ',
        pMonthlyFee: 14.5,
      );
      final vRead = parseAcRuns(acRunsJson(vRuns));

      expect(vRead.provider, 'Fournisseur Test');
      expect(vRead.monthlyFee, 14.5);
      expect(vRead.withBill('2026-11', 80).provider, 'Fournisseur Test');
      expect(vRead.record('h', DateTime(2026, 12, 7), pOn: true).monthlyFee, 14.5);
    });

    test('un abonnement nul ou un fournisseur vide ne sont pas gardés', () {
      final vRuns = const AcRuns().withSettings(
        pKwByHost: const {},
        pPricePerKwh: null,
        pMonthlyBudget: null,
        pProvider: ' ',
        pMonthlyFee: 0,
      );

      expect(vRuns.provider, isNull);
      expect(vRuns.monthlyFee, isNull);
      expect(parseAcRuns('{"fournisseur":3,"abonnementMensuel":-1}').provider, isNull);
      expect(parseAcRuns('{"fournisseur":3,"abonnementMensuel":-1}').monthlyFee, isNull);
    });
  });
}
