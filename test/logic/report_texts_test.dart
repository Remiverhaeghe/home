import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/pdf_report.dart';
import 'package:home/logic/report_texts.dart';
import 'package:home/logic/heating_more.dart';
import 'package:home/logic/units.dart';

void main() {
  const vFr = ReportTexts('fr');
  const vEn = ReportTexts('en_GB');

  test('les nombres suivent la langue', () {
    expect(vFr.number(21.46), '21,5');
    expect(vEn.number(21.46), '21.5');
    expect(vFr.money(3.5), '3,50');
    expect(vEn.money(3.5), '3.50');
  });

  test('les titres et les mois sont traduits', () {
    expect(vFr.monthReport(3, 2026), 'Rapport de mars 2026');
    expect(vEn.monthReport(3, 2026), 'March 2026 report');
    expect(vFr.madeOn('01/12/2026'), 'Établi le 01/12/2026');
    expect(vEn.madeOn('01/12/2026'), 'Made on 01/12/2026');
  });

  test('une ligne datée prend la ponctuation de la langue', () {
    expect(vFr.dated('12/11/2026', 'Murs enduits'), '12/11/2026 : Murs enduits');
    expect(vEn.dated('12/11/2026', 'Walls done'), '12/11/2026: Walls done');
  });

  test('le PDF des saisons sort en anglais avec des unités anglaises', () {
    final vText = latin1.decode(
      buildSeasonReportPdf(const SeasonData(), DateTime(2026, 12, 1), pUnits: Units(pLocale: 'en')),
    );

    expect(vText, contains('(Heating seasons)'));
    expect(vText, isNot(contains('Saisons')));
  });

  test('sans unités, le PDF des saisons reste en français', () {
    final vText = latin1.decode(buildSeasonReportPdf(const SeasonData(), DateTime(2026, 12, 1)));

    expect(vText, contains('(Saisons de chauffe)'));
  });
}
