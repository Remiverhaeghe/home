import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/history_schedule.dart';
import 'package:home/logic/tp357s.dart';

void main() {
  final vEvening = DateTime(2026, 12, 13, 19, 5);

  test('due à partir de l\'heure choisie, pas avant', () {
    expect(historyFetchDue(DateTime(2026, 12, 13, 18, 59), pHour: 19), isFalse);
    expect(historyFetchDue(DateTime(2026, 12, 13, 19), pHour: 19), isTrue);
    expect(historyFetchDue(DateTime(2026, 12, 13, 23, 30), pHour: 19), isTrue);
    expect(historyFetchDue(DateTime(2026, 12, 13, 2), pHour: 19), isFalse);
  });

  test('une récupération réussie aujourd\'hui ne se refait pas, celle de la veille oui', () {
    expect(historyFetchDue(vEvening, pHour: 19, pLastDone: DateTime(2026, 12, 13, 19, 2)), isFalse);
    expect(historyFetchDue(vEvening, pHour: 19, pLastDone: DateTime(2026, 12, 12, 19, 2)), isTrue);
  });

  test('trois essais par jour au plus', () {
    expect(historyFetchDue(vEvening, pHour: 19, pTriesToday: 2), isTrue);
    expect(historyFetchDue(vEvening, pHour: 19, pTriesToday: historyMaxTries), isFalse);
  });

  test('les essais se comptent par jour', () {
    final vLine = historyTriesLine(vEvening, 2);

    expect(vLine, '2026-12-13 2');
    expect(historyTriesOf(vLine, vEvening), 2);
    expect(historyTriesOf(vLine, DateTime(2026, 12, 14, 19)), 0);
    expect(historyTriesOf(null, vEvening), 0);
    expect(historyTriesOf('n importe quoi', vEvening), 0);
  });

  test('24 heures le soir, tout relu la première fois ou après un trou', () {
    expect(historyWindows(vEvening, null), tp357sWindows);
    expect(historyWindows(vEvening, DateTime(2026, 12, 12, 19, 2)), historyDailyWindows);
    expect(historyWindows(vEvening, DateTime(2026, 12, 11, 19, 2)), tp357sWindows);
  });
}
