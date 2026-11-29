import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/journal_filter.dart';
import 'package:home/logic/reading.dart';
import 'package:home/logic/reading_gaps.dart';

void main() {
  Reading at(DateTime pAt) => Reading(at: pAt, temp: 20, humidity: 50);

  List<Reading> every(DateTime pFrom, DateTime pTo, {int pMinutes = 5}) => [
    for (
      var vAt = pFrom;
      !vAt.isAfter(pTo);
      vAt = vAt.add(Duration(minutes: pMinutes))
    )
      at(vAt),
  ];

  group('trous', () {
    test('un relevé régulier n\'a pas de trou', () {
      final vReadings = every(DateTime(2026, 11, 29), DateTime(2026, 11, 29, 6));

      expect(readingGaps(vReadings), isEmpty);
    });

    test('un trou de plus de 30 minutes est repéré, du plus long au plus court', () {
      final vReadings = [
        ...every(DateTime(2026, 11, 29, 8), DateTime(2026, 11, 29, 9)),
        ...every(DateTime(2026, 11, 29, 10), DateTime(2026, 11, 29, 11)),
        ...every(DateTime(2026, 11, 29, 14), DateTime(2026, 11, 29, 15)),
      ];

      final vGaps = readingGaps(vReadings);

      expect(vGaps, hasLength(2));
      expect(vGaps.first.start, DateTime(2026, 11, 29, 11));
      expect(vGaps.first.end, DateTime(2026, 11, 29, 14));
      expect(vGaps.first.length, const Duration(hours: 3));
      expect(vGaps.last.length, const Duration(hours: 1));
    });

    test('exactement 30 minutes n\'est pas un trou', () {
      final vReadings = [at(DateTime(2026, 11, 29, 8)), at(DateTime(2026, 11, 29, 8, 30))];

      expect(readingGaps(vReadings), isEmpty);
    });

    test('un ou aucun relevé : aucun trou', () {
      expect(readingGaps(const []), isEmpty);
      expect(readingGaps([at(DateTime(2026, 11, 29))]), isEmpty);
    });
  });

  group('couverture par jour', () {
    final vNow = DateTime(2026, 11, 29, 12);

    test('sans relevé, rien à montrer', () {
      expect(dailyCoverage(const [], vNow), isEmpty);
    });

    test('un jour entier relevé est couvert à 100 %', () {
      final vReadings = every(DateTime(2026, 11, 27), vNow);

      final vDays = dailyCoverage(vReadings, vNow);

      expect(vDays.map((pDay) => pDay.day), [
        DateTime(2026, 11, 27),
        DateTime(2026, 11, 28),
        DateTime(2026, 11, 29),
      ]);
      expect(vDays[1].fraction, closeTo(1, 0.001));
      expect(vDays.last.fraction, closeTo(1, 0.001));
    });

    test('une demi-journée sans relevé donne 50 %', () {
      final vReadings = [
        ...every(DateTime(2026, 11, 28), DateTime(2026, 11, 28, 12)),
        ...every(DateTime(2026, 11, 29), vNow),
      ];

      final vDays = dailyCoverage(vReadings, vNow);

      expect(vDays.first.fraction, closeTo(0.5, 0.01));
    });

    test('un trou à cheval sur minuit retire du temps aux deux jours', () {
      final vReadings = [
        ...every(DateTime(2026, 11, 27), DateTime(2026, 11, 27, 22)),
        ...every(DateTime(2026, 11, 28, 2), vNow),
      ];

      final vDays = dailyCoverage(vReadings, vNow);

      expect(vDays[0].fraction, closeTo(22 / 24, 0.01));
      expect(vDays[1].fraction, closeTo(22 / 24, 0.01));
    });

    test('aujourd\'hui ne compte que les heures écoulées', () {
      final vReadings = every(DateTime(2026, 11, 29), vNow);

      expect(dailyCoverage(vReadings, vNow).single.fraction, closeTo(1, 0.001));
    });

    test('un dernier relevé ancien laisse le reste d\'aujourd\'hui sans couverture', () {
      final vReadings = every(DateTime(2026, 11, 29), DateTime(2026, 11, 29, 6));

      expect(dailyCoverage(vReadings, vNow).single.fraction, closeTo(0.5, 0.01));
    });

    test('seuls les derniers jours demandés sont rendus', () {
      final vReadings = every(DateTime(2026, 11, 1), vNow, pMinutes: 30);

      final vDays = dailyCoverage(vReadings, vNow, pDays: 7);

      expect(vDays, hasLength(7));
      expect(vDays.first.day, DateTime(2026, 11, 23));
    });
  });

  group('cause probable', () {
    final vGap = ReadingGap(start: DateTime(2026, 11, 29, 9), end: DateTime(2026, 11, 29, 11));

    JournalEntry line(DateTime pAt, String pMessage) =>
        JournalEntry(at: pAt, topic: 'service', message: pMessage);

    test('la première ligne du journal qui explique le trou est donnée', () {
      final vJournal = [
        line(DateTime(2026, 11, 29, 8), 'tour terminé'),
        line(DateTime(2026, 11, 29, 9, 5), 'processus de relevé arrêté'),
        line(DateTime(2026, 11, 29, 10), 'tour ignoré : le tour précédent n\'est pas fini'),
      ];

      expect(probableCause(vJournal, vGap), 'processus de relevé arrêté');
    });

    test('une ligne de cinq minutes avant le trou compte encore', () {
      final vJournal = [line(DateTime(2026, 11, 29, 8, 56), 'Bluetooth coupé')];

      expect(probableCause(vJournal, vGap), 'Bluetooth coupé');
    });

    test('hors de la fenêtre, ou sans mot explicatif, aucune cause', () {
      final vJournal = [
        line(DateTime(2026, 11, 29, 8, 30), 'processus arrêté'),
        line(DateTime(2026, 11, 29, 11, 1), 'processus arrêté'),
        line(DateTime(2026, 11, 29, 10), 'tour terminé'),
      ];

      expect(probableCause(vJournal, vGap), isNull);
      expect(probableCause(const [], vGap), isNull);
    });
  });

  group('segments en pointillés', () {
    List<DateTime> times(List<int> pMinutes) => [
      for (final vMinute in pMinutes) DateTime(2026, 11, 29).add(Duration(minutes: vMinute)),
    ];

    test('une série régulière n\'a aucun trou', () {
      expect(gapSegments(times([0, 5, 10, 15, 20, 25])), isEmpty);
    });

    test('le segment qui franchit un trou est désigné par son point d\'arrivée', () {
      expect(gapSegments(times([0, 5, 10, 130, 135, 140])), {3});
    });

    test('moins de trois points : rien à comparer', () {
      expect(gapSegments(times([0, 500])), isEmpty);
      expect(gapSegments(const []), isEmpty);
    });

    test('l\'écart habituel fixe le seuil : trois heures ne sont pas un trou sur du relevé horaire', () {
      expect(gapSegments(times([0, 60, 120, 300, 360])), isEmpty);
      expect(gapSegments(times([0, 60, 120, 600, 660])), {3});
    });

    test('un trou n\'est jamais plus court que le plancher de 30 minutes', () {
      expect(gapSegments(times([0, 5, 10, 40, 45, 50])), isEmpty);
      expect(gapSegments(times([0, 5, 10, 41, 46, 51])), {3});
    });
  });
}
