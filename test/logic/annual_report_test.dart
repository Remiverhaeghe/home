import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/annual_report.dart';
import 'package:home/logic/heating_costs.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/notes.dart';
import 'package:home/logic/pdf_report.dart';
import 'package:home/logic/pellet_runs.dart';
import 'package:home/logic/reading.dart';
import 'package:home/logic/site_budget.dart';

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
      (DateTime(2025, 12, 31, 23), 30, 90),
      (DateTime(2026, 1, 10), 16, 60),
      (DateTime(2026, 7, 10), 26, 40),
      (DateTime(2026, 7, 20), 24, 50),
    ]),
    _sensor('B', [(DateTime(2026, 4, 1), 20, 50)]),
    _sensor('Dehors', [(DateTime(2026, 5, 3), 3, 80)]),
  ];
  final vNotes = [
    HouseNote(at: DateTime(2026, 11, 25), text: 'Chape coulée', room: 'Salon'),
    HouseNote(at: DateTime(2026, 2, 4), text: 'Fenêtre changée'),
    HouseNote(at: DateTime(2025, 10, 30), text: 'Année d\'avant'),
  ];

  test('moyenne, extrêmes, mois le plus chaud et le plus froid, tous capteurs de la pièce', () {
    final vReport = buildAnnualReport(vSensors, _house, 2026, vNotes);

    final vRoom = vReport.rooms.single;
    expect(vReport.year, 2026);
    expect(vRoom.room, 'Salon');
    expect(vRoom.readings, 4);
    expect(vRoom.meanTemp, closeTo(21.5, 0.001));
    expect(vRoom.minTemp, 16);
    expect(vRoom.maxTemp, 26);
    expect(vRoom.meanHumidity, closeTo(50, 0.001));
    expect(vRoom.warmestMonth, 7);
    expect(vRoom.coldestMonth, 1);
  });

  test('les notes et les dépenses de l\'année sont seules gardées, dans l\'ordre', () {
    final vItems = [
      BudgetItem(at: DateTime(2026, 3, 1), room: 'Salon', label: 'Parquet', amount: 600),
      BudgetItem(at: DateTime(2025, 12, 1), room: 'Salon', label: 'Plinthes', amount: 80),
    ];

    final vReport = buildAnnualReport(vSensors, _house, 2026, vNotes, pExpenses: vItems);

    expect(vReport.notes.map((pNote) => pNote.text), ['Fenêtre changée', 'Chape coulée']);
    expect(vReport.expenses.map((pItem) => pItem.label), ['Parquet']);
    expect(itemsOfYear(vItems, 2025).single.label, 'Plinthes');
  });

  test('le chauffage ne compte que les mois entiers que les jours gardés couvrent', () {
    const vPellet = PelletRuns(
      minutesByDay: {'2026-11-10': 600, '2026-11-11': 600, '2026-12-02': 300},
      kgPerHour: 1.2,
      bagKg: 15,
      bagPrice: 6,
    );

    final vHeating = yearHeating(
      pAc: const AcRuns(),
      pHosts: const [],
      pPellet: vPellet,
      pYear: 2026,
      pNow: DateTime(2026, 12, 20),
    );

    // Octobre (sans marche) et novembre sont entiers dans les 90 jours gardés ; décembre n'est pas
    // fini et septembre commence avant les jours gardés
    expect(vHeating, isNotNull);
    expect(vHeating!.months, 2);
    expect(vHeating.stove, closeTo(20 * 1.2 / 15 * 6, 0.001));
    expect(vHeating.total, vHeating.stove);
    expect(
      yearHeating(
        pAc: const AcRuns(),
        pHosts: const [],
        pPellet: null,
        pYear: 2026,
        pNow: DateTime(2026, 12, 20),
      ),
      isNull,
    );
  });

  test('le PDF porte l\'année, les pièces, le chauffage, les dépenses et les notes', () {
    final vReport = buildAnnualReport(
      vSensors,
      _house,
      2026,
      vNotes,
      pExpenses: [
        BudgetItem(at: DateTime(2026, 3, 1), room: 'Salon', label: 'Parquet', amount: 600),
      ],
      pHeating: const YearHeating(total: 150, months: 4, stove: 150),
    );

    final vText = latin1.decode(buildAnnualReportPdf(vReport, DateTime(2026, 12, 31)));

    expect(vText, startsWith('%PDF-1.4'));
    expect(vText, contains('Bilan de l'));
    expect(vText, contains('2026'));
    expect(vText, contains('Salon : moyenne 21,5'));
    expect(vText, contains('le plus chaud en juillet'));
    expect(vText, contains('le plus froid en janvier'));
    expect(vText, contains('4 mois sur 12'));
    expect(vText, contains('Total : 600,00 EUR'));
    expect(vText, contains('Chape coul'));
  });

  test('une année sans rien produit quand même un PDF lisible, douze mois le disent', () {
    final vEmpty = buildAnnualReport([], const House(), 2026, []);
    final vText = latin1.decode(buildAnnualReportPdf(vEmpty, DateTime(2026, 12, 31)));
    expect(vText, contains('Aucun relev'));
    expect(vText, contains('Aucune note.'));

    final vFull = buildAnnualReport(
      [],
      const House(),
      2026,
      [],
      pHeating: const YearHeating(total: 10, months: 12, clim: 10),
    );
    expect(
      latin1.decode(buildAnnualReportPdf(vFull, DateTime(2026, 12, 31))),
      contains('Les douze mois sont'),
    );
  });
}
