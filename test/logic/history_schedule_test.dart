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

  test('les capteurs relus se comptent par jour', () {
    final vContent =
        '${historyDoneLine(vEvening, 'TP357S (0001)')}\n'
        '${historyDoneLine(DateTime(2026, 12, 12, 19), 'TP357S (0002)')}\n';

    expect(historyDoneOf(vContent, vEvening), {'TP357S (0001)'});
    expect(historyDoneOf(null, vEvening), isEmpty);
  });

  test('la notification : bilan, silence tant qu\'il reste des essais, avertissement ensuite', () {
    expect(historyNotice(pCount: 576, pMissing: const [], pTries: 1)!.title, 'Historique récupéré');
    expect(historyNotice(pCount: 0, pMissing: const ['A'], pTries: 1), isNull);
    final vLast = historyNotice(pCount: 0, pMissing: const ['A', 'B'], pTries: historyMaxTries)!;

    expect(vLast.title, '2 capteurs n\'ont pas livré leur historique');
    expect(vLast.body, contains('A, B'));
  });

  test('un rattrapage se fait après une heure d\'absence ou plus', () {
    expect(catchUpDue(const Duration(minutes: 59)), isFalse);
    expect(catchUpDue(const Duration(hours: 1)), isTrue);
  });

  test('la fenêtre du rattrapage couvre l\'absence', () {
    expect(catchUpWindows(const Duration(minutes: 60)), [60]);
    expect(catchUpWindows(const Duration(hours: 10, minutes: 20)), [1440, 60]);
    expect(catchUpWindows(const Duration(days: 3)), [28800, 60]);
    expect(catchUpWindows(const Duration(days: 40)), [28800, 60]);
  });

  test('le rattrapage s\'écrit au début et à la fin dans le journal', () {
    expect(
      catchUpStartEntry('2026-12-17 18:43', '10 h 20', const [1440, 60]),
      '2026-12-17 18:43 Historique : rattrapage après 10 h 20 d\'absence (fenêtres 1440, 60 min)',
    );
    expect(
      catchUpEndEntry('2026-12-17 18:52', 124, const []),
      '2026-12-17 18:52 Historique : rattrapage fini, 124 relevé(s) ajouté(s)',
    );
    expect(
      catchUpEndEntry('2026-12-17 18:52', 90, const ['TP357S (BF78)']),
      contains('sans réponse : TP357S (BF78)'),
    );
  });

  test('le dernier rattrapage se garde et se relit', () {
    final vResult = CatchUpResult(
      at: DateTime(2026, 12, 17, 18, 45),
      outage: '10 h 20',
      count: 124,
      missing: const ['TP357S (BF78)'],
    );
    final vRead = parseCatchUp(catchUpJson(vResult))!;

    expect(vRead.at, vResult.at);
    expect(vRead.outage, '10 h 20');
    expect(vRead.count, 124);
    expect(vRead.missing, ['TP357S (BF78)']);
    expect(parseCatchUp(null), isNull);
    expect(parseCatchUp(''), isNull);
    expect(parseCatchUp('pas du json'), isNull);
    expect(parseCatchUp('{"at": "?"}'), isNull);
    expect(parseCatchUp('[1]'), isNull);
  });

  test('les notifications de l\'historique existent en anglais', () {
    final vDone = historyNotice(pCount: 3, pMissing: const [], pTries: 1, pLanguage: 'en')!;
    final vOne = historyNotice(
      pCount: 0,
      pMissing: const ['A'],
      pTries: historyMaxTries,
      pLanguage: 'en',
    )!;
    final vTwo = historyNotice(
      pCount: 0,
      pMissing: const ['A', 'B'],
      pTries: historyMaxTries,
      pLanguage: 'en',
    )!;

    expect(vDone.title, 'History recovered');
    expect(vDone.body, contains('3 reading(s)'));
    expect(vOne.title, 'One sensor did not deliver its history');
    expect(vTwo.title, '2 sensors did not deliver their history');
    expect(vTwo.body, contains('A, B: no answer'));
  });
}
