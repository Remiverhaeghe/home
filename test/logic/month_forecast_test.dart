import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/month_forecast.dart';
import 'package:home/logic/pellet_runs.dart';

void main() {
  group('projection de fin de mois', () {
    test('la dépense déjà faite est étendue à tout le mois', () {
      final vForecast = monthForecast(pClim: 4, pStove: 2, pNow: DateTime(2026, 12, 7, 12))!;

      expect(vForecast.spent, 6);
      expect(vForecast.daysElapsed, closeTo(6.5, 1e-9));
      expect(vForecast.daysInMonth, 31);
      expect(vForecast.projected, closeTo(6 / 6.5 * 31, 1e-9));
      expect(vForecast.reliable, isTrue);
    });

    test(
      'une valeur manquante n\'entre pas dans la somme, deux manquantes : pas de projection',
      () {
        expect(monthForecast(pClim: null, pStove: 3, pNow: DateTime(2026, 12, 10))!.spent, 3);
        expect(monthForecast(pClim: 3, pStove: null, pNow: DateTime(2026, 12, 10))!.spent, 3);
        expect(monthForecast(pClim: null, pStove: null, pNow: DateTime(2026, 12, 10)), isNull);
      },
    );

    test(
      'le premier jour compte pour un jour entier, et sous cinq jours la projection est grossière',
      () {
        final vForecast = monthForecast(pClim: 1, pStove: null, pNow: DateTime(2026, 12, 1, 6))!;

        expect(vForecast.daysElapsed, 1);
        expect(vForecast.projected, 31);
        expect(vForecast.reliable, isFalse);
      },
    );

    test('le nombre de jours suit le mois, février compris', () {
      expect(monthForecast(pClim: 1, pStove: null, pNow: DateTime(2028, 2, 10))!.daysInMonth, 29);
      expect(monthForecast(pClim: 1, pStove: null, pNow: DateTime(2027, 2, 10))!.daysInMonth, 28);
    });
  });

  group('commande de pellets', () {
    final vNow = DateTime(2026, 12, 7, 12);
    PelletRuns runs({required double pBags}) => PelletRuns(
      minutesByDay: {for (var vDay = 1; vDay <= 7; vDay++) '2026-12-0$vDay': 120},
      kgPerHour: 1.5,
      bagKg: 15,
      stockBags: pBags,
      stockAt: DateTime(2026, 12, 7),
    );

    test('neuf jours d\'autonomie : il est temps de commander', () {
      expect(runs(pBags: 2).autonomyDays(vNow), closeTo(9, 1e-9));
      expect(runs(pBags: 2).needsReorder(vNow), isTrue);
    });

    test('plus de trois semaines d\'autonomie : rien à commander', () {
      expect(runs(pBags: 6).needsReorder(vNow), isFalse);
    });

    test('sans stock donné, pas de rappel', () {
      expect(const PelletRuns(kgPerHour: 1.5).needsReorder(vNow), isFalse);
    });
  });
}
