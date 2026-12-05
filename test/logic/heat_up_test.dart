import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/heat_up.dart';
import 'package:home/logic/reading.dart';

final _day = DateTime(2026, 12, 1, 5);

/// Une montée de [pFrom] à [pTo] °C en [pMinutes] minutes, un relevé tous les 5 minutes, puis un
/// long trou pour séparer deux montées.
List<Reading> _climb(DateTime pAt, double pFrom, double pTo, int pMinutes) => [
  for (var vStep = 0; vStep <= pMinutes ~/ 5; vStep++)
    Reading(
      at: pAt.add(Duration(minutes: vStep * 5)),
      temp: pFrom + (pTo - pFrom) * vStep * 5 / pMinutes,
      humidity: 50,
    ),
];

void main() {
  group('heatRuns', () {
    test('trouve deux montées séparées par un refroidissement', () {
      final vReadings = [
        ..._climb(_day, 16, 20, 60),
        ..._climb(_day.add(const Duration(days: 1)), 16, 20, 60),
      ];
      final vRuns = heatRuns(vReadings);
      expect(vRuns, hasLength(2));
      expect(vRuns.first.gain, closeTo(4, 0.01));
      expect(vRuns.first.ratePerHour, closeTo(4, 0.01));
    });

    test('ignore une montée trop lente (soleil) ou trop courte', () {
      final vSlow = _climb(_day, 18, 19.5, 240);
      final vShort = _climb(_day.add(const Duration(days: 1)), 18, 19.2, 10);
      expect(heatRuns([...vSlow, ...vShort]), isEmpty);
    });

    test('une liste vide ne donne rien', () {
      expect(heatRuns(const []), isEmpty);
    });
  });

  group('heatEstimate', () {
    final vRuns = heatRuns([
      ..._climb(_day, 16, 20, 80),
      ..._climb(_day.add(const Duration(days: 1)), 16, 20, 100),
      ..._climb(_day.add(const Duration(days: 2)), 16, 20, 60),
    ]);

    test('prend la vitesse médiane des montées qui ont atteint la cible', () {
      // Vitesses : 3, 2,4 et 4 °C/h → médiane 3 °C/h ; 2 °C à gagner → 40 minutes
      final vEstimate = heatEstimate(pRuns: vRuns, pFrom: 17, pTarget: 19);
      expect(vEstimate.reason, HeatReason.ok);
      expect(vEstimate.lead, const Duration(minutes: 40));
      expect(vEstimate.runs, 3);
    });

    test('déjà à la cible : aucune avance', () {
      final vEstimate = heatEstimate(pRuns: vRuns, pFrom: 20, pTarget: 19);
      expect(vEstimate.lead, Duration.zero);
    });

    test('cible jamais atteinte dans les relevés : pas d\'heure inventée', () {
      final vEstimate = heatEstimate(pRuns: vRuns, pFrom: 17, pTarget: 23);
      expect(vEstimate.reason, HeatReason.neverReached);
      expect(vEstimate.lead, isNull);
    });

    test('moins de deux montées : pas d\'heure inventée', () {
      final vEstimate = heatEstimate(pRuns: vRuns.take(1).toList(), pFrom: 17, pTarget: 19);
      expect(vEstimate.reason, HeatReason.notEnoughRuns);
    });

    test('l\'avance ne dépasse pas six heures', () {
      final vSlow = heatRuns([
        ..._climb(_day, 10, 12, 180),
        ..._climb(_day.add(const Duration(days: 1)), 10, 12, 180),
      ]);
      final vEstimate = heatEstimate(pRuns: vSlow, pFrom: 10, pTarget: 12);
      expect(vEstimate.lead, const Duration(hours: 3));
    });
  });
}
