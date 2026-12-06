import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/notes.dart';
import 'package:home/logic/pdf_report.dart';
import 'package:home/logic/reading.dart';
import 'package:home/logic/units.dart';
import 'package:home/logic/weekly_report.dart';

const _house = House(
  places: {
    'A': SensorPlace(room: 'Salon', floor: 0),
    'B': SensorPlace(room: 'Cave', floor: -1),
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
      (DateTime(2026, 11, 18, 8), 18, 50),
      (DateTime(2026, 11, 23, 0), 20, 40),
      (DateTime(2026, 11, 25, 8), 22, 60),
      (DateTime(2026, 11, 29, 23), 21, 50),
      (DateTime(2026, 11, 30, 0), 5, 5),
    ]),
    _sensor('B', [(DateTime(2026, 11, 10), 14, 70)]),
  ];
  final vNotes = [
    HouseNote(at: DateTime(2026, 11, 26), text: 'Radiateur purgé', room: 'Salon'),
    HouseNote(at: DateTime(2026, 11, 30), text: 'Semaine suivante'),
  ];

  group('semaine à rapporter', () {
    test('en cours de semaine, la semaine terminée avant', () {
      expect(lastFullWeekStart(DateTime(2026, 12, 3, 12)), DateTime(2026, 11, 23));
      expect(lastFullWeekStart(DateTime(2026, 12, 6, 23)), DateTime(2026, 11, 23));
    });

    test('un lundi, la semaine qui vient de finir', () {
      expect(lastFullWeekStart(DateTime(2026, 12, 7, 0, 5)), DateTime(2026, 11, 30));
    });
  });

  group('rapport de la semaine', () {
    test('moyenne et extrêmes du lundi au dimanche, la semaine d\'après exclue', () {
      final vReport = buildWeeklyReport(vSensors, _house, DateTime(2026, 11, 23), vNotes);

      expect(vReport.rooms.map((pRoom) => pRoom.room), ['Salon']);
      final vSalon = vReport.rooms.single;
      expect(vSalon.meanTemp, closeTo(21, 0.001));
      expect(vSalon.minTemp, 20);
      expect(vSalon.maxTemp, 22);
      expect(vSalon.meanHumidity, closeTo(50, 0.001));
    });

    test('l\'écart se mesure sur la semaine d\'avant, absent sans relevé', () {
      final vReport = buildWeeklyReport(vSensors, _house, DateTime(2026, 11, 23), vNotes);
      expect(vReport.rooms.single.previousMeanTemp, 18);
      expect(vReport.rooms.single.delta, closeTo(3, 0.001));

      final vAlone = buildWeeklyReport(vSensors, _house, DateTime(2026, 11, 16), vNotes);
      expect(vAlone.rooms.single.previousMeanTemp, isNull);
      expect(vAlone.rooms.single.delta, isNull);
    });

    test('seules les notes de la semaine sont gardées', () {
      final vReport = buildWeeklyReport(vSensors, _house, DateTime(2026, 11, 23), vNotes);

      expect(vReport.notes.map((pNote) => pNote.text), ['Radiateur purgé']);
    });

    test('le PDF porte la semaine, la pièce et l\'écart', () {
      final vReport = buildWeeklyReport(vSensors, _house, DateTime(2026, 11, 23), vNotes);
      final vText = latin1.decode(buildWeeklyReportPdf(vReport, DateTime(2026, 12, 3)));

      expect(vText, startsWith('%PDF-1.4'));
      expect(vText, contains('Rapport de la semaine du'));
      expect(vText, contains('Salon : moyenne 21,0'));
      expect(vText, contains('+3,0'));
      expect(vText, contains('Radiateur'));
    });

    test('en °F, la moyenne et l\'écart sont convertis', () {
      final vReport = buildWeeklyReport(vSensors, _house, DateTime(2026, 11, 23), vNotes);
      final vText = latin1.decode(
        buildWeeklyReportPdf(
          vReport,
          DateTime(2026, 12, 3),
          pUnits: Units(temperature: TemperatureUnit.fahrenheit),
        ),
      );

      expect(vText, contains('Salon : moyenne 69,8 °F'));
      expect(vText, contains('+5,4 °F'));
    });

    test('sans relevé ni note, le PDF le dit', () {
      final vReport = buildWeeklyReport(const [], _house, DateTime(2026, 11, 23), const []);
      final vText = latin1.decode(buildWeeklyReportPdf(vReport, DateTime(2026, 12, 3)));

      expect(vText, contains('Aucun relevé cette semaine.'));
      expect(vText, contains('Aucune note.'));
    });
  });
}
