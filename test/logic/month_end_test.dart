import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/heating_costs.dart';
import 'package:home/logic/month_end.dart';

void main() {
  // 10 novembre : 10 jours écoulés, 21 restants avec aujourd'hui, mois de 30 jours.
  final vNow = DateTime(2026, 11, 10, 12);

  test('le nombre de jours d\'un mois', () {
    expect(daysInMonth(DateTime(2026, 11, 3)), 30);
    expect(daysInMonth(DateTime(2026, 12, 31)), 31);
    expect(daysInMonth(DateTime(2027, 2, 1)), 28);
    expect(daysInMonth(DateTime(2028, 2, 1)), 29);
  });

  test('dans le budget : ce qu\'il reste par jour, sans économie à faire', () {
    final vMonth = monthEnd(pSpent: 30, pBudget: 100, pNow: vNow)!;

    expect(vMonth.daysLeft, 21);
    expect(vMonth.perDayLeft, closeTo(70 / 21, 1e-9));
    expect(vMonth.projected, closeTo(90, 1e-9));
    expect(vMonth.toSave, 0);
    expect(vMonth.over, isFalse);
  });

  test('au rythme actuel le budget est dépassé : l\'économie à faire est dite', () {
    final vMonth = monthEnd(pSpent: 50, pBudget: 100, pNow: vNow)!;

    expect(vMonth.projected, closeTo(150, 1e-9));
    expect(vMonth.toSave, closeTo(50, 1e-9));
    expect(vMonth.over, isFalse);
  });

  test('budget déjà dépassé : plus rien à dépenser par jour', () {
    final vMonth = monthEnd(pSpent: 120, pBudget: 100, pNow: vNow)!;

    expect(vMonth.over, isTrue);
    expect(vMonth.perDayLeft, 0);
  });

  test('le dernier jour du mois, il reste un jour', () {
    expect(monthEnd(pSpent: 10, pBudget: 100, pNow: DateTime(2026, 11, 30))!.daysLeft, 1);
  });

  test('sans budget, sans dépense ou avec un budget nul : null', () {
    expect(monthEnd(pSpent: 30, pBudget: null, pNow: vNow), isNull);
    expect(monthEnd(pSpent: null, pBudget: 100, pNow: vNow), isNull);
    expect(monthEnd(pSpent: 30, pBudget: 0, pNow: vNow), isNull);
  });

  group('lectures de marche en retard', () {
    test('seule une clim lue il y a plus de douze heures est signalée', () {
      final vStale = staleRunHosts({
        'vieille': RunLog(lastAt: vNow.subtract(const Duration(hours: 13))),
        'recente': RunLog(lastAt: vNow.subtract(const Duration(hours: 11))),
        'jamais': const RunLog(),
      }, vNow);

      expect(vStale, ['vieille']);
    });

    test('pile douze heures, la lecture est encore bonne', () {
      expect(staleRunHosts({'a': RunLog(lastAt: vNow.subtract(staleRunAfter))}, vNow), isEmpty);
    });
  });
}
