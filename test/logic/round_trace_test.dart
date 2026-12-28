import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/pc_pack.dart';
import 'package:home/logic/round_trace.dart';

RoundTrace _round({
  DateTime? pAt,
  int? pGap = 300,
  int pDue = 5,
  bool pAppOpen = false,
  int pExpected = 4,
  int? pHeard,
  int pRead = 4,
}) => RoundTrace(
  at: pAt ?? DateTime(2026, 12, 28, 10),
  gapSeconds: pGap,
  seconds: 74,
  dueMinutes: pDue,
  radio: 'unknown',
  appOpen: pAppOpen,
  exempt: true,
  expected: pExpected,
  heard: pHeard,
  read: pRead,
  events: 7,
);

void main() {
  group('ligne de trace', () {
    test('se relit à l\'identique, champs absents compris', () {
      final vTrace = RoundTrace(
        at: DateTime(2026, 12, 28, 8, 13, 3),
        gapSeconds: null,
        seconds: 74,
        dueMinutes: 5,
        radio: 'on',
        appOpen: true,
        exempt: null,
        expected: 4,
        heard: 0,
        read: 3,
        events: 7,
      );

      final vBack = parseRoundTrace(roundTraceLine(vTrace)).single;

      expect(vBack.at, vTrace.at);
      expect(vBack.gapSeconds, isNull);
      expect(vBack.appOpen, isTrue);
      expect(vBack.exempt, isNull);
      expect(vBack.heard, 0);
      expect(vBack.read, 3);
      expect(vBack.radio, 'on');
    });

    test('un point-virgule dans l\'état du Bluetooth ne casse pas la ligne', () {
      final vLine = roundTraceLine(
        RoundTrace(
          at: DateTime(2026, 12, 28),
          gapSeconds: 300,
          seconds: 10,
          dueMinutes: 5,
          radio: 'a;b',
          appOpen: false,
          exempt: false,
          expected: 1,
          heard: null,
          read: 1,
          events: 0,
        ),
      );

      expect(parseRoundTrace(vLine).single.radio, 'a,b');
    });

    test('une ligne illisible est ignorée, les autres sont gardées', () {
      final vGood = roundTraceLine(_round());
      final vText = [
        vGood,
        'n\'importe quoi',
        'pas-une-date;300;74;5;on;1;1;4;-;4;0',
        '2026-12-28T10:00:00;x;74;5;on;1;1;4;-;4;0',
        '2026-12-28T10:00:00;300;74;5;on;1;1;4;z;4;0',
        '',
        vGood,
      ].join('\n');

      expect(parseRoundTrace(vText), hasLength(2));
    });
  });

  group('un tour', () {
    test('complet, vide ou partiel', () {
      expect(_round().complete, isTrue);
      expect(_round(pRead: 0).empty, isTrue);
      expect(_round(pRead: 2).complete, isFalse);
      expect(_round(pRead: 2).empty, isFalse);
      expect(_round(pExpected: 0, pRead: 0).empty, isFalse);
      expect(_round(pExpected: 0, pRead: 0).complete, isFalse);
    });

    test('retardé au-delà de deux fois le rythme prévu', () {
      expect(_round(pGap: 600).late, isFalse);
      expect(_round(pGap: 601).late, isTrue);
      expect(_round(pGap: null).late, isFalse);
      expect(_round(pGap: 1800, pDue: 15).late, isFalse);
    });
  });

  group('bilan', () {
    final vNow = DateTime(2026, 12, 28, 12);

    test('compte les tours, les vides selon l\'appli, les retards et le plus long silence', () {
      final vSummary = summarizeRoundTrace([
        _round(pAt: DateTime(2026, 12, 28, 8), pHeard: 0, pRead: 0, pAppOpen: true),
        _round(pAt: DateTime(2026, 12, 28, 8, 5), pRead: 2),
        _round(pAt: DateTime(2026, 12, 28, 8, 50), pGap: 2700, pRead: 0, pHeard: 4),
        _round(pAt: DateTime(2026, 12, 28, 8, 55)),
        _round(pAt: DateTime(2026, 12, 20), pRead: 0),
      ], vNow);

      expect(vSummary.rounds, 4);
      expect(vSummary.complete, 1);
      expect(vSummary.partial, 1);
      expect(vSummary.empty, 2);
      expect(vSummary.emptyWithAppOpen, 1);
      expect(vSummary.emptyWithAppClosed, 1);
      expect(vSummary.withAppOpen, 1);
      expect(vSummary.late, 1);
      expect(vSummary.longestGapMinutes, 45);
      expect(vSummary.listened, 2);
      expect(vSummary.heardNone, 1);
    });

    test('les tours sont triés avant de chercher le plus long silence', () {
      final vSummary = summarizeRoundTrace([
        _round(pAt: DateTime(2026, 12, 28, 9)),
        _round(pAt: DateTime(2026, 12, 28, 8)),
      ], vNow);

      expect(vSummary.longestGapMinutes, 60);
    });

    test('sans tour dans la fenêtre, le rapport le dit', () {
      final vLines = roundTraceReportLines(summarizeRoundTrace([], vNow));

      expect(vLines.single, contains('Aucun tour'));
    });

    test('le rapport donne les quatre chiffres utiles', () {
      final vLines = roundTraceReportLines(
        summarizeRoundTrace([
          _round(pAt: DateTime(2026, 12, 28, 8), pHeard: 0, pRead: 0, pAppOpen: true),
          _round(pAt: DateTime(2026, 12, 28, 8, 5)),
        ], vNow),
      );

      expect(vLines, hasLength(4));
      expect(vLines[0], '2 tours : 1 complets, 0 partiels, 1 sans aucune mesure');
      expect(vLines[1], 'Sans mesure : 1 appli ouverte, 0 appli fermée');
      expect(vLines[3], 'Écoutes sans aucun capteur entendu : 1 sur 1');
    });
  });

  test('la trace part au PC avec les autres journaux', () {
    expect(packLogNames, contains(roundTraceName));
  });
}
