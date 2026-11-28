import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/cost_checks.dart';
import 'package:home/logic/heating_costs.dart';

String _key(DateTime pDay) =>
    '${pDay.year}-${pDay.month.toString().padLeft(2, '0')}-${pDay.day.toString().padLeft(2, '0')}';

/// Une marche de [pPerDay] minutes chaque jour des [pDays] derniers jours, la semaine en cours à
/// [pLast] minutes par jour.
RunLog _log(DateTime pNow, {required int pDays, required int pPerDay, int? pLast}) => RunLog(
  minutesByDay: {
    for (var vBack = 0; vBack < pDays; vBack++)
      _key(DateTime(pNow.year, pNow.month, pNow.day - vBack)): vBack < 7
          ? (pLast ?? pPerDay)
          : pPerDay,
  },
);

void main() {
  final vNow = DateTime(2026, 12, 15, 12);

  group('runDrift', () {
    test('une semaine plus chargée que d\'habitude donne la part en plus', () {
      final vDrift = runDrift(_log(vNow, pDays: 28, pPerDay: 120, pLast: 150), vNow);

      expect(vDrift, closeTo(0.25, 1e-9));
      expect(isDriftAlert(vDrift!), isFalse);
    });

    test('un écart de 30 % ou plus est une alerte, dans les deux sens', () {
      expect(isDriftAlert(runDrift(_log(vNow, pDays: 28, pPerDay: 120, pLast: 240), vNow)!), isTrue);
      expect(isDriftAlert(runDrift(_log(vNow, pDays: 28, pPerDay: 120, pLast: 60), vNow)!), isTrue);
    });

    test('trop peu d\'historique ou marche trop faible : pas de chiffre', () {
      expect(runDrift(_log(vNow, pDays: 10, pPerDay: 120), vNow), isNull);
      expect(runDrift(_log(vNow, pDays: 28, pPerDay: 5), vNow), isNull);
    });
  });

  group('offPeakShiftSaving', () {
    AcRuns runs({double? pCheap = 0.15, OffPeak? pWindow}) => AcRuns(
      logs: {
        'h1': RunLog(
          minutesByDay: {_key(vNow): 300},
          offPeakByDay: {_key(vNow): 120},
        ),
      },
      kwByHost: const {'h1': 1.0},
      pricePerKwh: 0.25,
      offPeak: pWindow ?? const OffPeak(startHour: 22, endHour: 6),
      offPeakPrice: pCheap,
    );

    test('les heures pleines passées en creuses valent l\'écart de prix', () {
      // 3 h en heures pleines × 1 kW × (0,25 - 0,15)
      expect(offPeakShiftSaving(runs(), 'h1', 7, vNow), closeTo(0.3, 1e-9));
    });

    test('sans prix creux, ou creux plus cher, pas de chiffre', () {
      expect(offPeakShiftSaving(runs(pCheap: null), 'h1', 7, vNow), isNull);
      expect(offPeakShiftSaving(runs(pCheap: 0.3), 'h1', 7, vNow), isNull);
      expect(offPeakShiftSaving(const AcRuns(), 'h1', 7, vNow), isNull);
    });
  });

  group('monthProjection', () {
    test('le rythme des jours écoulés est prolongé sur le mois', () {
      expect(monthProjection(15, DateTime(2026, 12, 15)), closeTo(31, 1e-9));
    });

    test('sans dépense, pas de projection', () {
      expect(monthProjection(0, vNow), isNull);
    });
  });
}
