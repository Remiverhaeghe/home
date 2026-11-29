import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/climate_stats.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/monthly_report.dart';
import 'package:home/logic/notes.dart';
import 'package:home/logic/pdf_report.dart';
import 'package:home/logic/reading.dart';
import 'package:home/logic/room_sheet.dart';
import 'package:home/logic/site_journal.dart';

const _house = House(
  places: {
    'A': SensorPlace(room: 'Salon', floor: 0),
    'B': SensorPlace(room: 'Salon', floor: 0),
    'C': SensorPlace(room: 'Cave', floor: -1),
    'Dehors': SensorPlace(outdoor: true),
  },
);

Sensor _sensor(String pName, List<(DateTime, double, double)> pValues) => Sensor(
  name: pName,
  readings: [
    for (final (vAt, vTemp, vHum) in pValues) Reading(at: vAt, temp: vTemp, humidity: vHum),
  ],
);

void main() {
  final vSensors = [
    _sensor('A', [
      (DateTime(2026, 10, 31, 23), 30, 90),
      (DateTime(2026, 11, 2, 8), 20, 50),
      (DateTime(2026, 11, 20, 8), 22, 60),
      (DateTime(2026, 12, 1), 5, 5),
    ]),
    _sensor('B', [(DateTime(2026, 11, 10), 21, 55)]),
    _sensor('C', [(DateTime(2026, 10, 5), 14, 70)]),
    _sensor('Dehors', [(DateTime(2026, 11, 3), 3, 80)]),
  ];
  final vNotes = [
    HouseNote(at: DateTime(2026, 11, 25), text: 'Chape coulée', room: 'Salon'),
    HouseNote(at: DateTime(2026, 11, 4), text: 'Fenêtre changée'),
    HouseNote(at: DateTime(2026, 10, 30), text: 'Hors mois'),
  ];

  test('moyenne et extrêmes des relevés du mois, tous capteurs de la pièce', () {
    final vReport = buildMonthlyReport(vSensors, _house, DateTime(2026, 11, 15), vNotes);

    expect(vReport.month, DateTime(2026, 11));
    expect(vReport.rooms.single.room, 'Salon');
    expect(vReport.rooms.single.readings, 3);
    expect(vReport.rooms.single.meanTemp, closeTo(21, 0.001));
    expect(vReport.rooms.single.minTemp, 20);
    expect(vReport.rooms.single.maxTemp, 22);
    expect(vReport.rooms.single.meanHumidity, closeTo(55, 0.001));
  });

  test('une pièce sans relevé du mois et l\'extérieur sont absents', () {
    final vReport = buildMonthlyReport(vSensors, _house, DateTime(2026, 11), vNotes);

    expect(vReport.rooms.map((pRoom) => pRoom.room), isNot(contains('Cave')));
  });

  test('les notes du mois sont rangées de la plus ancienne à la plus récente', () {
    final vReport = buildMonthlyReport(vSensors, _house, DateTime(2026, 11), vNotes);

    expect(vReport.notes.map((pNote) => pNote.text), ['Fenêtre changée', 'Chape coulée']);
  });

  test('le PDF porte le mois, les pièces et les notes', () {
    final vReport = buildMonthlyReport(vSensors, _house, DateTime(2026, 11), vNotes);
    final vText = latin1.decode(buildMonthlyReportPdf(vReport, DateTime(2026, 12, 1)));

    expect(vText, startsWith('%PDF-1.4'));
    expect(vText, contains('(Rapport de novembre 2026)'));
    expect(vText, contains('Salon : moyenne 21,0'));
    expect(vText, contains('Chape coul'));
  });

  test('un mois sans rien produit quand même un PDF lisible', () {
    final vReport = buildMonthlyReport([], const House(), DateTime(2026, 11), []);
    final vText = latin1.decode(buildMonthlyReportPdf(vReport, DateTime(2026, 12, 1)));

    expect(vText, contains('Aucun relev'));
    expect(vText, contains('Aucune note.'));
  });

  test('beaucoup de lignes passent sur une seconde page', () {
    final vMany = MonthlyReport(
      month: DateTime(2026, 11),
      rooms: const [],
      notes: [
        for (var vIndex = 0; vIndex < 120; vIndex++)
          HouseNote(at: DateTime(2026, 11, 1 + vIndex % 28), text: 'Note $vIndex'),
      ],
    );
    final vText = latin1.decode(buildMonthlyReportPdf(vMany, DateTime(2026, 12, 1)));

    expect(RegExp('/Type /Page ').allMatches(vText).length, greaterThan(1));
  });

  test('une longue note est coupée en plusieurs lignes', () {
    final vLong = HouseNote(
      at: DateTime(2026, 11, 3),
      text: List.filled(40, 'isolation').join(' '),
    );
    final vReport = MonthlyReport(month: DateTime(2026, 11), rooms: const [], notes: [vLong]);

    final vText = latin1.decode(buildMonthlyReportPdf(vReport, DateTime(2026, 12, 1)));

    expect(RegExp(r'\(03/11/2026').allMatches(vText), hasLength(1));
    expect(RegExp(r'isolation\)').allMatches(vText).length, greaterThan(1));
  });

  test('le journal de chantier en PDF donne une ligne par entrée', () {
    final vEntries = buildSiteJournal(
      pNotes: [HouseNote(at: DateTime(2026, 11, 12), text: 'Murs enduits', room: 'Chambre')],
      pDrying: {'Salon': DateTime(2026, 11, 21)},
    );

    final vText = latin1.decode(
      buildSiteJournalPdf(
        vEntries,
        DateTime(2026, 12, 1),
        pDryingLabel: 'Suivi du séchage commencé',
      ),
    );

    expect(vText, contains('(Journal de chantier)'));
    expect(vText, contains('12/11/2026 Chambre : Murs enduits'));
    expect(vText, contains('21/11/2026 Salon : Suivi du s'));
  });

  test('un journal vide le dit', () {
    final vText = latin1.decode(buildSiteJournalPdf([], DateTime(2026, 12, 1), pDryingLabel: 'x'));

    expect(vText, contains('Aucune entr'));
  });

  test('la fiche de pièce porte une courbe quand on lui donne des jours', () {
    RoomSheet sheet() => const RoomSheet(
      room: 'Salon',
      sensors: ['a'],
      notes: [],
      days: 7,
      readingCount: 4,
    );

    final vPlain = latin1.decode(buildRoomSheetPdf(sheet(), DateTime(2026, 12, 1)));
    final vCurve = latin1.decode(
      buildRoomSheetPdf(
        sheet(),
        DateTime(2026, 12, 1),
        pDays: [
          for (var vDay = 0; vDay < 5; vDay++)
            DayAverage(day: DateTime(2026, 11, 25 + vDay), temp: 18.0 + vDay, humidity: 50),
        ],
      ),
    );

    expect(vPlain, isNot(contains('par jour')));
    expect(vCurve, contains('par jour'));
  });
}
