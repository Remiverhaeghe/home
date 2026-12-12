import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/reading.dart';
import 'package:home/logic/readings_csv.dart';

void main() {
  final vReadings = [
    Reading(at: DateTime(2026, 11, 1, 8), temp: 18.04, humidity: 50),
    Reading(at: DateTime(2026, 12, 6, 9, 5), temp: 20.5, humidity: 55.26),
    Reading(at: DateTime(2026, 12, 7, 10), temp: 21, humidity: 48),
  ];

  test('tout l\'historique, virgule décimale et en-tête', () {
    expect(
      readingsCsv(vReadings),
      'date;temperature_c;humidite_pct\n'
      '2026-11-01 08:00;18,0;50,0\n'
      '2026-12-06 09:05;20,5;55,3\n'
      '2026-12-07 10:00;21,0;48,0\n',
    );
  });

  test('une période compte à partir du dernier relevé', () {
    final vCsv = readingsCsv(vReadings, pDays: 7);

    expect(vCsv.split('\n').where((pLine) => pLine.startsWith('2026')), hasLength(2));
    expect(vCsv, isNot(contains('2026-11-01')));
  });

  test('sans relevé, seulement l\'en-tête', () {
    expect(readingsCsv(const []), 'date;temperature_c;humidite_pct\n');
  });

  test('les relevés d\'une pièce réunissent ses capteurs dans l\'ordre du temps', () {
    final vSensors = [
      Sensor(
        name: 'a',
        readings: [Reading(at: DateTime(2026, 12, 6, 9), temp: 20, humidity: 50)],
      ),
      Sensor(
        name: 'b',
        readings: [Reading(at: DateTime(2026, 12, 6, 8), temp: 19, humidity: 60)],
      ),
      Sensor(
        name: 'c',
        readings: [Reading(at: DateTime(2026, 12, 6, 7), temp: 5, humidity: 90)],
      ),
    ];

    final vMerged = roomReadings(vSensors, ['a', 'b']);

    expect(vMerged.map((pReading) => pReading.temp), [19, 20]);
  });
}
