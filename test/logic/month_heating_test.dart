import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/heating_costs.dart';
import 'package:home/logic/heating_more.dart';
import 'package:home/logic/month_heating.dart';
import 'package:home/logic/monthly_report.dart';
import 'package:home/logic/pdf_report.dart';
import 'package:home/logic/pellet_runs.dart';

void main() {
  final vNow = DateTime(2026, 12, 10, 9);
  const vAc = AcRuns(
    logs: {
      'a': RunLog(
        minutesByDay: {
          '2026-10-31': 600,
          '2026-11-01': 120,
          '2026-11-15': 180,
          '2026-11-30': 60,
          '2026-12-01': 600,
        },
      ),
    },
    kwByHost: {'a': 1.0},
    pricePerKwh: 0.5,
  );
  const vPellet = PelletRuns(
    minutesByDay: {'2026-11-10': 120, '2026-12-02': 300},
    kgPerHour: 1.5,
    bagKg: 15,
    bagPrice: 6,
  );

  group('heures de marche sur une plage', () {
    test('le premier jour est compris, le dernier exclu', () {
      const vLog = RunLog(minutesByDay: {'2026-11-01': 60, '2026-11-15': 120, '2026-12-01': 600});

      expect(vLog.hoursBetween(DateTime(2026, 11), DateTime(2026, 12)), 3);
      expect(vLog.hoursBetween(DateTime(2026, 11, 2), DateTime(2026, 11, 15)), 0);
    });

    test('les heures creuses se comptent de la même façon', () {
      const vLog = RunLog(
        minutesByDay: {'2026-11-01': 120, '2026-12-01': 120},
        offPeakByDay: {'2026-11-01': 60, '2026-12-01': 60},
      );

      expect(vLog.offPeakHoursBetween(DateTime(2026, 11), DateTime(2026, 12)), 1);
    });

    test('le poêle aussi', () {
      expect(vPellet.hoursBetween(DateTime(2026, 11), DateTime(2026, 12)), 2);
    });

    test('le coût d\'une clim sur la plage reprend prix et puissance', () {
      expect(vAc.costBetween('a', DateTime(2026, 11), DateTime(2026, 12)), closeTo(3.0, 1e-9));
      expect(vAc.costBetween('b', DateTime(2026, 11), DateTime(2026, 12)), isNull);
    });
  });

  group('dépense du mois', () {
    MonthHeating? month({PelletRuns? pPellet, AcRuns pAc = vAc, List<String> pHosts = const ['a']}) =>
        monthHeating(
          pAc: pAc,
          pHosts: pHosts,
          pPellet: pPellet,
          pMonth: DateTime(2026, 11, 20),
          pNow: vNow,
        );

    test('clim seule', () {
      expect(month()!.clim, closeTo(3.0, 1e-9));
      expect(month()!.stove, isNull);
    });

    test('clim et poêle s\'additionnent', () {
      final vResult = month(pPellet: vPellet)!;

      expect(vResult.stove, closeTo(2 * 1.5 / 15 * 6, 1e-9));
      expect(vResult.total, closeTo(3.0 + 1.2, 1e-9));
    });

    test('un mois pas fini n\'est pas chiffré', () {
      final vResult = monthHeating(
        pAc: vAc,
        pHosts: const ['a'],
        pPellet: null,
        pMonth: DateTime(2026, 12),
        pNow: vNow,
      );

      expect(vResult, isNull);
    });

    test('un mois plus vieux que les jours gardés n\'est pas chiffré', () {
      final vResult = monthHeating(
        pAc: vAc,
        pHosts: const ['a'],
        pPellet: null,
        pMonth: DateTime(2026, 8),
        pNow: vNow,
      );

      expect(vResult, isNull);
    });

    test('sans prix ni puissance, rien à chiffrer', () {
      expect(month(pAc: const AcRuns()), isNull);
      expect(month(pHosts: const []), isNull);
    });

    test('une clim sans puissance ne fausse pas la somme du poêle', () {
      final vResult = month(pAc: const AcRuns(), pPellet: vPellet)!;

      expect(vResult.clim, isNull);
      expect(vResult.total, closeTo(1.2, 1e-9));
    });
  });

  group('PDF', () {
    test('le rapport du mois porte la ligne de chauffage', () {
      final vText = latin1.decode(
        buildMonthlyReportPdf(
          MonthlyReport(month: DateTime(2026, 11), rooms: const [], notes: const []),
          vNow,
          pHeating: const MonthHeating(clim: 3, stove: 1.2),
        ),
      );

      expect(vText, contains('Environ 4,2 EUR, clims 3,0 EUR, po'));
    });

    test('le bilan des saisons liste chaque saison et l\'objectif', () {
      final vText = latin1.decode(
        buildSeasonReportPdf(
          const SeasonData(
            goal: 400,
            seasons: {
              '2026': SeasonRecord(days: 68, climHours: 2, stoveHours: 0, cost: 1),
              '2025': SeasonRecord(days: 90, climHours: 300, stoveHours: 50, cost: 150),
            },
          ),
          vNow,
        ),
      );

      expect(vText.indexOf('2025-2026'), lessThan(vText.indexOf('2026-2027')));
      expect(vText, contains('90 jours relev'));
      expect(vText, contains('300,0 h de clim, 50,0 h de po'));
      expect(vText, contains('Objectif de d'));
    });

    test('sans saison gardée, le PDF le dit', () {
      final vText = latin1.decode(buildSeasonReportPdf(const SeasonData(), vNow));

      expect(vText, contains('Aucune saison gard'));
    });
  });
}
